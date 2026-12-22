import AuthenticationServices
import CryptoKit
import Foundation
import Observation
import Supabase

@MainActor
@Observable
final class AuthService {
    private let supabase: SupabaseClient

    var currentUserId: UUID?
    var profile: Profile?
    var preferences: UserPreferences?
    var notificationSettings: NotificationSettings?
    var isLoading = true
    var errorMessage: String?
    var magicLinkSentTo: String?

    var onBeforeSignOut: (() async -> Void)?
    var onAfterSignOut: (() -> Void)?
    var onPreferencesChanged: ((UserPreferences) -> Void)?

    private var currentNonce: String?

    var isSignedIn: Bool { currentUserId != nil }
    var needsUsernameOnboarding: Bool {
        guard isSignedIn, let profile else { return false }
        let trimmed = profile.username?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty
    }

    init(supabase: SupabaseClient) {
        self.supabase = supabase
    }

    func bootstrap() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let session = try await supabase.auth.session
            currentUserId = session.user.id
            await loadAccountRecords(userId: session.user.id)
        } catch {
            currentUserId = nil
            profile = nil
            preferences = nil
            notificationSettings = nil
        }
    }

    func handleIncomingURL(_ url: URL) async {
        guard url.scheme == "clockd" else { return }
        do {
            let session = try await supabase.auth.session(from: url)
            currentUserId = session.user.id
            magicLinkSentTo = nil
            errorMessage = nil
            await loadAccountRecords(userId: session.user.id)
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "auth").userMessage
        }
    }

    // MARK: - Sign in with Apple

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = Self.randomNonceString()
        currentNonce = nonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(nonce)
    }

    func handleAppleAuthorization(_ result: Result<ASAuthorization, Error>) async {
        errorMessage = nil
        switch result {
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code != .canceled {
                errorMessage = error.localizedDescription
            }
        case .success(let authorization):
            guard
                let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                let tokenData = credential.identityToken,
                let idToken = String(data: tokenData, encoding: .utf8),
                let rawNonce = currentNonce
            else {
                errorMessage = "Unable to read Apple ID credential."
                return
            }

            do {
                let session = try await supabase.auth.signInWithIdToken(
                    credentials: OpenIDConnectCredentials(
                        provider: .apple,
                        idToken: idToken,
                        nonce: rawNonce
                    )
                )
                currentUserId = session.user.id
                currentNonce = nil

                // Apple only provides fullName on first authorization; save to profiles.display_name if present.
                if let fullName = credential.fullName {
                    let formatted = PersonNameComponentsFormatter.localizedString(
                        from: fullName,
                        style: .default
                    ).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !formatted.isEmpty {
                        let clamped = String(formatted.prefix(50))
                        try? await supabase
                            .from("profiles")
                            .update(ProfileUpdatePayload(displayName: clamped))
                            .eq("id", value: session.user.id.uuidString.lowercased())
                            .execute()
                    }
                }

                await loadAccountRecords(userId: session.user.id)
            } catch {
                errorMessage = PostgrestErrorMapper.map(error, context: "auth").userMessage
            }
        }
    }

    // MARK: - Email Magic Link

    func sendMagicLink(email: String) async {
        let cleaned = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            errorMessage = "Enter a valid email address."
            return
        }
        errorMessage = nil
        do {
            try await supabase.auth.signInWithOTP(
                email: cleaned,
                redirectTo: AppConfig.authRedirectURL,
                data: ["timezone": .string(TimeZone.current.identifier)]
            )
            magicLinkSentTo = cleaned
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "auth").userMessage
        }
    }

    func signOut() async {
        // Delete device_tokens row while still authenticated before signing out.
        if let onBeforeSignOut {
            await onBeforeSignOut()
        }
        try? await supabase.auth.signOut()
        onAfterSignOut?()
        currentUserId = nil
        profile = nil
        preferences = nil
        notificationSettings = nil
        magicLinkSentTo = nil
        errorMessage = nil
    }

    // MARK: - Account Records & Onboarding

    func loadAccountRecords(userId: UUID) async {
        let idStr = userId.uuidString.lowercased()
        do {
            let loadedProfile: Profile = try await supabase
                .from("profiles")
                .select()
                .eq("id", value: idStr)
                .single()
                .execute()
                .value
            profile = loadedProfile

            var loadedPrefs: UserPreferences = try await supabase
                .from("user_preferences")
                .select()
                .eq("user_id", value: idStr)
                .single()
                .execute()
                .value

            // On every launch, keep timezone in sync.
            let currentTZ = TimeZone.current.identifier
            if loadedPrefs.timezone != currentTZ {
                try? await supabase
                    .from("user_preferences")
                    .update(UserPreferencesUpdatePayload(timezone: currentTZ))
                    .eq("user_id", value: idStr)
                    .execute()
                loadedPrefs.timezone = currentTZ
            }
            preferences = loadedPrefs
            onPreferencesChanged?(loadedPrefs)

            let loadedNotifs: NotificationSettings = try await supabase
                .from("notification_settings")
                .select()
                .eq("user_id", value: idStr)
                .single()
                .execute()
                .value
            notificationSettings = loadedNotifs
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "profile").userMessage
        }
    }

    static func isValidUsername(_ candidate: String) -> Bool {
        let lower = candidate.lowercased()
        return lower.range(of: "^[a-z0-9_.]{3,20}$", options: .regularExpression) != nil
    }

    func saveOnboardingUsername(_ rawUsername: String, displayName: String?) async -> Bool {
        guard let userId = currentUserId else { return false }
        let normalized = rawUsername.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard Self.isValidUsername(normalized) else {
            errorMessage = "Username must be 3–20 characters using a-z, 0-9, _, or ."
            return false
        }
        errorMessage = nil

        let trimmedDisplay = displayName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let payload = ProfileUpdatePayload(
            username: normalized,
            displayName: (trimmedDisplay?.isEmpty == false) ? String(trimmedDisplay!.prefix(50)) : nil
        )

        do {
            try await supabase
                .from("profiles")
                .update(payload)
                .eq("id", value: userId.uuidString.lowercased())
                .execute()
            await loadAccountRecords(userId: userId)
            return true
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "username").userMessage
            return false
        }
    }

    func updateProfile(displayName: String?, homeGym: String?, avatarPath: String? = nil) async -> Bool {
        guard let userId = currentUserId else { return false }
        errorMessage = nil
        let payload = ProfileUpdatePayload(
            displayName: displayName?.trimmingCharacters(in: .whitespacesAndNewlines),
            avatarPath: avatarPath,
            homeGym: homeGym?.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        do {
            try await supabase
                .from("profiles")
                .update(payload)
                .eq("id", value: userId.uuidString.lowercased())
                .execute()
            await loadAccountRecords(userId: userId)
            return true
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "profile").userMessage
            return false
        }
    }

    func updatePreferences(_ updated: UserPreferences) async {
        guard let userId = currentUserId else { return }
        let payload = UserPreferencesUpdatePayload(
            timezone: updated.timezone,
            weightUnit: updated.weightUnit,
            defaultPrivacy: updated.defaultPrivacy,
            weeklyGoalSessions: updated.weeklyGoalSessions,
            streakMinActiveMinutes: updated.streakMinActiveMinutes,
            restTimerDefaultSeconds: updated.restTimerDefaultSeconds,
            blockAppsDuringWorkouts: updated.blockAppsDuringWorkouts,
            allowUnlockAnyway: updated.allowUnlockAnyway
        )
        do {
            try await supabase
                .from("user_preferences")
                .update(payload)
                .eq("user_id", value: userId.uuidString.lowercased())
                .execute()
            preferences = updated
            onPreferencesChanged?(updated)
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "preferences").userMessage
        }
    }

    func updateNotificationSettings(_ updated: NotificationSettings) async {
        guard let userId = currentUserId else { return }
        do {
            try await supabase
                .from("notification_settings")
                .update(updated)
                .eq("user_id", value: userId.uuidString.lowercased())
                .execute()
            notificationSettings = updated
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "notifications").userMessage
        }
    }

    // MARK: - Nonce Helpers

    private static func randomNonceString(length: Int = 32) -> String {
        precondition(length > 0)
        var randomBytes = [UInt8](repeating: 0, count: length)
        let errorCode = SecRandomCopyBytes(kSecRandomDefault, randomBytes.count, &randomBytes)
        if errorCode != errSecSuccess {
            fatalError("Unable to generate nonce. SecRandomCopyBytes failed with OSStatus \(errorCode)")
        }
        let charset: [Character] = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        return String(randomBytes.map { charset[Int($0) % charset.count] })
    }

    private static func sha256(_ input: String) -> String {
        let inputData = Data(input.utf8)
        let hashedData = SHA256.hash(data: inputData)
        return hashedData.map { String(format: "%02x", $0) }.joined()
    }
}
