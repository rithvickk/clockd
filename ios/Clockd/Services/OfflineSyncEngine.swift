import Foundation
import Network
import Observation
import Supabase
import SwiftData

struct SyncUpdateOperationPayload: Codable, Sendable {
    let targetId: UUID
    let update: SessionUpdatePayload
}

struct PauseUpdateOperationPayload: Codable, Sendable {
    let pauseId: UUID
    let endedAt: Date
}

struct SessionExerciseUpdateOperationPayload: Codable, Sendable {
    let id: UUID
    let update: SessionExerciseUpdatePayload
}

struct WorkoutSetUpdateOperationPayload: Codable, Sendable {
    let id: UUID
    let update: WorkoutSetUpdatePayload
}

struct DeleteByIdOperationPayload: Codable, Sendable {
    let id: UUID
}

@MainActor
@Observable
final class OfflineSyncEngine {
    private let supabase: SupabaseClient
    private let storage: StorageService
    private let modelContext: ModelContext

    private let monitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "app.clockd.network.monitor")

    var isOnline = true
    var isSyncing = false
    var pendingCount = 0
    var permanentFailures: [QueuedSyncOperation] = []

    var onSessionAutoEndedByServer: ((WorkoutSessionRecord) -> Void)?

    private var sequenceCounter: Int64 = Int64(Date().timeIntervalSince1970 * 1000)

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    init(
        supabase: SupabaseClient,
        storage: StorageService,
        modelContext: ModelContext
    ) {
        self.supabase = supabase
        self.storage = storage
        self.modelContext = modelContext
        refreshQueueStats()
        startMonitoring()
    }

    private func startMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = (path.status == .satisfied)
            Task { @MainActor [weak self] in
                guard let self else { return }
                let becameOnline = !self.isOnline && online
                self.isOnline = online
                if becameOnline || online {
                    await self.drainQueue()
                }
            }
        }
        monitor.start(queue: monitorQueue)
    }

    func enqueue<T: Encodable>(
        sessionId: UUID,
        kind: SyncOperationKind,
        targetId: UUID? = nil,
        payload: T
    ) {
        guard let data = try? encoder.encode(payload) else { return }
        sequenceCounter += 1
        let op = QueuedSyncOperation(
            sessionId: sessionId,
            kind: kind,
            sequenceNumber: sequenceCounter,
            targetId: targetId,
            payloadJSON: data
        )
        modelContext.insert(op)
        try? modelContext.save()
        refreshQueueStats()

        if isOnline {
            Task { await drainQueue() }
        }
    }

    func dismissPermanentFailure(_ op: QueuedSyncOperation) {
        modelContext.delete(op)
        try? modelContext.save()
        refreshQueueStats()
    }

    func clearAll() {
        let descriptor = FetchDescriptor<QueuedSyncOperation>()
        if let allOps = try? modelContext.fetch(descriptor) {
            for op in allOps {
                modelContext.delete(op)
            }
            try? modelContext.save()
        }
        refreshQueueStats()
    }

    func drainQueue() async {
        guard isOnline, !isSyncing else { return }
        isSyncing = true
        defer {
            isSyncing = false
            refreshQueueStats()
        }

        let descriptor = FetchDescriptor<QueuedSyncOperation>(
            predicate: #Predicate { !$0.isPermanentFailure },
            sortBy: [SortDescriptor(\.sequenceNumber)]
        )

        guard let fetchedOps = try? modelContext.fetch(descriptor), !fetchedOps.isEmpty else { return }

        // Order sessions by each session's first sequence number, not by sessionId.
        var firstSequenceBySession: [UUID: Int64] = [:]
        for op in fetchedOps {
            if let existing = firstSequenceBySession[op.sessionId] {
                if op.sequenceNumber < existing {
                    firstSequenceBySession[op.sessionId] = op.sequenceNumber
                }
            } else {
                firstSequenceBySession[op.sessionId] = op.sequenceNumber
            }
        }

        let ops = fetchedOps.sorted { lhs, rhs in
            let lhsSessionOrder = firstSequenceBySession[lhs.sessionId] ?? lhs.sequenceNumber
            let rhsSessionOrder = firstSequenceBySession[rhs.sessionId] ?? rhs.sequenceNumber
            if lhsSessionOrder != rhsSessionOrder {
                return lhsSessionOrder < rhsSessionOrder
            }
            if lhs.orderRank != rhs.orderRank {
                return lhs.orderRank < rhs.orderRank
            }
            return lhs.sequenceNumber < rhs.sequenceNumber
        }

        let now = Date()

        // Track sessions whose earlier prerequisite failed so dependent ops wait in order.
        var blockedSessions: Set<UUID> = []

        for op in ops {
            if blockedSessions.contains(op.sessionId) { continue }
            if op.nextAttemptAt > now {
                blockedSessions.insert(op.sessionId)
                continue
            }

            do {
                try await execute(op)
                modelContext.delete(op)
                try? modelContext.save()
            } catch {
                let mapped = PostgrestErrorMapper.map(error, context: op.kindRaw)
                if mapped.code == "22023",
                   op.kind == .sessionPauseInsert || op.kind == .sessionPauseUpdate || op.kind == .sessionUpdate
                {
                    // Server auto-ended the paused session (completed sessions cannot be reopened).
                    // Drop this session's queued pause/resume items and re-fetch the authoritative row.
                    dropPauseAndResumeOperations(for: op.sessionId)
                    blockedSessions.insert(op.sessionId)
                    await refetchAndReconcileSession(sessionId: op.sessionId)
                } else if mapped.isPermanent {
                    op.isPermanentFailure = true
                    op.lastErrorCode = mapped.code
                    op.lastErrorMessage = mapped.userMessage
                    try? modelContext.save()
                    blockedSessions.insert(op.sessionId)
                } else {
                    op.retryCount += 1
                    let delaySeconds = min(300.0, pow(2.0, Double(min(op.retryCount, 8))))
                    op.nextAttemptAt = Date().addingTimeInterval(delaySeconds)
                    op.lastErrorCode = mapped.code
                    op.lastErrorMessage = mapped.userMessage
                    try? modelContext.save()
                    blockedSessions.insert(op.sessionId)
                }
            }
        }
    }

    private func execute(_ op: QueuedSyncOperation) async throws {
        switch op.kind {
        case .sessionInsert:
            let payload = try decoder.decode(SessionInsertPayload.self, from: op.payloadJSON)
            try await supabase
                .from("sessions")
                .upsert(payload, onConflict: "id", ignoreDuplicates: true)
                .execute()

        case .sessionPauseInsert:
            let payload = try decoder.decode(SessionPauseRecord.self, from: op.payloadJSON)
            try await supabase
                .from("session_pauses")
                .upsert(payload, onConflict: "id", ignoreDuplicates: true)
                .execute()

        case .sessionLocationInsert:
            let payload = try decoder.decode(SessionLocationInsertPayload.self, from: op.payloadJSON)
            try await supabase
                .from("session_locations")
                .upsert(payload, onConflict: "session_id,moment", ignoreDuplicates: true)
                .execute()

        case .sessionExerciseInsert:
            let payload = try decoder.decode(SessionExerciseRecord.self, from: op.payloadJSON)
            try await supabase
                .from("session_exercises")
                .upsert(payload, onConflict: "id", ignoreDuplicates: true)
                .execute()

        case .workoutSetInsert:
            let payload = try decoder.decode(WorkoutSetRecord.self, from: op.payloadJSON)
            try await supabase
                .from("sets")
                .upsert(payload, onConflict: "id", ignoreDuplicates: true)
                .execute()

        case .sessionTagInsert:
            let payload = try decoder.decode(SessionTagPayload.self, from: op.payloadJSON)
            try await supabase
                .from("session_tags")
                .upsert(payload, onConflict: "session_id,tag_id", ignoreDuplicates: true)
                .execute()

        case .sessionCrewInsert:
            let payload = try decoder.decode(SessionCrewPayload.self, from: op.payloadJSON)
            try await supabase
                .from("session_crews")
                .upsert(payload, onConflict: "session_id,crew_id", ignoreDuplicates: true)
                .execute()

        case .sessionExerciseUpdate:
            let payload = try decoder.decode(SessionExerciseUpdateOperationPayload.self, from: op.payloadJSON)
            try await supabase
                .from("session_exercises")
                .update(payload.update)
                .eq("id", value: payload.id.uuidString.lowercased())
                .execute()

        case .workoutSetUpdate:
            let payload = try decoder.decode(WorkoutSetUpdateOperationPayload.self, from: op.payloadJSON)
            try await supabase
                .from("sets")
                .update(payload.update)
                .eq("id", value: payload.id.uuidString.lowercased())
                .execute()

        case .workoutSetDelete:
            let payload = try decoder.decode(DeleteByIdOperationPayload.self, from: op.payloadJSON)
            try await supabase
                .from("sets")
                .delete()
                .eq("id", value: payload.id.uuidString.lowercased())
                .execute()

        case .sessionExerciseDelete:
            let payload = try decoder.decode(DeleteByIdOperationPayload.self, from: op.payloadJSON)
            try await supabase
                .from("session_exercises")
                .delete()
                .eq("id", value: payload.id.uuidString.lowercased())
                .execute()

        case .photoUpload:
            let descriptor = try decoder.decode(PhotoUploadDescriptor.self, from: op.payloadJSON)
            guard let data = LocalWorkoutStore.loadPhotoData(fileName: descriptor.localFileName) else {
                // Local file already uploaded/cleaned up
                return
            }
            try await storage.uploadJPEG(
                bucket: descriptor.bucket,
                path: descriptor.storagePath,
                data: data
            )
            // Keep photo files on disk until upload succeeds; delete only after success.
            LocalWorkoutStore.deletePhoto(fileName: descriptor.localFileName)

        case .sessionPauseUpdate:
            let payload = try decoder.decode(PauseUpdateOperationPayload.self, from: op.payloadJSON)
            try await supabase
                .from("session_pauses")
                .update(SessionPauseUpdatePayload(endedAt: payload.endedAt))
                .eq("id", value: payload.pauseId.uuidString.lowercased())
                .execute()

        case .sessionUpdate:
            let payload = try decoder.decode(SyncUpdateOperationPayload.self, from: op.payloadJSON)
            try await supabase
                .from("sessions")
                .update(payload.update)
                .eq("id", value: payload.targetId.uuidString.lowercased())
                .execute()
        }
    }

    private func dropPauseAndResumeOperations(for sessionId: UUID) {
        let descriptor = FetchDescriptor<QueuedSyncOperation>(
            predicate: #Predicate { $0.sessionId == sessionId }
        )
        if let ops = try? modelContext.fetch(descriptor) {
            for item in ops where item.kind == .sessionPauseInsert
                || item.kind == .sessionPauseUpdate
                || item.kind == .sessionUpdate
            {
                modelContext.delete(item)
            }
            try? modelContext.save()
        }
    }

    private func refetchAndReconcileSession(sessionId: UUID) async {
        do {
            let serverSession: WorkoutSessionRecord = try await supabase
                .from("sessions")
                .select()
                .eq("id", value: sessionId.uuidString.lowercased())
                .single()
                .execute()
                .value
            onSessionAutoEndedByServer?(serverSession)
        } catch {
            // If offline while refetching, next online launch/catalog sync reconciles.
        }
    }

    func refreshQueueStats() {
        let pendingDesc = FetchDescriptor<QueuedSyncOperation>(
            predicate: #Predicate { !$0.isPermanentFailure }
        )
        pendingCount = (try? modelContext.fetchCount(pendingDesc)) ?? 0

        let failedDesc = FetchDescriptor<QueuedSyncOperation>(
            predicate: #Predicate { $0.isPermanentFailure },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        permanentFailures = (try? modelContext.fetch(failedDesc)) ?? []
    }
}
