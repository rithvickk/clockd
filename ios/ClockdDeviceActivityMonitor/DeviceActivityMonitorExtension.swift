import DeviceActivity

final class DeviceActivityMonitorExtension: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        guard activity == .clockdWorkout else { return }
        if ClockdSharedStore.activeSessionId != nil && ClockdSharedStore.appsBlockedForSession {
            _ = ClockdSharedStore.applyWorkoutShield()
        }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        guard activity == .clockdWorkout else { return }
        if ClockdSharedStore.activeSessionId == nil {
            ClockdSharedStore.clearWorkoutShield()
        } else if ClockdSharedStore.appsBlockedForSession && ClockdSharedStore.isShieldApplied {
            _ = ClockdSharedStore.applyWorkoutShield()
        }
    }
}
