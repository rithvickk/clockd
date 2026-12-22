import ManagedSettings
import ManagedSettingsUI
import UIKit

final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    private let bgColor = UIColor(red: 11 / 255, green: 11 / 255, blue: 12 / 255, alpha: 1)
    private let titleColor = UIColor(red: 245 / 255, green: 245 / 255, blue: 245 / 255, alpha: 1)
    private let subtitleColor = UIColor(red: 156 / 255, green: 163 / 255, blue: 175 / 255, alpha: 1)
    private let accentColor = UIColor(red: 242 / 255, green: 201 / 255, blue: 76 / 255, alpha: 1)
    private let darkTextColor = UIColor(red: 11 / 255, green: 11 / 255, blue: 12 / 255, alpha: 1)

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        makeConfiguration()
    }

    override func configuration(
        shielding application: Application,
        in category: ActivityCategory
    ) -> ShieldConfiguration {
        makeConfiguration()
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        makeConfiguration()
    }

    override func configuration(
        shielding webDomain: WebDomain,
        in category: ActivityCategory
    ) -> ShieldConfiguration {
        makeConfiguration()
    }

    private func makeConfiguration() -> ShieldConfiguration {
        let allowUnlock = ClockdSharedStore.allowUnlockAnyway
        let unlocks = ClockdSharedStore.unlockCount
        let subtitleText = unlocks > 0
            ? "Workout in progress. Unlocked \(unlocks)× so far — stay locked in."
            : "Workout in progress. Put the phone down and lift."

        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: bgColor,
            icon: UIImage(systemName: "dumbbell.fill")?.withTintColor(accentColor, renderingMode: .alwaysOriginal),
            title: ShieldConfiguration.Label(text: "Clockd Shield", color: titleColor),
            subtitle: ShieldConfiguration.Label(text: subtitleText, color: subtitleColor),
            primaryButtonLabel: ShieldConfiguration.Label(text: "Back to Workout", color: darkTextColor),
            primaryButtonBackgroundColor: accentColor,
            secondaryButtonLabel: allowUnlock
                ? ShieldConfiguration.Label(text: "Unlock anyway", color: subtitleColor)
                : nil
        )
    }
}
