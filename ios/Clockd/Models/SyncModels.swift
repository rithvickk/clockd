import Foundation
import SwiftData

enum SyncOperationKind: String, Codable, Sendable {
    case sessionInsert
    case sessionPauseInsert
    case sessionLocationInsert
    case sessionExerciseInsert
    case workoutSetInsert
    case sessionTagInsert
    case sessionCrewInsert
    case sessionExerciseUpdate
    case workoutSetUpdate
    case workoutSetDelete
    case sessionExerciseDelete
    case photoUpload
    case sessionPauseUpdate
    case sessionUpdate

    /// Deterministic per-session ordering priority.
    var orderRank: Int {
        switch self {
        case .sessionInsert: return 10
        case .sessionPauseInsert: return 20
        case .sessionLocationInsert: return 21
        case .sessionExerciseInsert: return 22
        case .workoutSetInsert: return 23
        case .sessionTagInsert: return 24
        case .sessionCrewInsert: return 25
        case .sessionExerciseUpdate: return 26
        case .workoutSetUpdate: return 27
        case .workoutSetDelete: return 28
        case .sessionExerciseDelete: return 29
        case .photoUpload: return 30
        case .sessionPauseUpdate: return 40
        case .sessionUpdate: return 41
        }
    }
}

struct PhotoUploadDescriptor: Codable, Sendable {
    let bucket: String
    let storagePath: String
    let localFileName: String
}

@Model
final class QueuedSyncOperation {
    @Attribute(.unique) var id: UUID
    var sessionId: UUID
    var kindRaw: String
    var orderRank: Int
    var sequenceNumber: Int64
    var targetId: UUID?
    var payloadJSON: Data
    var retryCount: Int
    var nextAttemptAt: Date
    var isPermanentFailure: Bool
    var lastErrorCode: String?
    var lastErrorMessage: String?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        sessionId: UUID,
        kind: SyncOperationKind,
        sequenceNumber: Int64,
        targetId: UUID? = nil,
        payloadJSON: Data
    ) {
        self.id = id
        self.sessionId = sessionId
        self.kindRaw = kind.rawValue
        self.orderRank = kind.orderRank
        self.sequenceNumber = sequenceNumber
        self.targetId = targetId
        self.payloadJSON = payloadJSON
        self.retryCount = 0
        self.nextAttemptAt = Date()
        self.isPermanentFailure = false
        self.lastErrorCode = nil
        self.lastErrorMessage = nil
        self.createdAt = Date()
    }

    var kind: SyncOperationKind {
        SyncOperationKind(rawValue: kindRaw) ?? .sessionUpdate
    }
}

struct LocalActiveWorkoutSnapshot: Codable, Sendable {
    var session: WorkoutSessionRecord
    var pauses: [SessionPauseRecord]
    var sessionExercises: [SessionExerciseRecord]
    var sets: [WorkoutSetRecord]
    var selectedTagIds: [UUID]
    var selectedCrewIds: [UUID]
    var restTimerEndsAt: Date?

    /// Computes active training seconds excluding pauses directly from timestamps.
    func activeSeconds(at referenceDate: Date = Date()) -> Int {
        let endBoundary = session.endedAt ?? referenceDate
        let rawWall = max(0, endBoundary.timeIntervalSince(session.startedAt))
        let pausedDuration = pauses.reduce(0.0) { total, pause in
            let pauseEnd = pause.endedAt ?? endBoundary
            return total + max(0, pauseEnd.timeIntervalSince(pause.startedAt))
        }
        return max(0, Int((rawWall - pausedDuration).rounded(.down)))
    }

    var openPause: SessionPauseRecord? {
        pauses.last(where: { $0.endedAt == nil })
    }
}
