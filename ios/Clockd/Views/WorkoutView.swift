import SwiftUI

struct WorkoutView: View {
    let services: AppServices

    // Pre-session setup
    @State private var mode: SessionMode = .stopwatch
    @State private var countdownMinutes = 45
    @State private var intervalWorkSec = 45
    @State private var intervalRestSec = 15
    @State private var intervalRounds = 8
    @State private var title = ""
    @State private var gymName = ""
    @State private var privacy: PrivacyLevel = .friends
    @State private var selectedTagIds: Set<UUID> = []
    @State private var selectedCrewIds: Set<UUID> = []

    // Capture sheets
    @State private var showStartCamera = false
    @State private var showEndCamera = false
    @State private var showExercisePicker = false
    @State private var finishNotes = ""
    @State private var pendingEndReason: SessionEndReason = .user

    private var weightUnit: WeightUnit {
        services.auth.preferences?.weightUnit ?? .lb
    }

    private var defaultRestSeconds: Int {
        services.auth.preferences?.restTimerDefaultSeconds ?? 90
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ClockdTheme.obsidian.ignoresSafeArea()

                if let snapshot = services.workout.activeSnapshot {
                    ActiveWorkoutBody(
                        services: services,
                        snapshot: snapshot,
                        weightUnit: weightUnit,
                        defaultRestSeconds: defaultRestSeconds,
                        finishNotes: $finishNotes,
                        showExercisePicker: $showExercisePicker,
                        onRequestFinish: { reason in
                            pendingEndReason = reason
                            showEndCamera = true
                        }
                    )
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            modePickerCard
                            detailsCard
                            privacyAndTagsCard
                            appBlockingStatusBanner

                            if let err = services.workout.errorMessage {
                                Text(err)
                                    .font(.footnote)
                                    .foregroundStyle(ClockdTheme.danger)
                            }

                            Button {
                                guard !services.workout.isStarting else { return }
                                showStartCamera = true
                            } label: {
                                Label(
                                    services.workout.isStarting ? "Starting…" : "Take Start Photo & Clock In",
                                    systemImage: "camera.fill"
                                )
                                    .fontWeight(.semibold)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 52)
                                    .background(ClockdTheme.amber)
                                    .foregroundStyle(ClockdTheme.obsidian)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                            .disabled(services.workout.isStarting)
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle(services.workout.activeSnapshot == nil ? "Clock In" : "Active Workout")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if gymName.isEmpty, let home = services.auth.profile?.homeGym {
                    gymName = home
                }
                if let defPrivacy = services.auth.preferences?.defaultPrivacy {
                    privacy = defPrivacy
                }
            }
            .sheet(isPresented: $showStartCamera) {
                CameraCaptureSheet(camera: services.camera, momentLabel: "Start") { photo in
                    guard let userId = services.auth.currentUserId else { return }
                    Task {
                        await services.workout.startSession(
                            userId: userId,
                            mode: mode,
                            countdownSeconds: mode == .countdown ? countdownMinutes * 60 : nil,
                            intervalWorkSeconds: mode == .interval ? intervalWorkSec : nil,
                            intervalRestSeconds: mode == .interval ? intervalRestSec : nil,
                            intervalRounds: mode == .interval ? intervalRounds : nil,
                            privacy: privacy,
                            title: title,
                            gymName: gymName,
                            tagIds: Array(selectedTagIds),
                            crewIds: Array(selectedCrewIds),
                            blockAppsDuringWorkouts: services.auth.preferences?.blockAppsDuringWorkouts
                                ?? ClockdSharedStore.blockAppsDuringWorkouts,
                            allowUnlockAnyway: services.auth.preferences?.allowUnlockAnyway
                                ?? ClockdSharedStore.allowUnlockAnyway,
                            startPhoto: photo
                        )
                    }
                }
            }
            .sheet(isPresented: $showEndCamera) {
                CameraCaptureSheet(camera: services.camera, momentLabel: "Finish") { photo in
                    guard let userId = services.auth.currentUserId else { return }
                    Task {
                        await services.workout.finishSession(
                            userId: userId,
                            endReason: pendingEndReason,
                            notes: finishNotes,
                            endPhoto: photo
                        )
                        finishNotes = ""
                    }
                }
            }
            .sheet(isPresented: $showExercisePicker) {
                ExercisePickerSheet(
                    exercises: services.workout.catalogExercises,
                    onSelect: { exercise in
                        _ = services.workout.addExerciseToSession(exercise)
                    },
                    onCreateCustom: { name, primary, equipment, isBodyweight in
                        await services.workout.createCustomExercise(
                            name: name,
                            primaryMuscle: primary,
                            secondaryMuscles: [],
                            equipment: equipment,
                            isBodyweight: isBodyweight
                        )
                    }
                )
            }
        }
    }

    private var modePickerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TIMER MODE")
                .font(.caption2.monospaced())
                .foregroundStyle(ClockdTheme.textSecondary)

            Picker("Mode", selection: $mode) {
                ForEach(SessionMode.allCases) { m in
                    Text(m.displayName).tag(m)
                }
            }
            .pickerStyle(.segmented)

            if mode == .countdown {
                Stepper("Target: \(countdownMinutes) min", value: $countdownMinutes, in: 1...1440, step: 5)
                    .font(.subheadline)
            } else if mode == .interval {
                Stepper("Work: \(intervalWorkSec)s", value: $intervalWorkSec, in: 10...600, step: 5)
                    .font(.subheadline)
                Stepper("Rest: \(intervalRestSec)s", value: $intervalRestSec, in: 5...600, step: 5)
                    .font(.subheadline)
                Stepper("Rounds: \(intervalRounds)", value: $intervalRounds, in: 1...50)
                    .font(.subheadline)
            }
        }
        .clockdCard()
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SESSION DETAILS")
                .font(.caption2.monospaced())
                .foregroundStyle(ClockdTheme.textSecondary)

            TextField("Workout title (optional)", text: $title)
                .padding(12)
                .background(ClockdTheme.obsidian)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            TextField("Gym name (optional)", text: $gymName)
                .padding(12)
                .background(ClockdTheme.obsidian)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .clockdCard()
    }

    private var privacyAndTagsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("VISIBILITY & TAGS")
                .font(.caption2.monospaced())
                .foregroundStyle(ClockdTheme.textSecondary)

            Picker("Privacy", selection: $privacy) {
                ForEach(PrivacyLevel.allCases) { p in
                    Text(p.displayName).tag(p)
                }
            }
            .pickerStyle(.segmented)

            if privacy == .crew && !services.social.crews.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Share with crews")
                        .font(.caption)
                        .foregroundStyle(ClockdTheme.textSecondary)
                    ForEach(services.social.crews) { crew in
                        Toggle(crew.name, isOn: Binding(
                            get: { selectedCrewIds.contains(crew.id) },
                            set: { isOn in
                                if isOn { selectedCrewIds.insert(crew.id) }
                                else { selectedCrewIds.remove(crew.id) }
                            }
                        ))
                        .font(.subheadline)
                        .tint(ClockdTheme.amber)
                    }
                }
            }

            if !services.workout.userTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(services.workout.userTags) { tag in
                            let selected = selectedTagIds.contains(tag.id)
                            Button {
                                if selected { selectedTagIds.remove(tag.id) }
                                else { selectedTagIds.insert(tag.id) }
                            } label: {
                                Text(tag.name)
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(selected ? ClockdTheme.amber : ClockdTheme.obsidian)
                                    .foregroundStyle(selected ? ClockdTheme.obsidian : ClockdTheme.textPrimary)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
            }
        }
        .clockdCard()
    }

    private var appBlockingStatusBanner: some View {
        let blockEnabled = services.auth.preferences?.blockAppsDuringWorkouts ?? ClockdSharedStore.blockAppsDuringWorkouts
        return HStack(spacing: 10) {
            Image(systemName: blockEnabled ? "lock.shield.fill" : "lock.shield")
                .foregroundStyle(blockEnabled ? ClockdTheme.amber : ClockdTheme.textSecondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(blockEnabled ? "App Blocking Enabled" : "App Blocking Off")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ClockdTheme.textPrimary)
                Text(
                    blockEnabled
                        ? (services.appBlocking.hasSelectedApps
                           ? services.appBlocking.selectedSummary
                           : "Select apps to shield in Settings")
                        : "Enable in Settings to shield distracting apps"
                )
                .font(.caption2)
                .foregroundStyle(ClockdTheme.textSecondary)
            }
            Spacer()
        }
        .clockdCard()
    }
}

