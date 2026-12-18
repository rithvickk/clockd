import Foundation

enum PrivacyLevel: String, Codable, CaseIterable, Identifiable, Sendable {
    case `private` = "private"
    case friends = "friends"
    case crew = "crew"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .private: return "Private"
        case .friends: return "Friends"
        case .crew: return "Crew"
        }
    }
}

enum SessionMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case stopwatch = "stopwatch"
    case countdown = "countdown"
    case interval = "interval"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .stopwatch: return "Stopwatch"
        case .countdown: return "Countdown"
        case .interval: return "Intervals"
        }
    }
}

enum SessionStatus: String, Codable, Sendable {
    case inProgress = "in_progress"
    case paused = "paused"
    case completed = "completed"
}

enum SessionEndReason: String, Codable, Sendable {
    case user = "user"
    case pauseTimeout = "pause_timeout"
    case countdownComplete = "countdown_complete"
    case intervalsComplete = "intervals_complete"
}

enum PauseReason: String, Codable, Sendable {
    case manual = "manual"
    case backgrounded = "backgrounded"
}

enum CheckinMoment: String, Codable, Sendable {
    case start = "start"
    case end = "end"
}

enum WeightUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case kg = "kg"
    case lb = "lb"

    var id: String { rawValue }
}

enum MuscleGroup: String, Codable, CaseIterable, Identifiable, Sendable {
    case chest = "chest"
    case back = "back"
    case shoulders = "shoulders"
    case biceps = "biceps"
    case triceps = "triceps"
    case forearms = "forearms"
    case core = "core"
    case quads = "quads"
    case hamstrings = "hamstrings"
    case glutes = "glutes"
    case calves = "calves"
    case fullBody = "full_body"
    case cardio = "cardio"

    var id: String { rawValue }

    var displayName: String {
        rawValue.replacingOccurrences(of: "_", with: " ").capitalized
    }
}

enum EquipmentType: String, Codable, CaseIterable, Identifiable, Sendable {
    case barbell = "barbell"
    case dumbbell = "dumbbell"
    case machine = "machine"
    case cable = "cable"
    case bodyweight = "bodyweight"
    case kettlebell = "kettlebell"
    case band = "band"
    case other = "other"

    var id: String { rawValue }

    var displayName: String { rawValue.capitalized }
}

enum PRKind: String, Codable, Sendable {
    case heaviestForReps = "heaviest_for_reps"
    case estimated1RM = "estimated_1rm"
}

enum FriendshipStatus: String, Codable, Sendable {
    case pending = "pending"
    case accepted = "accepted"
}

enum CrewRole: String, Codable, Sendable {
    case owner = "owner"
    case member = "member"
}

enum APNsEnvironment: String, Codable, Sendable {
    case sandbox = "sandbox"
    case production = "production"
}
