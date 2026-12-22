import Foundation
import Observation
import Supabase

@MainActor
@Observable
final class WorkoutEngine {
    private let supabase: SupabaseClient
    private let syncEngine: OfflineSyncEngine
    private let locationService: LocationService
    private let notificationService: NotificationService
    private let appBlocking: AppBlockingService

    var activeSnapshot: LocalActiveWorkoutSnapshot?
    var localHistory: [WorkoutSessionRecord] = []
    var catalogExercises: [ExerciseRecord] = []
    var userTags: [TagRecord] = []
    var isStarting = false
    var errorMessage: String?

    static let pauseTimeoutSeconds: TimeInterval = 20 * 60

    init(
        supabase: SupabaseClient,
        syncEngine: OfflineSyncEngine,
        locationService: LocationService,
        notificationService: NotificationService,
        appBlocking: AppBlockingService
    ) {
        self.supabase = supabase
        self.syncEngine = syncEngine
        self.locationService = locationService
        self.notificationService = notificationService
        self.appBlocking = appBlocking
        self.activeSnapshot = LocalWorkoutStore.loadActiveSnapshot()
        self.localHistory = LocalWorkoutStore.loadLocalHistory()
    }

    func clearLocalState() {
        notificationService.cancelPauseTimeoutReminder()
        appBlocking.endWorkoutBlocking()
        activeSnapshot = nil
        localHistory = []
        catalogExercises = []
        userTags = []
        isStarting = false
        errorMessage = nil
        LocalWorkoutStore.saveActiveSnapshot(nil)
        LocalWorkoutStore.saveLocalHistory([])
        LocalWorkoutStore.clearAllPendingPhotos()
    }

    func reconcileServerSession(_ serverSession: WorkoutSessionRecord) {
        if activeSnapshot?.session.id == serverSession.id, serverSession.status == .completed {
            notificationService.cancelPauseTimeoutReminder()
            appBlocking.endWorkoutBlocking()
            activeSnapshot = nil
            LocalWorkoutStore.saveActiveSnapshot(nil)
        }
        localHistory.removeAll { $0.id == serverSession.id }
        localHistory.insert(serverSession, at: 0)
        localHistory.sort { $0.startedAt > $1.startedAt }
        LocalWorkoutStore.saveLocalHistory(localHistory)
    }

