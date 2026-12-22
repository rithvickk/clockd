import Foundation

// MARK: - Profiles, Preferences & Notifications

struct Profile: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    var username: String?
    var displayName: String?
    var avatarPath: String?
    var homeGym: String?

    enum CodingKeys: String, CodingKey {
        case id
        case username
        case displayName = "display_name"
        case avatarPath = "avatar_path"
        case homeGym = "home_gym"
    }
}

struct ProfileUpdatePayload: Encodable, Sendable {
    var username: String?
    var displayName: String?
    var avatarPath: String?
    var homeGym: String?

    enum CodingKeys: String, CodingKey {
        case username
        case displayName = "display_name"
        case avatarPath = "avatar_path"
        case homeGym = "home_gym"
    }
}

struct UserPreferences: Codable, Sendable, Equatable {
    var timezone: String
    var weightUnit: WeightUnit
    var defaultPrivacy: PrivacyLevel
    var weeklyGoalSessions: Int
    var streakMinActiveMinutes: Int
    var restTimerDefaultSeconds: Int
    var blockAppsDuringWorkouts: Bool
    var allowUnlockAnyway: Bool

    enum CodingKeys: String, CodingKey {
        case timezone
        case weightUnit = "weight_unit"
        case defaultPrivacy = "default_privacy"
        case weeklyGoalSessions = "weekly_goal_sessions"
        case streakMinActiveMinutes = "streak_min_active_minutes"
        case restTimerDefaultSeconds = "rest_timer_default_seconds"
        case blockAppsDuringWorkouts = "block_apps_during_workouts"
        case allowUnlockAnyway = "allow_unlock_anyway"
    }
}

struct UserPreferencesUpdatePayload: Encodable, Sendable {
    var timezone: String?
    var weightUnit: WeightUnit?
    var defaultPrivacy: PrivacyLevel?
    var weeklyGoalSessions: Int?
    var streakMinActiveMinutes: Int?
    var restTimerDefaultSeconds: Int?
    var blockAppsDuringWorkouts: Bool?
    var allowUnlockAnyway: Bool?

    enum CodingKeys: String, CodingKey {
        case timezone
        case weightUnit = "weight_unit"
        case defaultPrivacy = "default_privacy"
        case weeklyGoalSessions = "weekly_goal_sessions"
        case streakMinActiveMinutes = "streak_min_active_minutes"
        case restTimerDefaultSeconds = "rest_timer_default_seconds"
        case blockAppsDuringWorkouts = "block_apps_during_workouts"
        case allowUnlockAnyway = "allow_unlock_anyway"
    }
}

struct NotificationSettings: Codable, Sendable, Equatable {
    var friendRequests: Bool
    var kudos: Bool
    var comments: Bool
    var messages: Bool
    var nudges: Bool
    var friendStartedWorkout: Bool
    var streakReminder: Bool

    enum CodingKeys: String, CodingKey {
        case friendRequests = "friend_requests"
        case kudos
        case comments
        case messages
        case nudges
        case friendStartedWorkout = "friend_started_workout"
        case streakReminder = "streak_reminder"
    }
}

// MARK: - Sessions, Pauses & Locations

struct WorkoutSessionRecord: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let userId: UUID?
    var mode: SessionMode
    var status: SessionStatus
    var startedAt: Date
    var endedAt: Date?
    var activeSeconds: Int
    var totalSeconds: Int?
    var timezone: String
    var countdownSeconds: Int?
    var intervalWorkSeconds: Int?
    var intervalRestSeconds: Int?
    var intervalRounds: Int?
    var endReason: SessionEndReason?
    var privacy: PrivacyLevel
    var title: String?
    var gymName: String?
    var notes: String?
    var startPhotoPath: String
    var startPhotoFrontPath: String?
    var startPhotoTakenAt: Date
    var endPhotoPath: String?
    var endPhotoFrontPath: String?
    var endPhotoTakenAt: Date?
    var appsBlocked: Bool
    var unlockCount: Int
    var clientUpdatedAt: Date?
    var createdAt: Date?
    var updatedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case mode
        case status
        case startedAt = "started_at"
        case endedAt = "ended_at"
        case activeSeconds = "active_seconds"
        case totalSeconds = "total_seconds"
        case timezone
        case countdownSeconds = "countdown_seconds"
        case intervalWorkSeconds = "interval_work_seconds"
        case intervalRestSeconds = "interval_rest_seconds"
        case intervalRounds = "interval_rounds"
        case endReason = "end_reason"
        case privacy
        case title
        case gymName = "gym_name"
        case notes
        case startPhotoPath = "start_photo_path"
        case startPhotoFrontPath = "start_photo_front_path"
        case startPhotoTakenAt = "start_photo_taken_at"
        case endPhotoPath = "end_photo_path"
        case endPhotoFrontPath = "end_photo_front_path"
        case endPhotoTakenAt = "end_photo_taken_at"
        case appsBlocked = "apps_blocked"
        case unlockCount = "unlock_count"
        case clientUpdatedAt = "client_updated_at"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

