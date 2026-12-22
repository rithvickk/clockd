import Foundation
import Supabase

actor StorageService {
    static let sessionPhotosBucket = "session-photos"
    static let avatarsBucket = "avatars"

    private let supabase: SupabaseClient
    private var signedURLCache: [String: (url: URL, expiresAt: Date)] = [:]

    init(supabase: SupabaseClient) {
        self.supabase = supabase
    }

    static func sessionPhotoPath(
        userId: UUID,
        sessionId: UUID,
        fileName: String
    ) -> String {
        "\(userId.uuidString.lowercased())/\(sessionId.uuidString.lowercased())/\(fileName)"
    }

    static func avatarPath(userId: UUID) -> String {
        "\(userId.uuidString.lowercased())/avatar.jpg"
    }

    func uploadJPEG(bucket: String, path: String, data: Data) async throws {
        try await supabase.storage
            .from(bucket)
            .upload(
                path,
                data: data,
                options: FileOptions(contentType: "image/jpeg", upsert: true)
            )
    }

    func signedSessionPhotoURL(path: String, expiresIn: Int = 3600) async throws -> URL {
        if let cached = signedURLCache[path], cached.expiresAt > Date().addingTimeInterval(60) {
            return cached.url
        }
        let url = try await supabase.storage
            .from(Self.sessionPhotosBucket)
            .createSignedURL(path: path, expiresIn: expiresIn)
        signedURLCache[path] = (url, Date().addingTimeInterval(TimeInterval(expiresIn)))
        return url
    }

    func signedSessionPhotoURLs(paths: [String], expiresIn: Int = 3600) async throws -> [String: URL] {
        guard !paths.isEmpty else { return [:] }
        let signedResults = try await supabase.storage
            .from(Self.sessionPhotosBucket)
            .createSignedURLs(paths: paths, expiresIn: expiresIn)
        var result: [String: URL] = [:]
        let expiry = Date().addingTimeInterval(TimeInterval(expiresIn))
        for entry in signedResults {
            if case .success(let path, let url) = entry {
                result[path] = url
                signedURLCache[path] = (url, expiry)
            }
        }
        return result
    }

    func publicAvatarURL(path: String) throws -> URL {
        try supabase.storage
            .from(Self.avatarsBucket)
            .getPublicURL(path: path)
    }
}