private struct ActiveWorkoutBody: View {
    let services: AppServices
    let snapshot: LocalActiveWorkoutSnapshot
    let weightUnit: WeightUnit
    let defaultRestSeconds: Int
    @Binding var finishNotes: String
    @Binding var showExercisePicker: Bool
    let onRequestFinish: (SessionEndReason) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TimelineView(.periodic(from: .now, by: 1.0)) { context in
                    let active = snapshot.activeSeconds(at: context.date)
                    timerCard(activeSeconds: active, now: context.date)
                }

                exercisesSection

                VStack(alignment: .leading, spacing: 8) {
                    Text("SESSION NOTES")
                        .font(.caption2.monospaced())
                        .foregroundStyle(ClockdTheme.textSecondary)
                    TextField("How did it feel?", text: $finishNotes, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(12)
                        .background(ClockdTheme.obsidian)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .clockdCard()

                Button {
                    onRequestFinish(suggestedEndReason(at: Date()))
                } label: {
                    Label("Finish & Take End Photo", systemImage: "checkmark.circle.fill")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(ClockdTheme.amber)
                        .foregroundStyle(ClockdTheme.obsidian)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .padding()
        }
    }

    private func suggestedEndReason(at now: Date) -> SessionEndReason {
        let active = snapshot.activeSeconds(at: now)
        if snapshot.session.mode == .countdown,
           let target = snapshot.session.countdownSeconds,
           active >= target
        {
            return .countdownComplete
        }
        if snapshot.session.mode == .interval,
           let w = snapshot.session.intervalWorkSeconds,
           let r = snapshot.session.intervalRestSeconds,
           let rounds = snapshot.session.intervalRounds,
           active >= (w + r) * rounds
        {
            return .intervalsComplete
        }
        return .user
    }

    private func timerCard(activeSeconds: Int, now: Date) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text(snapshot.session.gymName ?? "Workout In Progress")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ClockdTheme.textSecondary)
                Spacer()
                Text(snapshot.session.status == .paused ? "PAUSED" : "LIVE")
                    .font(.caption2.monospaced().bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(ClockdTheme.amber.opacity(0.16))
                    .foregroundStyle(ClockdTheme.amber)
                    .clipShape(Capsule())
            }

