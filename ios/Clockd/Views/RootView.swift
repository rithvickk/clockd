import SwiftUI

struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    let services: AppServices

    var body: some View {
        Group {
            if services.auth.isLoading {
                ZStack {
                    ClockdTheme.obsidian.ignoresSafeArea()
                    VStack(spacing: 12) {
                        ProgressView()
                            .tint(ClockdTheme.amber)
                        Text("CLOCKD")
                            .font(.caption.monospaced().weight(.semibold))
                            .tracking(4)
                            .foregroundStyle(ClockdTheme.textSecondary)
                    }
                }
            } else if !services.auth.isSignedIn {
                AuthView(auth: services.auth)
            } else if services.auth.needsUsernameOnboarding {
                OnboardingView(auth: services.auth)
            } else {
                MainTabView(services: services)
                    .task(id: services.auth.currentUserId) {
                        guard let userId = services.auth.currentUserId else { return }
                        services.appBlocking.refreshStatus()
                        services.workout.checkAndHandlePauseTimeoutIfNeeded()
                        services.workout.syncUnlockCountIfNeeded()
                        await services.notifications.requestAuthorizationAndRegisterAPNs()
                        await services.workout.loadCatalogs(userId: userId)
                        await services.social.refreshAll(myUserId: userId)
                        await services.sync.drainQueue()
                    }
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                services.appBlocking.refreshStatus()
                services.workout.checkAndHandlePauseTimeoutIfNeeded()
                services.workout.syncUnlockCountIfNeeded()
                Task {
                    await services.sync.drainQueue()
                }
            }
        }
    }
}

private struct MainTabView: View {
    let services: AppServices
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            WorkoutView(services: services)
                .tabItem {
                    Label("Clock In", systemImage: "camera.circle.fill")
                }
                .tag(0)

            HistoryView(services: services)
                .tabItem {
                    Label("Log", systemImage: "clock.arrow.circlepath")
                }
                .tag(1)

            SocialView(services: services)
                .tabItem {
                    Label("Friends", systemImage: "person.2.fill")
                }
                .tag(2)

            CrewsView(services: services)
                .tabItem {
                    Label("Crews", systemImage: "shield.lefthalf.filled")
                }
                .tag(3)

            SettingsView(services: services)
                .tabItem {
                    Label("Profile", systemImage: "slider.horizontal.3")
                }
                .tag(4)
        }
        .tint(ClockdTheme.amber)
    }
}