/// Write-only insert payload (never sends user_id, created_at, updated_at, total_seconds).
struct SessionInsertPayload: Codable, Sendable {
    let id: UUID
    let mode: SessionMode
    let status: SessionStatus
    let startedAt: Date
    let activeSeconds: Int
    let timezone: String
    let countdownSeconds: Int?
    let intervalWorkSeconds: Int?
    let intervalRestSeconds: Int?
    let intervalRounds: Int?
    let privacy: PrivacyLevel?
    let title: String?
    let gymName: String?
    let notes: String?
    let startPhotoPath: String
    let startPhotoFrontPath: String?
    let startPhotoTakenAt: Date
    let appsBlocked: Bool
    let unlockCount: Int
    let clientUpdatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case mode
        case status
        case startedAt = "started_at"
        case activeSeconds = "active_seconds"
        case timezone
        case countdownSeconds = "countdown_seconds"
        case intervalWorkSeconds = "interval_work_seconds"
        case intervalRestSeconds = "interval_rest_seconds"
        case intervalRounds = "interval_rounds"
        case privacy
        case title
        case gymName = "gym_name"
        case notes
        case startPhotoPath = "start_photo_path"
        case startPhotoFrontPath = "start_photo_front_path"
        case startPhotoTakenAt = "start_photo_taken_at"
        case appsBlocked = "apps_blocked"
        case unlockCount = "unlock_count"
        case clientUpdatedAt = "client_updated_at"
    }
}

/// Partial update payload by `id` (only changed columns).
struct SessionUpdatePayload: Codable, Sendable {
    var status: SessionStatus?
    var endedAt: Date?
    var activeSeconds: Int?
    var endReason: SessionEndReason?
    var privacy: PrivacyLevel?
    var title: String?
    var gymName: String?
    var notes: String?
    var endPhotoPath: String?
    var endPhotoFrontPath: String?
    var endPhotoTakenAt: Date?
    var appsBlocked: Bool?
    var unlockCount: Int?
    var clientUpdatedAt: Date

    enum CodingKeys: String, CodingKey {
        case status
        case endedAt = "ended_at"
        case activeSeconds = "active_seconds"
        case endReason = "end_reason"
        case privacy
        case title
        case gymName = "gym_name"
        case notes
        case endPhotoPath = "end_photo_path"
        case endPhotoFrontPath = "end_photo_front_path"
        case endPhotoTakenAt = "end_photo_taken_at"
        case appsBlocked = "apps_blocked"
        case unlockCount = "unlock_count"
        case clientUpdatedAt = "client_updated_at"
    }
}

struct SessionPauseRecord: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let sessionId: UUID
    let startedAt: Date
    var endedAt: Date?
    let reason: PauseReason

    enum CodingKeys: String, CodingKey {
        case id
        case sessionId = "session_id"
        case startedAt = "started_at"
        case endedAt = "ended_at"
        case reason
    }
}

struct SessionPauseUpdatePayload: Codable, Sendable {
    let endedAt: Date

    enum CodingKeys: String, CodingKey {
        case endedAt = "ended_at"
    }
}

struct SessionLocationInsertPayload: Codable, Sendable {
    let sessionId: UUID
    let moment: CheckinMoment
    let latitude: Double
    let longitude: Double
    let accuracyM: Double?
    let recordedAt: Date

