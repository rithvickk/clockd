import Foundation

enum LocalWorkoutStore {
    private static var appSupportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("Clockd", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static var photosDirectory: URL {
        let dir = appSupportDirectory.appendingPathComponent("PendingPhotos", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private static var activeSessionURL: URL {
        appSupportDirectory.appendingPathComponent("active_session.json")
    }

    private static var cachedHistoryURL: URL {
        appSupportDirectory.appendingPathComponent("local_history.json")
    }

    private static let encoder: JSONEncoder = {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        return enc
    }()

    private static let decoder: JSONDecoder = {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return dec
    }()

    static func saveActiveSnapshot(_ snapshot: LocalActiveWorkoutSnapshot?) {
        guard let snapshot else {
            try? FileManager.default.removeItem(at: activeSessionURL)
            return
        }
        if let data = try? encoder.encode(snapshot) {
            try? data.write(to: activeSessionURL, options: [.atomic])
        }
    }

    static func loadActiveSnapshot() -> LocalActiveWorkoutSnapshot? {
        guard let data = try? Data(contentsOf: activeSessionURL) else { return nil }
        return try? decoder.decode(LocalActiveWorkoutSnapshot.self, from: data)
    }

    static func saveLocalHistory(_ sessions: [WorkoutSessionRecord]) {
        if let data = try? encoder.encode(sessions) {
            try? data.write(to: cachedHistoryURL, options: [.atomic])
        }
    }

    static func loadLocalHistory() -> [WorkoutSessionRecord] {
        guard let data = try? Data(contentsOf: cachedHistoryURL) else { return [] }
        return (try? decoder.decode([WorkoutSessionRecord].self, from: data)) ?? []
    }

    static func savePhotoData(_ data: Data, fileName: String) throws -> URL {
        let url = photosDirectory.appendingPathComponent(fileName)
        try data.write(to: url, options: [.atomic])
        return url
    }

    static func loadPhotoData(fileName: String) -> Data? {
        let url = photosDirectory.appendingPathComponent(fileName)
        return try? Data(contentsOf: url)
    }

    static func deletePhoto(fileName: String) {
        let url = photosDirectory.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: url)
    }

    static func clearAllPendingPhotos() {
        let fm = FileManager.default
        if let files = try? fm.contentsOfDirectory(at: photosDirectory, includingPropertiesForKeys: nil) {
            for fileURL in files {
                try? fm.removeItem(at: fileURL)
            }
        }
    }
}
