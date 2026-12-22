import DeviceActivity
import FamilyControls
import Foundation
import Observation

extension Notification.Name {
    static let clockdUnlockAnywayObserved = Notification.Name("app.clockd.ios.unlockAnywayObserved")
}

private let darwinUnlockCallback: CFNotificationCallback = { _, _, _, _, _ in
    DispatchQueue.main.async {
        NotificationCenter.default.post(name: .clockdUnlockAnywayObserved, object: nil)
    }
}

@MainActor
@Observable
final class AppBlockingService {
    var authorizationStatus: AuthorizationStatus = AuthorizationCenter.shared.authorizationStatus
    var selection: FamilyActivitySelection = ClockdSharedStore.loadSelection()
    var isShieldApplied: Bool = ClockdSharedStore.isShieldApplied
    var unlockCount: Int = ClockdSharedStore.unlockCount
    var errorMessage: String?

    var onUnlockObserved: (() -> Void)?

    private let activityCenter = DeviceActivityCenter()
    private var notificationObserver: NSObjectProtocol?

    var hasSelectedApps: Bool {
        ClockdSharedStore.hasSelectedTokens(selection)
    }

    var selectedSummary: String {
        let apps = selection.applicationTokens.count
        let cats = selection.categoryTokens.count
        let domains = selection.webDomainTokens.count
        let total = apps + cats + domains
        guard total > 0 else { return "None selected" }
        return "\(apps) apps, \(cats) categories, \(domains) sites"
    }

    init() {
        registerDarwinObserver()
    }

    func refreshStatus() {
        authorizationStatus = AuthorizationCenter.shared.authorizationStatus
        isShieldApplied = ClockdSharedStore.isShieldApplied
        unlockCount = ClockdSharedStore.unlockCount
    }

    func requestAuthorization() async {
        errorMessage = nil
        #if targetEnvironment(simulator)
        errorMessage = "Screen Time authorization requires a physical iPhone."
        return
        #else
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            authorizationStatus = AuthorizationCenter.shared.authorizationStatus
        } catch {
            authorizationStatus = AuthorizationCenter.shared.authorizationStatus
            errorMessage = error.localizedDescription
        }
        #endif
    }

    func updateSelection(_ newSelection: FamilyActivitySelection) {
        selection = newSelection
        ClockdSharedStore.saveSelection(newSelection)
        if ClockdSharedStore.activeSessionId != nil && ClockdSharedStore.isShieldApplied {
            isShieldApplied = ClockdSharedStore.applyWorkoutShield(selection: newSelection)
        }
    }

    func syncPreferenceFlags(blockDuringWorkouts: Bool, allowUnlockAnyway: Bool) {
        ClockdSharedStore.blockAppsDuringWorkouts = blockDuringWorkouts
        ClockdSharedStore.allowUnlockAnyway = allowUnlockAnyway
    }

    @discardableResult
    func beginWorkoutBlocking(
        sessionId: UUID,
        blockDuringWorkouts: Bool,
        allowUnlockAnyway: Bool
    ) -> Bool {
        syncPreferenceFlags(
            blockDuringWorkouts: blockDuringWorkouts,
            allowUnlockAnyway: allowUnlockAnyway
        )
        ClockdSharedStore.activeSessionId = sessionId
        ClockdSharedStore.unlockCount = 0
        ClockdSharedStore.needsUnlockSync = false
        unlockCount = 0

        guard blockDuringWorkouts, hasSelectedApps else {
            ClockdSharedStore.appsBlockedForSession = false
            ClockdSharedStore.clearWorkoutShield()
            isShieldApplied = false
            return false
        }

        let applied = ClockdSharedStore.applyWorkoutShield(selection: selection)
        ClockdSharedStore.appsBlockedForSession = applied
        isShieldApplied = applied

        if applied {
            let schedule = DeviceActivitySchedule(
                intervalStart: DateComponents(hour: 0, minute: 0),
                intervalEnd: DateComponents(hour: 23, minute: 59),
                repeats: true
            )
            try? activityCenter.startMonitoring(.clockdWorkout, during: schedule)
        }

        return applied
    }

    func relockDuringWorkout() {
        guard ClockdSharedStore.activeSessionId != nil,
              ClockdSharedStore.appsBlockedForSession
        else { return }
        isShieldApplied = ClockdSharedStore.applyWorkoutShield(selection: selection)
    }

    func endWorkoutBlocking() {
        activityCenter.stopMonitoring([.clockdWorkout])
        ClockdSharedStore.resetSessionState()
        isShieldApplied = false
        unlockCount = 0
    }

    func consumePendingUnlockCount(currentSessionId: UUID) -> Int? {
        guard ClockdSharedStore.activeSessionId == currentSessionId else { return nil }
        refreshStatus()
        guard ClockdSharedStore.needsUnlockSync else { return nil }
        ClockdSharedStore.needsUnlockSync = false
        return unlockCount
    }

    private func registerDarwinObserver() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterAddObserver(
            center,
            nil,
            darwinUnlockCallback,
            ClockdSharedStore.unlockDarwinNotificationName as CFString,
            nil,
            .deliverImmediately
        )

        notificationObserver = NotificationCenter.default.addObserver(
            forName: .clockdUnlockAnywayObserved,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.refreshStatus()
                self.onUnlockObserved?()
            }
        }
    }
}
