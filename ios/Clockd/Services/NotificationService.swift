import Foundation
import Supabase
import UIKit
import UserNotifications

@MainActor
final class NotificationService {
    private let supabase: SupabaseClient
    private let config: AppConfig

    private static let pauseTimeoutNotificationID = "clockd.pause.timeout.20m"
    private static let storedDeviceTokenKey = "clockd.registered_device_token"

    init(supabase: SupabaseClient, config: AppConfig) {
        self.supabase = supabase
        self.config = config
    }

    func requestAuthorizationAndRegisterAPNs() async {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        if granted {
            UIApplication.shared.registerForRemoteNotifications()
        }
    }

    func registerDeviceToken(_ deviceToken: Data) async {
        let hexToken = deviceToken.map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.set(hexToken, forKey: Self.storedDeviceTokenKey)
        let params = RegisterDeviceTokenParams(
            pToken: hexToken,
            pEnvironment: config.apnsEnvironment,
            pAppVersion: config.appVersion
        )
        _ = try? await supabase
            .rpc("register_device_token", params: params)
            .execute()
    }

    /// Deletes this device's `device_tokens` row while still authenticated.
    func unregisterCurrentDeviceToken() async {
        guard let hexToken = UserDefaults.standard.string(forKey: Self.storedDeviceTokenKey),
              !hexToken.isEmpty
        else { return }

        _ = try? await supabase
            .from("device_tokens")
            .delete()
            .eq("token", value: hexToken)
            .execute()

        UserDefaults.standard.removeObject(forKey: Self.storedDeviceTokenKey)
    }

    func schedulePauseTimeoutReminder(pauseStartedAt: Date) {
        let fireDate = pauseStartedAt.addingTimeInterval(20 * 60)
        let interval = fireDate.timeIntervalSinceNow
        guard interval > 1 else { return }

        let content = UNMutableNotificationContent()
        content.title = "Workout Paused for 20 Minutes"
        content.body = "Your paused Clockd session was automatically ended at the 20-minute mark."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(
            identifier: Self.pauseTimeoutNotificationID,
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
    }

    func cancelPauseTimeoutReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [Self.pauseTimeoutNotificationID]
        )
    }
}