    enum CodingKeys: String, CodingKey {
        case sessionId = "session_id"
        case moment
        case latitude
        case longitude
        case accuracyM = "accuracy_m"
        case recordedAt = "recorded_at"
    }
}

// MARK: - Exercises, Sets, Tags, Crews, PRs

struct ExerciseRecord: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let ownerId: UUID?
    let name: String
    let primaryMuscle: MuscleGroup
    let secondaryMuscles: [MuscleGroup]
    let equipment: EquipmentType
    let isBodyweight: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case ownerId = "owner_id"
        case name
        case primaryMuscle = "primary_muscle"
        case secondaryMuscles = "secondary_muscles"
        case equipment
        case isBodyweight = "is_bodyweight"
    }
}

struct ExerciseInsertPayload: Codable, Sendable {
    let id: UUID
    let name: String
    let primaryMuscle: MuscleGroup
    let secondaryMuscles: [MuscleGroup]
    let equipment: EquipmentType
    let isBodyweight: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case primaryMuscle = "primary_muscle"
        case secondaryMuscles = "secondary_muscles"
        case equipment
        case isBodyweight = "is_bodyweight"
    }
}

struct SessionExerciseRecord: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let sessionId: UUID
    var exerciseId: UUID
    var position: Int
    var notes: String?

    enum CodingKeys: String, CodingKey {
        case id
        case sessionId = "session_id"
        case exerciseId = "exercise_id"
        case position
        case notes
    }
}

/// Updatable columns on `public.session_exercises`: `exercise_id`, `position`, `notes`.
struct SessionExerciseUpdatePayload: Codable, Sendable {
    var exerciseId: UUID?
    var position: Int?
    var notes: String?

    enum CodingKeys: String, CodingKey {
        case exerciseId = "exercise_id"
        case position
        case notes
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(exerciseId, forKey: .exerciseId)
        try container.encodeIfPresent(position, forKey: .position)
        try container.encode(notes, forKey: .notes)
    }
}

struct WorkoutSetRecord: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let sessionExerciseId: UUID
    var position: Int
    var reps: Int?
    var weightKg: Double?
    var rpe: Double?
    var durationSeconds: Int?
    var distanceM: Double?
    var isWarmup: Bool
    var completedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case sessionExerciseId = "session_exercise_id"
        case position
        case reps
        case weightKg = "weight_kg"
        case rpe
        case durationSeconds = "duration_seconds"
        case distanceM = "distance_m"
        case isWarmup = "is_warmup"
        case completedAt = "completed_at"
    }
}

/// Updatable columns on `public.sets`: `position`, `reps`, `weight_kg`, `rpe`, `duration_seconds`, `distance_m`, `is_warmup`, `completed_at`.
struct WorkoutSetUpdatePayload: Codable, Sendable {
    var position: Int?
    var reps: Int?
    var weightKg: Double?
    var rpe: Double?
    var durationSeconds: Int?
    var distanceM: Double?
    var isWarmup: Bool?
    var completedAt: Date?

    enum CodingKeys: String, CodingKey {
        case position
        case reps
        case weightKg = "weight_kg"
        case rpe
        case durationSeconds = "duration_seconds"
        case distanceM = "distance_m"
        case isWarmup = "is_warmup"
        case completedAt = "completed_at"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(position, forKey: .position)
        try container.encode(reps, forKey: .reps)
        try container.encode(weightKg, forKey: .weightKg)
        try container.encode(rpe, forKey: .rpe)
        try container.encodeIfPresent(durationSeconds, forKey: .durationSeconds)
        try container.encodeIfPresent(distanceM, forKey: .distanceM)
        try container.encodeIfPresent(isWarmup, forKey: .isWarmup)
        try container.encodeIfPresent(completedAt, forKey: .completedAt)
    }
}

struct TagRecord: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let name: String
    let color: String?
}

struct SessionTagPayload: Codable, Sendable {
    let sessionId: UUID
    let tagId: UUID

    enum CodingKeys: String, CodingKey {
        case sessionId = "session_id"
        case tagId = "tag_id"
    }
}

struct SessionCrewPayload: Codable, Sendable {
    let sessionId: UUID
    let crewId: UUID

