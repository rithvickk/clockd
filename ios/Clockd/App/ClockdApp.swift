import SwiftData
import SwiftUI
import UIKit

@MainActor
final class ClockdAppDelegate: NSObject, UIApplicationDelegate {
    var onRegisterDeviceToken: ((Data) -> Void)?

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        onRegisterDeviceToken?(deviceToken)
    }
}

@main
struct ClockdApp: App {
    @UIApplicationDelegateAdaptor(ClockdAppDelegate.self) private var appDelegate

    private let modelContainer: ModelContainer
    private let configResult: Result<AppConfig, Error>

    init() {
        do {
            self.modelContainer = try ModelContainer(for: QueuedSyncOperation.self)
        } catch {
            fatalError("Failed to initialize SwiftData ModelContainer: \(error)")
        }

        do {
            let loaded = try AppConfig.load()
            self.configResult = .success(loaded)
        } catch {
            self.configResult = .failure(error)
        }
    }

    var body: some Scene {
        WindowGroup {
            switch configResult {
            case .success(let config):
                ConfiguredAppContainer(
                    config: config,
                    modelContext: modelContainer.mainContext,
                    appDelegate: appDelegate
                )
            case .failure(let error):
                ConfigurationErrorView(message: error.localizedDescription)
            }
        }
        .modelContainer(modelContainer)
    }
}

private struct ConfiguredAppContainer: View {
    let config: AppConfig
    let appDelegate: ClockdAppDelegate

    @State private var services: AppServices

    init(config: AppConfig, modelContext: ModelContext, appDelegate: ClockdAppDelegate) {
        self.config = config
        self.appDelegate = appDelegate
        let container = AppServices(config: config, modelContext: modelContext)
        _services = State(initialValue: container)
    }

    var body: some View {
        RootView(services: services)
            .preferredColorScheme(.dark)
            .onOpenURL { url in
                Task {
                    await services.auth.handleIncomingURL(url)
                }
            }
            .task {
                appDelegate.onRegisterDeviceToken = { tokenData in
                    Task {
                        await services.notifications.registerDeviceToken(tokenData)
                    }
                }
                await services.auth.bootstrap()
            }
    }
}

private struct ConfigurationErrorView: View {
    let message: String

    var body: some View {
        ZStack {
            ClockdTheme.obsidian.ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "key.slash.fill")
                    .font(.largeTitle)
                    .foregroundStyle(ClockdTheme.amber)
                Text("Supabase Configuration Required")
                    .font(.title3.bold())
                    .foregroundStyle(ClockdTheme.textPrimary)
                Text(message)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ClockdTheme.textSecondary)
                    .padding(.horizontal)
            }
            .padding()
        }
    }
}
