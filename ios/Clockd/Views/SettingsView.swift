import FamilyControls
import PhotosUI
import SwiftUI

struct SettingsView: View {
    let services: AppServices

    @State private var displayName = ""
    @State private var homeGym = ""
    @State private var newTagName = ""
    @State private var selectedAvatarItem: PhotosPickerItem?
    @State private var showFamilyPicker = false
    @State private var showSignOutWarning = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Profile") {
                    Text("@\(services.auth.profile?.username ?? "unset")")
                        .font(.subheadline.monospaced())
                        .foregroundStyle(ClockdTheme.amber)
                    TextField("Display name", text: $displayName)
                    TextField("Home gym", text: $homeGym)

                    PhotosPicker(selection: $selectedAvatarItem, matching: .images) {
                        Label("Upload Avatar", systemImage: "person.crop.circle.badge.plus")
                    }

                    Button("Save Profile") {
                        Task {
                            _ = await services.auth.updateProfile(
                                displayName: displayName,
                                homeGym: homeGym
                            )
                        }
                    }
                }

                if var prefs = services.auth.preferences {
                    Section("Preferences") {
                        Picker("Weight Unit", selection: Binding(
                            get: { prefs.weightUnit },
                            set: { newVal in
                                prefs.weightUnit = newVal
                                Task { await services.auth.updatePreferences(prefs) }
                            }
                        )) {
                            ForEach(WeightUnit.allCases) { unit in
                                Text(unit.rawValue.uppercased()).tag(unit)
                            }
                        }

                        Picker("Default Privacy", selection: Binding(
                            get: { prefs.defaultPrivacy },
                            set: { newVal in
                                prefs.defaultPrivacy = newVal
                                Task { await services.auth.updatePreferences(prefs) }
                            }
                        )) {
                            ForEach(PrivacyLevel.allCases) { level in
                                Text(level.displayName).tag(level)
                            }
                        }

                        Stepper("Weekly goal: \(prefs.weeklyGoalSessions) sessions", value: Binding(
                            get: { prefs.weeklyGoalSessions },
                            set: { newVal in
                                prefs.weeklyGoalSessions = newVal
                                Task { await services.auth.updatePreferences(prefs) }
                            }
                        ), in: 1...7)

                        Stepper("Streak min: \(prefs.streakMinActiveMinutes) min", value: Binding(
                            get: { prefs.streakMinActiveMinutes },
                            set: { newVal in
                                prefs.streakMinActiveMinutes = newVal
                                Task { await services.auth.updatePreferences(prefs) }
                            }
                        ), in: 5...240, step: 5)

                        Stepper("Rest timer: \(prefs.restTimerDefaultSeconds)s", value: Binding(
                            get: { prefs.restTimerDefaultSeconds },
                            set: { newVal in
                                prefs.restTimerDefaultSeconds = newVal
                                Task { await services.auth.updatePreferences(prefs) }
                            }
                        ), in: 10...900, step: 15)
                    }

                    Section("App Blocking (Screen Time)") {
                        HStack {
                            Text("Screen Time Access")
                            Spacer()
                            Text(screenTimeStatusLabel(services.appBlocking.authorizationStatus))
                                .font(.caption.monospaced())
                                .foregroundStyle(
                                    services.appBlocking.authorizationStatus == .approved
                                        ? ClockdTheme.amber
                                        : ClockdTheme.textSecondary
                                )
                        }

                        if services.appBlocking.authorizationStatus != .approved {
                            Button("Authorize Screen Time") {
                                Task { await services.appBlocking.requestAuthorization() }
                            }
                        }

                        Toggle("Block Apps During Workouts", isOn: Binding(
                            get: { prefs.blockAppsDuringWorkouts },
                            set: { newVal in
                                prefs.blockAppsDuringWorkouts = newVal
                                Task { await services.auth.updatePreferences(prefs) }
                            }
                        ))
                        .tint(ClockdTheme.amber)

                        Toggle("Allow Unlock Anyway", isOn: Binding(
                            get: { prefs.allowUnlockAnyway },
                            set: { newVal in
                                prefs.allowUnlockAnyway = newVal
                                Task { await services.auth.updatePreferences(prefs) }
                            }
                        ))
                        .tint(ClockdTheme.amber)

                        Button {
                            showFamilyPicker = true
                        } label: {
                            HStack {
                                Text("Blocked Apps")
                                Spacer()
                                Text(services.appBlocking.selectedSummary)
                                    .font(.caption)
                                    .foregroundStyle(ClockdTheme.textSecondary)
                            }
                        }

                        if let err = services.appBlocking.errorMessage {
                            Text(err)
                                .font(.caption)
                                .foregroundStyle(ClockdTheme.danger)
                        }
                    }
                }

                if var notifs = services.auth.notificationSettings {
                    Section("Notifications") {
                        notifToggle("Friend Requests", binding: Binding(
                            get: { notifs.friendRequests },
                            set: { notifs.friendRequests = $0; Task { await services.auth.updateNotificationSettings(notifs) } }
                        ))
                        notifToggle("Kudos", binding: Binding(
                            get: { notifs.kudos },
                            set: { notifs.kudos = $0; Task { await services.auth.updateNotificationSettings(notifs) } }
                        ))
                        notifToggle("Comments", binding: Binding(
                            get: { notifs.comments },
                            set: { notifs.comments = $0; Task { await services.auth.updateNotificationSettings(notifs) } }
                        ))
                        notifToggle("Messages", binding: Binding(
                            get: { notifs.messages },
                            set: { notifs.messages = $0; Task { await services.auth.updateNotificationSettings(notifs) } }
                        ))
                        notifToggle("Nudges", binding: Binding(
                            get: { notifs.nudges },
                            set: { notifs.nudges = $0; Task { await services.auth.updateNotificationSettings(notifs) } }
                        ))
                        notifToggle("Friend Started Workout", binding: Binding(
                            get: { notifs.friendStartedWorkout },
                            set: { notifs.friendStartedWorkout = $0; Task { await services.auth.updateNotificationSettings(notifs) } }
                        ))
                        notifToggle("Streak Reminder", binding: Binding(
                            get: { notifs.streakReminder },
                            set: { notifs.streakReminder = $0; Task { await services.auth.updateNotificationSettings(notifs) } }
                        ))
                    }
                }

                Section("Workout Tags") {
                    HStack {
                        TextField("New tag (e.g. Push)", text: $newTagName)
                        Button("Add") {
                            let name = newTagName
                            newTagName = ""
                            Task { _ = await services.workout.createTag(name: name, colorHex: "#F2C94C") }
                        }
                    }
                    ForEach(services.workout.userTags) { tag in
                        Text(tag.name)
                    }
                }

                Section("Sync Queue") {
                    HStack {
                        Text("Pending operations")
                        Spacer()
                        Text("\(services.sync.pendingCount)")
                            .font(.subheadline.monospaced())
                    }
                    Button("Sync Now") {
                        Task { await services.sync.drainQueue() }
                    }
                }

                Section {
                    Button("Sign Out", role: .destructive) {
                        if services.hasUnsyncedItems {
                            showSignOutWarning = true
                        } else {
                            Task { await services.auth.signOut() }
                        }
                    }
                }
            }
            .navigationTitle("Profile & Settings")
            .navigationBarTitleDisplayMode(.inline)
            .alert("Unsynced Workout Data", isPresented: $showSignOutWarning) {
                Button("Sign Out & Discard", role: .destructive) {
                    Task { await services.auth.signOut() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(signOutWarningMessage)
            }
            .onAppear {
                displayName = services.auth.profile?.displayName ?? ""
                homeGym = services.auth.profile?.homeGym ?? ""
                services.appBlocking.refreshStatus()
            }
            .familyActivityPicker(
                isPresented: $showFamilyPicker,
                selection: Binding(
                    get: { services.appBlocking.selection },
                    set: { services.appBlocking.updateSelection($0) }
                )
            )
            .onChange(of: selectedAvatarItem) { _, newItem in
                guard let newItem, let userId = services.auth.currentUserId else { return }
                Task {
                    if let raw = try? await newItem.loadTransferable(type: Data.self),
                       let jpeg = CameraService.compressJPEG(data: raw, maxLongEdge: 800, quality: 0.8)
                    {
                        let path = StorageService.avatarPath(userId: userId)
                        try? await services.storage.uploadJPEG(
                            bucket: StorageService.avatarsBucket,
                            path: path,
                            data: jpeg
                        )
                        _ = await services.auth.updateProfile(
                            displayName: displayName,
                            homeGym: homeGym,
                            avatarPath: path
                        )
                    }
                }
            }
        }
    }

    private var signOutWarningMessage: String {
        var parts: [String] = []
        if services.workout.activeSnapshot != nil {
            parts.append("an active workout")
        }
        let queued = services.sync.pendingCount + services.sync.permanentFailures.count
        if queued > 0 {
            parts.append("\(queued) unsynced item(s)")
        }
        let detail = parts.isEmpty ? "unsynced local data" : parts.joined(separator: " and ")
        return "You have \(detail). Signing out clears your local workout, history, sync queue, and pending photos."
    }

    private func notifToggle(_ title: String, binding: Binding<Bool>) -> some View {
        Toggle(title, isOn: binding)
            .tint(ClockdTheme.amber)
    }

    private func screenTimeStatusLabel(_ status: AuthorizationStatus) -> String {
        switch status {
        case .approved: "Approved"
        case .denied: "Denied"
        case .notDetermined: "Not Authorized"
        @unknown default: "Unknown"
        }
    }
}
