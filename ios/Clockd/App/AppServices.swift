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
    let stats: StatsProviding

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

        self.auth = AuthService(supabase: client)
        self.camera = CameraService()
        self.location = locationService
        self.notifications = notificationService
        self.storage = storageService
        self.sync = syncEngine
        self.workout = WorkoutEngine(
            supabase: client,
            syncEngine: syncEngine,
            locationService: locationService,
            notificationService: notificationService
        )
        self.social = SocialService(supabase: client)
        self.stats = MockStatsProvider()
    }
}
