import Foundation
import Observation
import Supabase
import SwiftData

@MainActor
@Observable
final class AppServices {
    let config: AppConfig
    let supabase: SupabaseClient
    let auth: AuthService
    let camera: CameraService
    let location: LocationService
    let notifications: NotificationService
    let storage: StorageService
    let sync: OfflineSyncEngine
    let workout: WorkoutEngine
    let social: SocialService
    let appBlocking: AppBlockingService
    let stats: StatsProviding

    var hasUnsyncedItems: Bool {
        sync.pendingCount > 0
            || !sync.permanentFailures.isEmpty
            || workout.activeSnapshot != nil
    }

    init(config: AppConfig, modelContext: ModelContext) {
        self.config = config
        let client = SupabaseClientProvider.makeClient(config: config)
        self.supabase = client

        let storageService = StorageService(supabase: client)
        let locationService = LocationService()
        let notificationService = NotificationService(supabase: client, config: config)
        let syncEngine = OfflineSyncEngine(
            supabase: client,
            storage: storageService,
            modelContext: modelContext
        )

        let authService = AuthService(supabase: client)
        let appBlockingService = AppBlockingService()
        let workoutEngine = WorkoutEngine(
            supabase: client,
            syncEngine: syncEngine,
            locationService: locationService,
            notificationService: notificationService,
            appBlocking: appBlockingService
        )
        let socialService = SocialService(supabase: client)

        syncEngine.onSessionAutoEndedByServer = { [weak workoutEngine] serverSession in
            workoutEngine?.reconcileServerSession(serverSession)
        }
        appBlockingService.onUnlockObserved = { [weak workoutEngine] in
            workoutEngine?.syncUnlockCountIfNeeded()
        }
        authService.onPreferencesChanged = { [weak appBlockingService] prefs in
            appBlockingService?.syncPreferenceFlags(
                blockDuringWorkouts: prefs.blockAppsDuringWorkouts,
                allowUnlockAnyway: prefs.allowUnlockAnyway
            )
        }
        authService.onBeforeSignOut = {
            await notificationService.unregisterCurrentDeviceToken()
        }
        authService.onAfterSignOut = {
            workoutEngine.clearLocalState()
            syncEngine.clearAll()
            socialService.clearLocalState()
        }

        self.auth = authService
        self.camera = CameraService()
        self.location = locationService
        self.notifications = notificationService
        self.storage = storageService
        self.sync = syncEngine
        self.workout = workoutEngine
        self.social = socialService
        self.appBlocking = appBlockingService
        self.stats = MockStatsProvider()
    }
}