            Text(formatHMS(activeSeconds))
                .font(.system(size: 48, weight: .light, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(ClockdTheme.textPrimary)

            if snapshot.session.mode == .countdown, let target = snapshot.session.countdownSeconds {
                let remaining = max(0, target - activeSeconds)
                Text("Remaining: \(formatHMS(remaining))")
                    .font(.caption.monospaced())
                    .foregroundStyle(remaining == 0 ? ClockdTheme.amber : ClockdTheme.textSecondary)
            } else if snapshot.session.mode == .interval,
                      let work = snapshot.session.intervalWorkSeconds,
                      let rest = snapshot.session.intervalRestSeconds,
                      let rounds = snapshot.session.intervalRounds
            {
                let cycle = max(1, work + rest)
                let currentRound = min(rounds, (activeSeconds / cycle) + 1)
                let inCycle = activeSeconds % cycle
                let isWork = inCycle < work
                Text("Round \(currentRound)/\(rounds) • \(isWork ? "WORK" : "REST")")
                    .font(.caption.monospaced())
                    .foregroundStyle(ClockdTheme.amber)
            }

            if let openPause = snapshot.openPause {
                let pausedElapsed = max(0, Int(now.timeIntervalSince(openPause.startedAt)))
                let autoEndRemaining = max(0, Int(WorkoutEngine.pauseTimeoutSeconds) - pausedElapsed)
                Text("Auto-ends in \(formatHMS(autoEndRemaining)) if left paused")
                    .font(.caption2.monospaced())
                    .foregroundStyle(ClockdTheme.amber)
            }

            if snapshot.session.appsBlocked {
                HStack(spacing: 8) {
                    Image(systemName: services.appBlocking.isShieldApplied ? "lock.shield.fill" : "lock.open.fill")
                        .font(.caption)
                        .foregroundStyle(ClockdTheme.amber)
                    Text(
                        services.appBlocking.isShieldApplied
                            ? (snapshot.session.unlockCount > 0
                                ? "Apps Shielded • \(snapshot.session.unlockCount) unlock(s)"
                                : "Apps Shielded")
                            : "Shield Unlocked • \(snapshot.session.unlockCount)×"
                    )
                    .font(.caption2.monospaced())
                    .foregroundStyle(ClockdTheme.textSecondary)
                    Spacer()
                    if !services.appBlocking.isShieldApplied {
                        Button("Re-lock") {
                            services.appBlocking.relockDuringWorkout()
                        }
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ClockdTheme.amber.opacity(0.18))
                        .foregroundStyle(ClockdTheme.amber)
                        .clipShape(Capsule())
                    }
                }
            }

            HStack(spacing: 10) {
                Button {
                    if snapshot.session.status == .paused {
                        services.workout.resumeSession()
                    } else {
                        services.workout.pauseSession()
                    }
                } label: {
                    Label(
                        snapshot.session.status == .paused ? "Resume" : "Pause",
                        systemImage: snapshot.session.status == .paused ? "play.fill" : "pause.fill"
                    )
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(ClockdTheme.obsidian)
                    .foregroundStyle(ClockdTheme.textPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                if let restEnd = snapshot.restTimerEndsAt, restEnd > now {
                    let rem = Int(ceil(restEnd.timeIntervalSince(now)))
                    Button {
                        services.workout.clearRestTimer()
                    } label: {
                        Label("Rest \(rem)s", systemImage: "timer")
                            .font(.subheadline.monospaced().weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(ClockdTheme.amber.opacity(0.18))
                            .foregroundStyle(ClockdTheme.amber)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                } else {
                    Button {
                        services.workout.startRestTimer(seconds: defaultRestSeconds)
                    } label: {
                        Label("Rest \(defaultRestSeconds)s", systemImage: "timer")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(ClockdTheme.obsidian)
                            .foregroundStyle(ClockdTheme.textPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
        .clockdCard(highlighted: snapshot.session.status == .inProgress)
    }

    private var exercisesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("EXERCISES & SETS")
                    .font(.caption2.monospaced())
                    .foregroundStyle(ClockdTheme.textSecondary)
                Spacer()
                Button {
                    showExercisePicker = true
                } label: {
                    Label("Add Exercise", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(ClockdTheme.amber)
                        .foregroundStyle(ClockdTheme.obsidian)
                        .clipShape(Capsule())
                }
            }

            if snapshot.sessionExercises.isEmpty {
                Text("No exercises logged yet. Tap Add Exercise to record sets.")
                    .font(.caption)
                    .foregroundStyle(ClockdTheme.textSecondary)
                    .padding(.vertical, 6)
            } else {
                ForEach(snapshot.sessionExercises.sorted(by: { $0.position < $1.position })) { item in
                    SessionExerciseCard(
                        sessionExercise: item,
                        exerciseName: services.workout.catalogExercises.first(where: { $0.id == item.exerciseId })?.name ?? "Exercise",
                        catalogExercises: services.workout.catalogExercises,
                        sets: snapshot.sets
                            .filter { $0.sessionExerciseId == item.id }
                            .sorted { $0.position < $1.position },
                        weightUnit: weightUnit,
                        onAddSet: { reps, weight, rpe, isWarmup in
                            services.workout.logSet(
                                sessionExerciseId: item.id,
                                reps: reps,
                                weightValue: weight,
                                weightUnit: weightUnit,
                                rpe: rpe,
                                isWarmup: isWarmup,
                                restTimerDefaultSeconds: defaultRestSeconds
                            )
                        },
                        onUpdateExercise: { newExerciseId, notes in
                            services.workout.updateSessionExercise(
                                id: item.id,
                                exerciseId: newExerciseId,
                                notes: notes
                            )
                        },
                        onDeleteExercise: {
                            services.workout.deleteSessionExercise(id: item.id)
                        },
                        onUpdateSet: { setId, reps, weight, rpe, isWarmup in
                            services.workout.updateSet(
                                id: setId,
                                reps: reps,
                                weightValue: weight,
                                weightUnit: weightUnit,
                                rpe: rpe,
                                isWarmup: isWarmup
                            )
                        },
                        onDeleteSet: { setId in
                            services.workout.deleteSet(id: setId)
                        }
                    )
                }
            }
        }
        .clockdCard()
    }

    private func formatHMS(_ totalSeconds: Int) -> String {
        let h = totalSeconds / 3600
        let m = (totalSeconds % 3600) / 60
        let s = totalSeconds % 60
        return String(format: "%d:%02d:%02d", h, m, s)
    }
}

private struct SessionExerciseCard: View {
    let sessionExercise: SessionExerciseRecord
    let exerciseName: String
    let catalogExercises: [ExerciseRecord]
    let sets: [WorkoutSetRecord]
    let weightUnit: WeightUnit
    let onAddSet: (Int?, Double?, Double?, Bool) -> Void
    let onUpdateExercise: (UUID?, String?) -> Void
    let onDeleteExercise: () -> Void
    let onUpdateSet: (UUID, Int?, Double?, Double?, Bool) -> Void
    let onDeleteSet: (UUID) -> Void

    @State private var weightText = "135"
    @State private var repsText = "8"
    @State private var rpeText = ""
    @State private var isWarmup = false
    @State private var editingSet: WorkoutSetRecord?
    @State private var showEditExercise = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exerciseName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ClockdTheme.textPrimary)
                    if let notes = sessionExercise.notes, !notes.isEmpty {
                        Text(notes)
                            .font(.caption2)
                            .foregroundStyle(ClockdTheme.textSecondary)
                    }
                }
                Spacer()
                Menu {
                    Button {
                        showEditExercise = true
                    } label: {
                        Label("Edit Notes / Swap Exercise", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        onDeleteExercise()
                    } label: {
                        Label("Delete Exercise", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.subheadline)
                        .foregroundStyle(ClockdTheme.textSecondary)
                        .padding(4)
                }
            }

            ForEach(Array(sets.enumerated()), id: \.element.id) { idx, set in
                HStack(spacing: 8) {
                    Button {
                        editingSet = set
                    } label: {
                        HStack {
                            Text(set.isWarmup ? "W" : "\(idx + 1)")
                                .font(.caption.monospaced())
                                .foregroundStyle(set.isWarmup ? ClockdTheme.amber : ClockdTheme.textSecondary)
                                .frame(width: 22, alignment: .leading)

                            if let kg = set.weightKg {
                                Text(WeightConverter.formatted(kg, unit: weightUnit))
                                    .font(.caption.monospaced())
                                    .foregroundStyle(ClockdTheme.textPrimary)
                            }
                            if let reps = set.reps {
                                Text("× \(reps)")
                                    .font(.caption.monospaced())
                                    .foregroundStyle(ClockdTheme.textSecondary)
                            }
                            Spacer()
                            if let rpe = set.rpe {
                                Text("RPE \(String(format: "%.1f", rpe))")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(ClockdTheme.textSecondary)
                            }
                            Image(systemName: "pencil")
                                .font(.caption2)
                                .foregroundStyle(ClockdTheme.textSecondary)
                        }
                    }
                    .buttonStyle(.plain)

                    Button {
                        onDeleteSet(set.id)
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption2)
                            .foregroundStyle(ClockdTheme.danger)
                            .padding(4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Delete set")
                }
            }

            HStack(spacing: 8) {
                TextField(weightUnit.rawValue, text: $weightText)
                    .keyboardType(.decimalPad)
                    .frame(width: 66)
                    .padding(8)
                    .background(ClockdTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                TextField("reps", text: $repsText)
                    .keyboardType(.numberPad)
                    .frame(width: 54)
                    .padding(8)
                    .background(ClockdTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                TextField("RPE", text: $rpeText)
                    .keyboardType(.decimalPad)
                    .frame(width: 52)
                    .padding(8)
                    .background(ClockdTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                Toggle("W", isOn: $isWarmup)
                    .toggleStyle(.button)
                    .tint(ClockdTheme.amber)

                Spacer()

                Button("Log") {
                    onAddSet(
                        Int(repsText),
                        Double(weightText),
                        Double(rpeText),
                        isWarmup
                    )
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(ClockdTheme.amber)
                .foregroundStyle(ClockdTheme.obsidian)
                .clipShape(Capsule())
            }
        }
        .padding(12)
        .background(ClockdTheme.obsidian)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .sheet(item: $editingSet) { set in
            EditSetSheet(
                set: set,
                weightUnit: weightUnit,
                onSave: { reps, weight, rpe, warmup in
                    onUpdateSet(set.id, reps, weight, rpe, warmup)
                },
                onDelete: {
                    onDeleteSet(set.id)
                }
            )
        }
        .sheet(isPresented: $showEditExercise) {
            EditSessionExerciseSheet(
                sessionExercise: sessionExercise,
                catalogExercises: catalogExercises,
                onSave: { newExerciseId, notes in
                    onUpdateExercise(newExerciseId, notes)
                },
                onDelete: onDeleteExercise
            )
        }
    }
}

private struct EditSetSheet: View {
    @Environment(\.dismiss) private var dismiss
    let set: WorkoutSetRecord
    let weightUnit: WeightUnit
    let onSave: (Int?, Double?, Double?, Bool) -> Void
    let onDelete: () -> Void

    @State private var weightText: String
    @State private var repsText: String
    @State private var rpeText: String
    @State private var isWarmup: Bool

    init(
        set: WorkoutSetRecord,
        weightUnit: WeightUnit,
        onSave: @escaping (Int?, Double?, Double?, Bool) -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.set = set
        self.weightUnit = weightUnit
        self.onSave = onSave
        self.onDelete = onDelete

        if let kg = set.weightKg {
            let val = WeightConverter.fromStorageKg(kg, to: weightUnit)
            let formatted = val.truncatingRemainder(dividingBy: 1.0) == 0 ? "\(Int(val))" : String(format: "%.1f", val)
            _weightText = State(initialValue: formatted)
        } else {
            _weightText = State(initialValue: "")
        }
        _repsText = State(initialValue: set.reps.map(String.init) ?? "")
        _rpeText = State(initialValue: set.rpe.map { String(format: "%.1f", $0) } ?? "")
        _isWarmup = State(initialValue: set.isWarmup)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Set Details") {
                    TextField("Weight (\(weightUnit.rawValue))", text: $weightText)
                        .keyboardType(.decimalPad)
                    TextField("Reps", text: $repsText)
                        .keyboardType(.numberPad)
                    TextField("RPE (1–10)", text: $rpeText)
                        .keyboardType(.decimalPad)
                    Toggle("Warm-up Set", isOn: $isWarmup)
                        .tint(ClockdTheme.amber)
                }

                Section {
                    Button("Delete Set", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Edit Set")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(
                            Int(repsText),
                            Double(weightText),
                            Double(rpeText),
                            isWarmup
                        )
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct EditSessionExerciseSheet: View {
    @Environment(\.dismiss) private var dismiss
    let sessionExercise: SessionExerciseRecord
    let catalogExercises: [ExerciseRecord]
    let onSave: (UUID?, String?) -> Void
    let onDelete: () -> Void

    @State private var selectedExerciseId: UUID
    @State private var notesText: String

    init(
        sessionExercise: SessionExerciseRecord,
        catalogExercises: [ExerciseRecord],
        onSave: @escaping (UUID?, String?) -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.sessionExercise = sessionExercise
        self.catalogExercises = catalogExercises
        self.onSave = onSave
        self.onDelete = onDelete
        _selectedExerciseId = State(initialValue: sessionExercise.exerciseId)
        _notesText = State(initialValue: sessionExercise.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Exercise") {
                    if !catalogExercises.isEmpty {
                        Picker("Movement", selection: $selectedExerciseId) {
                            ForEach(catalogExercises) { ex in
                                Text(ex.name).tag(ex.id)
                            }
                        }
                    }
                    TextField("Exercise notes (optional)", text: $notesText, axis: .vertical)
                        .lineLimit(2...5)
                }

                Section {
                    Button("Delete Exercise & Sets", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Edit Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let changedExerciseId = selectedExerciseId == sessionExercise.exerciseId ? nil : selectedExerciseId
                        onSave(changedExerciseId, notesText)
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct ExercisePickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let exercises: [ExerciseRecord]
    let onSelect: (ExerciseRecord) -> Void
    let onCreateCustom: (String, MuscleGroup, EquipmentType, Bool) async -> ExerciseRecord?

    @State private var search = ""
    @State private var showCreate = false
    @State private var newName = ""
    @State private var newMuscle: MuscleGroup = .chest
    @State private var newEquipment: EquipmentType = .barbell
    @State private var isBodyweight = false

    private var filtered: [ExerciseRecord] {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return exercises }
        return exercises.filter { $0.name.lowercased().contains(q) }
    }

    var body: some View {
        NavigationStack {
            List {
                if showCreate {
                    Section("New Custom Exercise") {
                        TextField("Exercise name", text: $newName)
                        Picker("Primary muscle", selection: $newMuscle) {
                            ForEach(MuscleGroup.allCases) { m in
                                Text(m.displayName).tag(m)
                            }
                        }
                        Picker("Equipment", selection: $newEquipment) {
                            ForEach(EquipmentType.allCases) { e in
                                Text(e.displayName).tag(e)
                            }
                        }
                        Toggle("Bodyweight", isOn: $isBodyweight)
                        Button("Create & Add") {
                            Task {
                                if let created = await onCreateCustom(newName, newMuscle, newEquipment, isBodyweight) {
                                    onSelect(created)
                                    dismiss()
                                }
                            }
                        }
                        .foregroundStyle(ClockdTheme.amber)
                    }
                }

                Section {
                    ForEach(filtered) { ex in
                        Button {
                            onSelect(ex)
                            dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ex.name)
                                    .foregroundStyle(ClockdTheme.textPrimary)
                                Text("\(ex.primaryMuscle.displayName) • \(ex.equipment.displayName)")
                                    .font(.caption)
                                    .foregroundStyle(ClockdTheme.textSecondary)
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "Search exercises")
            .navigationTitle("Exercises")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(showCreate ? "List" : "Custom") {
                        showCreate.toggle()
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
