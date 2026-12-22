import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

extension ManagedSettingsStore.Name {
    static let clockdWorkout = Self("clockd.workout")
}

extension DeviceActivityName {
    static let clockdWorkout = Self("clockd.workout")
}

enum ClockdSharedStore {
    static let appGroupID = "group.app.clockd.ios"
    static let unlockDarwinNotificationName = "app.clockd.ios.unlockAnyway"

    private enum Keys {
        static let selectionData = "clockd.shield.selectionData"
        static let blockDuringWorkouts = "clockd.shield.blockDuringWorkouts"
        static let allowUnlockAnyway = "clockd.shield.allowUnlockAnyway"
        static let activeSessionId = "clockd.shield.activeSessionId"
        static let appsBlockedForSession = "clockd.shield.appsBlockedForSession"
        static let unlockCount = "clockd.shield.unlockCount"
        static let isShieldApplied = "clockd.shield.isShieldApplied"
        static let needsUnlockSync = "clockd.shield.needsUnlockSync"
    }

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static var blockAppsDuringWorkouts: Bool {
        get { defaults.bool(forKey: Keys.blockDuringWorkouts) }
        set { defaults.set(newValue, forKey: Keys.blockDuringWorkouts) }
    }

    static var allowUnlockAnyway: Bool {
        get {
            if defaults.object(forKey: Keys.allowUnlockAnyway) == nil { return true }
            return defaults.bool(forKey: Keys.allowUnlockAnyway)
        }
        set { defaults.set(newValue, forKey: Keys.allowUnlockAnyway) }
    }

    static var activeSessionId: UUID? {
        get {
            guard let raw = defaults.string(forKey: Keys.activeSessionId) else { return nil }
            return UUID(uuidString: raw)
        }
        set {
            defaults.set(newValue?.uuidString.lowercased(), forKey: Keys.activeSessionId)
        }
    }

    static var appsBlockedForSession: Bool {
        get { defaults.bool(forKey: Keys.appsBlockedForSession) }
        set { defaults.set(newValue, forKey: Keys.appsBlockedForSession) }
    }

    static var unlockCount: Int {
        get { max(0, defaults.integer(forKey: Keys.unlockCount)) }
        set { defaults.set(max(0, newValue), forKey: Keys.unlockCount) }
    }

    static var isShieldApplied: Bool {
        get { defaults.bool(forKey: Keys.isShieldApplied) }
        set { defaults.set(newValue, forKey: Keys.isShieldApplied) }
    }

    static var needsUnlockSync: Bool {
        get { defaults.bool(forKey: Keys.needsUnlockSync) }
        set { defaults.set(newValue, forKey: Keys.needsUnlockSync) }
    }

    static func saveSelection(_ selection: FamilyActivitySelection) {
        if let data = try? JSONEncoder().encode(selection) {
            defaults.set(data, forKey: Keys.selectionData)
        }
    }

    static func loadSelection() -> FamilyActivitySelection {
        guard let data = defaults.data(forKey: Keys.selectionData),
              let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)
        else {
            return FamilyActivitySelection()
        }
        return selection
    }

    static func hasSelectedTokens(_ selection: FamilyActivitySelection) -> Bool {
        !selection.applicationTokens.isEmpty
            || !selection.categoryTokens.isEmpty
            || !selection.webDomainTokens.isEmpty
    }

    @discardableResult
    static func applyWorkoutShield(selection: FamilyActivitySelection? = nil) -> Bool {
        let resolved = selection ?? loadSelection()
        guard hasSelectedTokens(resolved) else {
            clearWorkoutShield()
            return false
        }

        let store = ManagedSettingsStore(named: .clockdWorkout)
        store.shield.applications = resolved.applicationTokens.isEmpty ? nil : resolved.applicationTokens
        store.shield.applicationCategories = resolved.categoryTokens.isEmpty
            ? nil
            : .specific(resolved.categoryTokens)
        store.shield.webDomains = resolved.webDomainTokens.isEmpty ? nil : resolved.webDomainTokens
        isShieldApplied = true
        return true
    }

    static func clearWorkoutShield() {
        let store = ManagedSettingsStore(named: .clockdWorkout)
        store.clearAllSettings()
        isShieldApplied = false
    }

    /// Called by ShieldActionExtension when user taps "Unlock anyway".
    @discardableResult
    static func recordUnlockAnyway() -> Int {
        guard allowUnlockAnyway else { return unlockCount }
        let next = unlockCount + 1
        unlockCount = next
        needsUnlockSync = true
        clearWorkoutShield()

        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(unlockDarwinNotificationName as CFString),
            nil,
            nil,
            true
        )
        return next
    }

    static func resetSessionState() {
        clearWorkoutShield()
        activeSessionId = nil
        appsBlockedForSession = false
        unlockCount = 0
        needsUnlockSync = false
    }
}
