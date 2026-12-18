import Foundation

// MARK: - Protocol for Phase 3–5 Server-Computed Stats, Streaks, PRs, Feed & Leaderboards

struct StatsSummary: Sendable, Equatable {
    let currentWeeklyStreak: Int
    let longestWeeklyStreak: Int
    let sessionsThisWeek: Int
    let weeklyGoalSessions: Int
    let totalSessions: Int
    let totalActiveMinutes: Int
}

struct MockFeedEntry: Identifiable, Sendable {
    let id: UUID
    let authorUsername: String
    let authorDisplayName: String
    let gymName: String?
    let title: String?
    let activeSeconds: Int
    let endedAt: Date
    let kudosCount: Int
    let hasKudosFromMe: Bool
    let commentsCount: Int
}

struct CrewLeaderboardEntry: Identifiable, Sendable {
    let id: UUID
    let username: String
    let activeMinutesThisWeek: Int
    let sessionsThisWeek: Int
    let isCurrentlyTraining: Bool
}

protocol StatsProviding: Sendable {
    func fetchSummary(weeklyGoal: Int) async -> StatsSummary
    func fetchFriendFeedPreview() async -> [MockFeedEntry]
    func fetchCrewLeaderboard(crewId: UUID) async -> [CrewLeaderboardEntry]
}

struct MockStatsProvider: StatsProviding {
    func fetchSummary(weeklyGoal: Int) async -> StatsSummary {
        StatsSummary(
            currentWeeklyStreak: 4,
            longestWeeklyStreak: 9,
            sessionsThisWeek: 2,
            weeklyGoalSessions: weeklyGoal,
            totalSessions: 28,
            totalActiveMinutes: 1840
        )
    }

    func fetchFriendFeedPreview() async -> [MockFeedEntry] {
        [
            MockFeedEntry(
                id: UUID(),
                authorUsername: "maya.lifts",
                authorDisplayName: "Maya Lin",
                gymName: "Carmichael Gym",
                title: "Lower Strength",
                activeSeconds: 4320,
                endedAt: Date().addingTimeInterval(-3600 * 3),
                kudosCount: 6,
                hasKudosFromMe: false,
                commentsCount: 2
            ),
            MockFeedEntry(
                id: UUID(),
                authorUsername: "devon.b",
                authorDisplayName: "Devon Brooks",
                gymName: "Ironworks Barbell",
                title: "Deadlift + Back",
                activeSeconds: 3780,
                endedAt: Date().addingTimeInterval(-3600 * 18),
                kudosCount: 11,
                hasKudosFromMe: true,
                commentsCount: 1
            ),
        ]
    }

    func fetchCrewLeaderboard(crewId: UUID) async -> [CrewLeaderboardEntry] {
        [
            CrewLeaderboardEntry(
                id: UUID(),
                username: "maya.lifts",
                activeMinutesThisWeek: 310,
                sessionsThisWeek: 4,
                isCurrentlyTraining: true
            ),
            CrewLeaderboardEntry(
                id: UUID(),
                username: "devon.b",
                activeMinutesThisWeek: 245,
                sessionsThisWeek: 3,
                isCurrentlyTraining: false
            ),
            CrewLeaderboardEntry(
                id: UUID(),
                username: "julian.v",
                activeMinutesThisWeek: 180,
                sessionsThisWeek: 2,
                isCurrentlyTraining: true
            ),
        ]
    }
}