    func syncUnlockCountIfNeeded() {
        guard var snapshot = activeSnapshot else { return }
        let consumed = appBlocking.consumePendingUnlockCount(currentSessionId: snapshot.session.id)
        let latestUnlockCount = max(snapshot.session.unlockCount, consumed ?? ClockdSharedStore.unlockCount)
        guard latestUnlockCount > snapshot.session.unlockCount || consumed != nil else { return }

        let now = Date()
        snapshot.session.unlockCount = latestUnlockCount
        snapshot.session.clientUpdatedAt = now
        activeSnapshot = snapshot
        LocalWorkoutStore.saveActiveSnapshot(snapshot)

        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .sessionUpdate,
            targetId: snapshot.session.id,
            payload: SyncUpdateOperationPayload(
                targetId: snapshot.session.id,
                update: SessionUpdatePayload(
                    unlockCount: latestUnlockCount,
                    clientUpdatedAt: now
                )
            )
        )
    }

    // MARK: - Reference Catalogs

    func loadCatalogs(userId: UUID) async {
        let userIdLower = userId.uuidString.lowercased()
        do {
            let exercises: [ExerciseRecord] = try await supabase
                .from("exercises")
                .select()
                .or("owner_id.is.null,owner_id.eq.\(userIdLower)")
                .order("name", ascending: true)
                .execute()
                .value
            catalogExercises = exercises

            let tags: [TagRecord] = try await supabase
                .from("tags")
                .select()
                .eq("user_id", value: userIdLower)
                .order("name", ascending: true)
                .execute()
                .value
            userTags = tags

            let remoteSessions: [WorkoutSessionRecord] = try await supabase
                .from("sessions")
                .select()
                .eq("user_id", value: userIdLower)
                .eq("status", value: SessionStatus.completed.rawValue)
                .order("started_at", ascending: false)
                .limit(40)
                .execute()
                .value

            mergeRemoteHistory(remoteSessions)
        } catch {
            // Keep offline cached catalogs/history when offline
        }
    }

    private func mergeRemoteHistory(_ remote: [WorkoutSessionRecord]) {
        var byId: [UUID: WorkoutSessionRecord] = [:]
        for item in localHistory { byId[item.id] = item }
        for item in remote { byId[item.id] = item }
        localHistory = byId.values.sorted { $0.startedAt > $1.startedAt }
        LocalWorkoutStore.saveLocalHistory(localHistory)
    }

    func createCustomExercise(
        name: String,
        primaryMuscle: MuscleGroup,
        secondaryMuscles: [MuscleGroup],
        equipment: EquipmentType,
        isBodyweight: Bool
    ) async -> ExerciseRecord? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let id = UUID()
        let payload = ExerciseInsertPayload(
            id: id,
            name: trimmed,
            primaryMuscle: primaryMuscle,
            secondaryMuscles: secondaryMuscles,
            equipment: equipment,
            isBodyweight: isBodyweight
        )
        do {
            let created: ExerciseRecord = try await supabase
                .from("exercises")
                .insert(payload)
                .select()
                .single()
                .execute()
                .value
            catalogExercises.append(created)
            catalogExercises.sort { $0.name < $1.name }
            return created
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "exercise").userMessage
            return nil
        }
    }

    func createTag(name: String, colorHex: String?) async -> TagRecord? {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(30))
        guard !trimmed.isEmpty else { return nil }
        let id = UUID()
        let payload = TagRecord(id: id, name: trimmed, color: colorHex)
        do {
            let created: TagRecord = try await supabase
                .from("tags")
                .insert(payload)
                .select()
                .single()
                .execute()
                .value
            userTags.append(created)
            userTags.sort { $0.name < $1.name }
            return created
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "tag").userMessage
            return nil
        }
    }

    // MARK: - Session Lifecycle

    func startSession(
        userId: UUID,
        mode: SessionMode,
        countdownSeconds: Int?,
        intervalWorkSeconds: Int?,
        intervalRestSeconds: Int?,
        intervalRounds: Int?,
        privacy: PrivacyLevel,
        title: String?,
        gymName: String?,
        tagIds: [UUID],
        crewIds: [UUID],
        blockAppsDuringWorkouts: Bool,
        allowUnlockAnyway: Bool,
        startPhoto: CapturedDualPhoto
    ) async {
        // Set before any await to prevent double-taps from creating duplicate sessions.
        guard !isStarting else { return }
        guard activeSnapshot == nil else {
            errorMessage = "A workout session is already running."
            return
        }
        isStarting = true
        defer { isStarting = false }
        errorMessage = nil

        let sessionId = UUID()
        let backFileName = "\(sessionId.uuidString.lowercased())-start-back.jpg"
        let frontFileName = "\(sessionId.uuidString.lowercased())-start-front.jpg"

        do {
            _ = try LocalWorkoutStore.savePhotoData(startPhoto.backJPEGData, fileName: backFileName)
            if let frontData = startPhoto.frontJPEGData {
                _ = try LocalWorkoutStore.savePhotoData(frontData, fileName: frontFileName)
            }
        } catch {
            errorMessage = "Could not save start photo locally."
            return
        }

        let startBackPath = StorageService.sessionPhotoPath(userId: userId, sessionId: sessionId, fileName: "start-back.jpg")
        let startFrontPath = startPhoto.frontJPEGData != nil
            ? StorageService.sessionPhotoPath(userId: userId, sessionId: sessionId, fileName: "start-front.jpg")
            : nil

        let now = startPhoto.takenAt
        let tz = TimeZone.current.identifier
        let cleanTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanGym = gymName?.trimmingCharacters(in: .whitespacesAndNewlines)

        let appsBlocked = appBlocking.beginWorkoutBlocking(
            sessionId: sessionId,
            blockDuringWorkouts: blockAppsDuringWorkouts,
            allowUnlockAnyway: allowUnlockAnyway
        )

        let record = WorkoutSessionRecord(
            id: sessionId,
            userId: userId,
            mode: mode,
            status: .inProgress,
            startedAt: now,
            endedAt: nil,
            activeSeconds: 0,
            totalSeconds: nil,
            timezone: tz,
            countdownSeconds: mode == .countdown ? countdownSeconds : nil,
            intervalWorkSeconds: mode == .interval ? intervalWorkSeconds : nil,
            intervalRestSeconds: mode == .interval ? intervalRestSeconds : nil,
            intervalRounds: mode == .interval ? intervalRounds : nil,
            endReason: nil,
            privacy: privacy,
            title: (cleanTitle?.isEmpty == false) ? String(cleanTitle!.prefix(100)) : nil,
            gymName: (cleanGym?.isEmpty == false) ? String(cleanGym!.prefix(100)) : nil,
            notes: nil,
            startPhotoPath: startBackPath,
            startPhotoFrontPath: startFrontPath,
            startPhotoTakenAt: startPhoto.takenAt,
            endPhotoPath: nil,
            endPhotoFrontPath: nil,
            endPhotoTakenAt: nil,
            appsBlocked: appsBlocked,
            unlockCount: 0,
            clientUpdatedAt: now,
            createdAt: nil,
            updatedAt: nil
        )

        let snapshot = LocalActiveWorkoutSnapshot(
            session: record,
            pauses: [],
            sessionExercises: [],
            sets: [],
            selectedTagIds: tagIds,
            selectedCrewIds: privacy == .crew ? crewIds : [],
            restTimerEndsAt: nil
        )
        activeSnapshot = snapshot
        LocalWorkoutStore.saveActiveSnapshot(snapshot)

        let insertPayload = SessionInsertPayload(
            id: record.id,
            mode: record.mode,
            status: record.status,
            startedAt: record.startedAt,
            activeSeconds: 0,
            timezone: record.timezone,
            countdownSeconds: record.countdownSeconds,
            intervalWorkSeconds: record.intervalWorkSeconds,
            intervalRestSeconds: record.intervalRestSeconds,
            intervalRounds: record.intervalRounds,
            privacy: record.privacy,
            title: record.title,
            gymName: record.gymName,
            notes: nil,
            startPhotoPath: record.startPhotoPath,
            startPhotoFrontPath: record.startPhotoFrontPath,
            startPhotoTakenAt: record.startPhotoTakenAt,
            appsBlocked: appsBlocked,
            unlockCount: 0,
            clientUpdatedAt: now
        )
        syncEngine.enqueue(sessionId: sessionId, kind: .sessionInsert, targetId: sessionId, payload: insertPayload)

        syncEngine.enqueue(
            sessionId: sessionId,
            kind: .photoUpload,
            payload: PhotoUploadDescriptor(
                bucket: StorageService.sessionPhotosBucket,
                storagePath: startBackPath,
                localFileName: backFileName
            )
        )
        if let startFrontPath {
            syncEngine.enqueue(
                sessionId: sessionId,
                kind: .photoUpload,
                payload: PhotoUploadDescriptor(
                    bucket: StorageService.sessionPhotosBucket,
                    storagePath: startFrontPath,
                    localFileName: frontFileName
                )
            )
        }

        for tagId in tagIds {
            syncEngine.enqueue(
                sessionId: sessionId,
                kind: .sessionTagInsert,
                payload: SessionTagPayload(sessionId: sessionId, tagId: tagId)
            )
        }
        if privacy == .crew {
            for crewId in crewIds {
                syncEngine.enqueue(
                    sessionId: sessionId,
                    kind: .sessionCrewInsert,
                    payload: SessionCrewPayload(sessionId: sessionId, crewId: crewId)
                )
            }
        }

        // Fetch location in parallel instead of blocking session start.
        Task { [weak self] in
            guard let self else { return }
            if let location = await self.locationService.requestOneShotLocation() {
                let locPayload = SessionLocationInsertPayload(
                    sessionId: sessionId,
                    moment: .start,
                    latitude: location.latitude,
                    longitude: location.longitude,
                    accuracyM: location.accuracyM,
                    recordedAt: location.recordedAt
                )
                self.syncEngine.enqueue(
                    sessionId: sessionId,
                    kind: .sessionLocationInsert,
                    payload: locPayload
                )
            }
        }
    }

    // MARK: - Pause / Resume & 20-Minute Auto-End

    func pauseSession() {
        guard var snapshot = activeSnapshot, snapshot.session.status == .inProgress else { return }
        let now = Date()
        let pause = SessionPauseRecord(
            id: UUID(),
            sessionId: snapshot.session.id,
            startedAt: now,
            endedAt: nil,
            reason: .manual
        )
        snapshot.pauses.append(pause)
        snapshot.session.status = .paused
        snapshot.session.activeSeconds = snapshot.activeSeconds(at: now)
        snapshot.session.clientUpdatedAt = now
        activeSnapshot = snapshot
        LocalWorkoutStore.saveActiveSnapshot(snapshot)

        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .sessionPauseInsert,
            targetId: pause.id,
            payload: pause
        )
        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .sessionUpdate,
            targetId: snapshot.session.id,
            payload: SyncUpdateOperationPayload(
                targetId: snapshot.session.id,
                update: SessionUpdatePayload(
                    status: .paused,
                    activeSeconds: snapshot.session.activeSeconds,
                    clientUpdatedAt: now
                )
            )
        )
        notificationService.schedulePauseTimeoutReminder(pauseStartedAt: now)
    }

    func resumeSession() {
        if checkAndHandlePauseTimeoutIfNeeded() {
            return
        }
        guard var snapshot = activeSnapshot,
              snapshot.session.status == .paused,
              let pauseIndex = snapshot.pauses.lastIndex(where: { $0.endedAt == nil })
        else { return }

        let now = Date()
        snapshot.pauses[pauseIndex].endedAt = now
        let closedPause = snapshot.pauses[pauseIndex]
        snapshot.session.status = .inProgress
        snapshot.session.activeSeconds = snapshot.activeSeconds(at: now)
        snapshot.session.clientUpdatedAt = now
        activeSnapshot = snapshot
        LocalWorkoutStore.saveActiveSnapshot(snapshot)

        notificationService.cancelPauseTimeoutReminder()

        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .sessionPauseUpdate,
            targetId: closedPause.id,
            payload: PauseUpdateOperationPayload(pauseId: closedPause.id, endedAt: now)
        )
        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .sessionUpdate,
            targetId: snapshot.session.id,
            payload: SyncUpdateOperationPayload(
                targetId: snapshot.session.id,
                update: SessionUpdatePayload(
                    status: .inProgress,
                    activeSeconds: snapshot.session.activeSeconds,
                    clientUpdatedAt: now
                )
            )
        )
    }

    @discardableResult
    func checkAndHandlePauseTimeoutIfNeeded(at now: Date = Date()) -> Bool {
        guard var snapshot = activeSnapshot,
              snapshot.session.status == .paused,
              let openIndex = snapshot.pauses.lastIndex(where: { $0.endedAt == nil })
        else { return false }

        let pauseStart = snapshot.pauses[openIndex].startedAt
        guard now.timeIntervalSince(pauseStart) > Self.pauseTimeoutSeconds else {
            return false
        }

        // End at the exact moment the pause started; no end photo required for pause_timeout.
        snapshot.pauses[openIndex].endedAt = pauseStart
        let closedPause = snapshot.pauses[openIndex]
        let finalUnlockCount = max(snapshot.session.unlockCount, ClockdSharedStore.unlockCount)
        snapshot.session.status = .completed
        snapshot.session.endedAt = pauseStart
        snapshot.session.endReason = .pauseTimeout
        snapshot.session.activeSeconds = snapshot.activeSeconds(at: pauseStart)
        snapshot.session.unlockCount = finalUnlockCount
        snapshot.session.clientUpdatedAt = now

        notificationService.cancelPauseTimeoutReminder()
        appBlocking.endWorkoutBlocking()

        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .sessionPauseUpdate,
            targetId: closedPause.id,
            payload: PauseUpdateOperationPayload(pauseId: closedPause.id, endedAt: pauseStart)
        )
        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .sessionUpdate,
            targetId: snapshot.session.id,
            payload: SyncUpdateOperationPayload(
                targetId: snapshot.session.id,
                update: SessionUpdatePayload(
                    status: .completed,
                    endedAt: pauseStart,
                    activeSeconds: snapshot.session.activeSeconds,
                    endReason: .pauseTimeout,
                    unlockCount: finalUnlockCount,
                    clientUpdatedAt: now
                )
            )
        )

        finalizeLocally(snapshot.session)
        return true
    }

    // MARK: - During Workout: Exercises, Sets & Rest Timer

    func startRestTimer(seconds: Int) {
        guard var snapshot = activeSnapshot else { return }
        snapshot.restTimerEndsAt = Date().addingTimeInterval(TimeInterval(max(10, min(900, seconds))))
        activeSnapshot = snapshot
        LocalWorkoutStore.saveActiveSnapshot(snapshot)
    }

    func clearRestTimer() {
        guard var snapshot = activeSnapshot else { return }
        snapshot.restTimerEndsAt = nil
        activeSnapshot = snapshot
        LocalWorkoutStore.saveActiveSnapshot(snapshot)
    }

    @discardableResult
    func addExerciseToSession(_ exercise: ExerciseRecord) -> SessionExerciseRecord? {
        guard var snapshot = activeSnapshot else { return nil }
        let nextPos = (snapshot.sessionExercises.map(\.position).max() ?? -1) + 1
        let item = SessionExerciseRecord(
            id: UUID(),
            sessionId: snapshot.session.id,
            exerciseId: exercise.id,
            position: nextPos,
            notes: nil
        )
        snapshot.sessionExercises.append(item)
        activeSnapshot = snapshot
        LocalWorkoutStore.saveActiveSnapshot(snapshot)

        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .sessionExerciseInsert,
            targetId: item.id,
            payload: item
        )
        return item
    }

    func updateSessionExercise(id: UUID, exerciseId: UUID? = nil, notes: String?) {
        guard var snapshot = activeSnapshot,
              let idx = snapshot.sessionExercises.firstIndex(where: { $0.id == id })
        else { return }

        let cleanedNotes = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        let boundedNotes = (cleanedNotes?.isEmpty == false) ? String(cleanedNotes!.prefix(1000)) : nil

        if let exerciseId {
            snapshot.sessionExercises[idx].exerciseId = exerciseId
        }
        snapshot.sessionExercises[idx].notes = boundedNotes

        activeSnapshot = snapshot
        LocalWorkoutStore.saveActiveSnapshot(snapshot)

        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .sessionExerciseUpdate,
            targetId: id,
            payload: SessionExerciseUpdateOperationPayload(
                id: id,
                update: SessionExerciseUpdatePayload(
                    exerciseId: exerciseId,
                    position: snapshot.sessionExercises[idx].position,
                    notes: boundedNotes
                )
            )
        )
    }

    func deleteSessionExercise(id: UUID) {
        guard var snapshot = activeSnapshot,
              snapshot.sessionExercises.contains(where: { $0.id == id })
        else { return }

        snapshot.sessionExercises.removeAll { $0.id == id }
        snapshot.sets.removeAll { $0.sessionExerciseId == id }
        activeSnapshot = snapshot
        LocalWorkoutStore.saveActiveSnapshot(snapshot)

        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .sessionExerciseDelete,
            targetId: id,
            payload: DeleteByIdOperationPayload(id: id)
        )
    }

    func logSet(
        sessionExerciseId: UUID,
        reps: Int?,
        weightValue: Double?,
        weightUnit: WeightUnit,
        rpe: Double?,
        isWarmup: Bool,
        restTimerDefaultSeconds: Int?
    ) {
        guard var snapshot = activeSnapshot else { return }
        let existingSets = snapshot.sets.filter { $0.sessionExerciseId == sessionExerciseId }
        let nextPos = (existingSets.map(\.position).max() ?? -1) + 1
        let storedKg = weightValue.map { WeightConverter.toStorageKg($0, from: weightUnit) }

        let setRecord = WorkoutSetRecord(
            id: UUID(),
            sessionExerciseId: sessionExerciseId,
            position: nextPos,
            reps: reps,
            weightKg: storedKg,
            rpe: rpe,
            durationSeconds: nil,
            distanceM: nil,
            isWarmup: isWarmup,
            completedAt: Date()
        )
        snapshot.sets.append(setRecord)
        if let restTimerDefaultSeconds, !isWarmup {
            snapshot.restTimerEndsAt = Date().addingTimeInterval(TimeInterval(restTimerDefaultSeconds))
        }
        activeSnapshot = snapshot
        LocalWorkoutStore.saveActiveSnapshot(snapshot)

        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .workoutSetInsert,
            targetId: setRecord.id,
            payload: setRecord
        )
    }

    func updateSet(
        id: UUID,
        reps: Int?,
        weightValue: Double?,
        weightUnit: WeightUnit,
        rpe: Double?,
        isWarmup: Bool
    ) {
        guard var snapshot = activeSnapshot,
              let idx = snapshot.sets.firstIndex(where: { $0.id == id })
        else { return }

        let storedKg = weightValue.map { WeightConverter.toStorageKg($0, from: weightUnit) }
        snapshot.sets[idx].reps = reps
        snapshot.sets[idx].weightKg = storedKg
        snapshot.sets[idx].rpe = rpe
        snapshot.sets[idx].isWarmup = isWarmup

        let updatedSet = snapshot.sets[idx]
        activeSnapshot = snapshot
        LocalWorkoutStore.saveActiveSnapshot(snapshot)

        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .workoutSetUpdate,
            targetId: id,
            payload: WorkoutSetUpdateOperationPayload(
                id: id,
                update: WorkoutSetUpdatePayload(
                    position: updatedSet.position,
                    reps: updatedSet.reps,
                    weightKg: updatedSet.weightKg,
                    rpe: updatedSet.rpe,
                    durationSeconds: updatedSet.durationSeconds,
                    distanceM: updatedSet.distanceM,
                    isWarmup: updatedSet.isWarmup,
                    completedAt: updatedSet.completedAt
                )
            )
        )
    }

    func deleteSet(id: UUID) {
        guard var snapshot = activeSnapshot,
              snapshot.sets.contains(where: { $0.id == id })
        else { return }

        snapshot.sets.removeAll { $0.id == id }
        activeSnapshot = snapshot
        LocalWorkoutStore.saveActiveSnapshot(snapshot)

        syncEngine.enqueue(
            sessionId: snapshot.session.id,
            kind: .workoutSetDelete,
            targetId: id,
            payload: DeleteByIdOperationPayload(id: id)
        )
    }

    // MARK: - Finish Session

    func finishSession(
        userId: UUID,
        endReason: SessionEndReason,
        notes: String?,
        endPhoto: CapturedDualPhoto
    ) async {
        if checkAndHandlePauseTimeoutIfNeeded() {
            return
        }
        guard var snapshot = activeSnapshot else { return }

        let now = endPhoto.takenAt
        let sessionId = snapshot.session.id

        // Close any open pause right at finish time
        if let openIndex = snapshot.pauses.lastIndex(where: { $0.endedAt == nil }) {
            snapshot.pauses[openIndex].endedAt = now
            let closedPause = snapshot.pauses[openIndex]
            syncEngine.enqueue(
                sessionId: sessionId,
                kind: .sessionPauseUpdate,
                targetId: closedPause.id,
                payload: PauseUpdateOperationPayload(pauseId: closedPause.id, endedAt: now)
            )
        }

        let backFileName = "\(sessionId.uuidString.lowercased())-end-back.jpg"
        let frontFileName = "\(sessionId.uuidString.lowercased())-end-front.jpg"

        do {
            _ = try LocalWorkoutStore.savePhotoData(endPhoto.backJPEGData, fileName: backFileName)
            if let frontData = endPhoto.frontJPEGData {
                _ = try LocalWorkoutStore.savePhotoData(frontData, fileName: frontFileName)
            }
        } catch {
            errorMessage = "Could not save finish photo locally."
            return
        }

        let endBackPath = StorageService.sessionPhotoPath(userId: userId, sessionId: sessionId, fileName: "end-back.jpg")
        let endFrontPath = endPhoto.frontJPEGData != nil
            ? StorageService.sessionPhotoPath(userId: userId, sessionId: sessionId, fileName: "end-front.jpg")
            : nil

        let endLocation = await locationService.requestOneShotLocation()
        let finalActiveSeconds = snapshot.activeSeconds(at: now)
        let cleanNotes = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalUnlockCount = max(snapshot.session.unlockCount, ClockdSharedStore.unlockCount)

        snapshot.session.status = .completed
        snapshot.session.endedAt = now
        snapshot.session.endReason = endReason
        snapshot.session.activeSeconds = finalActiveSeconds
        snapshot.session.notes = (cleanNotes?.isEmpty == false) ? String(cleanNotes!.prefix(5000)) : snapshot.session.notes
        snapshot.session.endPhotoPath = endBackPath
        snapshot.session.endPhotoFrontPath = endFrontPath
        snapshot.session.endPhotoTakenAt = endPhoto.takenAt
        snapshot.session.unlockCount = finalUnlockCount
        snapshot.session.clientUpdatedAt = now

        notificationService.cancelPauseTimeoutReminder()
        appBlocking.endWorkoutBlocking()

        if let endLocation {
            syncEngine.enqueue(
                sessionId: sessionId,
                kind: .sessionLocationInsert,
                payload: SessionLocationInsertPayload(
                    sessionId: sessionId,
                    moment: .end,
                    latitude: endLocation.latitude,
                    longitude: endLocation.longitude,
                    accuracyM: endLocation.accuracyM,
                    recordedAt: endLocation.recordedAt
                )
            )
        }

        syncEngine.enqueue(
            sessionId: sessionId,
            kind: .photoUpload,
            payload: PhotoUploadDescriptor(
                bucket: StorageService.sessionPhotosBucket,
                storagePath: endBackPath,
                localFileName: backFileName
            )
        )
        if let endFrontPath {
            syncEngine.enqueue(
                sessionId: sessionId,
                kind: .photoUpload,
                payload: PhotoUploadDescriptor(
                    bucket: StorageService.sessionPhotosBucket,
                    storagePath: endFrontPath,
                    localFileName: frontFileName
                )
            )
        }

        syncEngine.enqueue(
            sessionId: sessionId,
            kind: .sessionUpdate,
            targetId: sessionId,
            payload: SyncUpdateOperationPayload(
                targetId: sessionId,
                update: SessionUpdatePayload(
                    status: .completed,
                    endedAt: now,
                    activeSeconds: finalActiveSeconds,
                    endReason: endReason,
                    notes: snapshot.session.notes,
                    endPhotoPath: endBackPath,
                    endPhotoFrontPath: endFrontPath,
                    endPhotoTakenAt: endPhoto.takenAt,
                    unlockCount: finalUnlockCount,
                    clientUpdatedAt: now
                )
            )
        )

        finalizeLocally(snapshot.session)
    }

    private func finalizeLocally(_ completed: WorkoutSessionRecord) {
        activeSnapshot = nil
        LocalWorkoutStore.saveActiveSnapshot(nil)
        localHistory.removeAll { $0.id == completed.id }
        localHistory.insert(completed, at: 0)
        LocalWorkoutStore.saveLocalHistory(localHistory)
    }
}
