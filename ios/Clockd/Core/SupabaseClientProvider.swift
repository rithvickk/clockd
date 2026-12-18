import Foundation
import Supabase

enum SupabaseClientProvider {
    static func makeClient(config: AppConfig) -> SupabaseClient {
        SupabaseClient(
            supabaseURL: config.supabaseURL,
            supabaseKey: config.supabasePublishableKey,
            options: SupabaseClientOptions(
                auth: .init(
                    redirectToURL: AppConfig.authRedirectURL
                )
            )
        )
    }
}
