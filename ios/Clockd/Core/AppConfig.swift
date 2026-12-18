import Foundation

enum AppConfigError: LocalizedError {
    case missingSupabaseURL
    case invalidSupabaseURL(String)
    case missingPublishableKey

    var errorDescription: String? {
        switch self {
        case .missingSupabaseURL:
            return "SUPABASE_URL is missing. Copy ios/Config/Secrets.example.xcconfig to ios/Config/Secrets.xcconfig."
        case .invalidSupabaseURL(let raw):
            return "SUPABASE_URL is invalid: \(raw)"
        case .missingPublishableKey:
            return "SUPABASE_PUBLISHABLE_KEY is missing in ios/Config/Secrets.xcconfig."
        }
    }
}

struct AppConfig: Sendable {
    let supabaseURL: URL
    let supabasePublishableKey: String
    let apnsEnvironment: APNsEnvironment
    let appVersion: String

    static let authRedirectURL = URL(string: "clockd://auth-callback")!

    static func load() throws -> AppConfig {
        let info = Bundle.main.infoDictionary ?? [:]
        let rawURL = (info["SUPABASE_URL"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let rawKey = (info["SUPABASE_PUBLISHABLE_KEY"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !rawURL.isEmpty, !rawURL.contains("YOUR_PROJECT_REF") else {
            throw AppConfigError.missingSupabaseURL
        }
        guard let url = URL(string: rawURL), let scheme = url.scheme, scheme.hasPrefix("http") else {
            throw AppConfigError.invalidSupabaseURL(rawURL)
        }
        guard !rawKey.isEmpty, !rawKey.contains("YOUR_SUPABASE_PUBLISHABLE_KEY") else {
            throw AppConfigError.missingPublishableKey
        }

        #if DEBUG
        let env: APNsEnvironment = .sandbox
        #else
        let env: APNsEnvironment = .production
        #endif

        let version = info["CFBundleShortVersionString"] as? String ?? "1.0.0"

        return AppConfig(
            supabaseURL: url,
            supabasePublishableKey: rawKey,
            apnsEnvironment: env,
            appVersion: version
        )
    }
}