    enum CodingKeys: String, CodingKey {
        case sessionId = "session_id"
        case crewId = "crew_id"
    }
}

struct PersonalRecord: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let exerciseId: UUID
    let sessionId: UUID
    let setId: UUID
    let kind: PRKind
    let reps: Int?
    let valueKg: Double
    let previousValueKg: Double?
    let achievedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case exerciseId = "exercise_id"
        case sessionId = "session_id"
        case setId = "set_id"
        case kind
        case reps
        case valueKg = "value_kg"
        case previousValueKg = "previous_value_kg"
        case achievedAt = "achieved_at"
    }
}

// MARK: - Social Models

struct FriendshipRecord: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let requesterId: UUID
    let addresseeId: UUID
    var status: FriendshipStatus
    let createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case requesterId = "requester_id"
        case addresseeId = "addressee_id"
        case status
        case createdAt = "created_at"
    }
}

struct FriendshipInsertPayload: Codable, Sendable {
    let addresseeId: UUID

    enum CodingKeys: String, CodingKey {
        case addresseeId = "addressee_id"
    }
}

struct FriendshipAcceptPayload: Codable, Sendable {
    let status: FriendshipStatus
}

struct BlockInsertPayload: Codable, Sendable {
    let blockedId: UUID

    enum CodingKeys: String, CodingKey {
        case blockedId = "blocked_id"
    }
}

struct BlockRecord: Codable, Sendable, Equatable {
    let blockedId: UUID
    let createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case blockedId = "blocked_id"
        case createdAt = "created_at"
    }
}

struct CrewRecord: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    var name: String
    var inviteCode: String
    let ownerId: UUID?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case inviteCode = "invite_code"
        case ownerId = "owner_id"
    }
}

struct CrewInsertPayload: Codable, Sendable {
    let name: String
}

struct CrewUpdatePayload: Codable, Sendable {
    var name: String?
    var inviteCode: String?

    enum CodingKeys: String, CodingKey {
        case name
        case inviteCode = "invite_code"
    }
}

struct CrewMemberRecord: Codable, Sendable, Equatable {
    let crewId: UUID
    let userId: UUID
    let role: CrewRole

    enum CodingKeys: String, CodingKey {
        case crewId = "crew_id"
        case userId = "user_id"
        case role
    }
}

struct KudosInsertPayload: Codable, Sendable {
    let sessionId: UUID

    enum CodingKeys: String, CodingKey {
        case sessionId = "session_id"
    }
}

struct CommentRecord: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let sessionId: UUID
    let userId: UUID?
    var body: String
    let createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case sessionId = "session_id"
        case userId = "user_id"
        case body
        case createdAt = "created_at"
    }
}

struct CommentInsertPayload: Codable, Sendable {
    let id: UUID
    let sessionId: UUID
    let body: String

    enum CodingKeys: String, CodingKey {
        case id
        case sessionId = "session_id"
        case body
    }
}

struct CommentUpdatePayload: Codable, Sendable {
    let body: String
}

struct MessageRecord: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let senderId: UUID
    let recipientId: UUID
    let body: String
    var readAt: Date?
    let createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case senderId = "sender_id"
        case recipientId = "recipient_id"
        case body
        case readAt = "read_at"
        case createdAt = "created_at"
    }
}

struct MessageInsertPayload: Codable, Sendable {
    let id: UUID
    let recipientId: UUID
    let body: String

    enum CodingKeys: String, CodingKey {
        case id
        case recipientId = "recipient_id"
        case body
    }
}

struct MessageReadPayload: Codable, Sendable {
    let readAt: Date

    enum CodingKeys: String, CodingKey {
        case readAt = "read_at"
    }
}

struct NudgeInsertPayload: Codable, Sendable {
    let recipientId: UUID

    enum CodingKeys: String, CodingKey {
        case recipientId = "recipient_id"
    }
}

struct RegisterDeviceTokenParams: Codable, Sendable {
    let pToken: String
    let pEnvironment: APNsEnvironment
    let pAppVersion: String

    enum CodingKeys: String, CodingKey {
        case pToken = "p_token"
        case pEnvironment = "p_environment"
        case pAppVersion = "p_app_version"
    }
}
