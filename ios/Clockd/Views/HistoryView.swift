import SwiftUI

struct HistoryView: View {
    let services: AppServices

    @State private var summary: StatsSummary?
    @State private var selectedSession: WorkoutSessionRecord?

    var body: some View {
        NavigationStack {
            ZStack {
                ClockdTheme.obsidian.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 14) {
                        syncStatusBanner

                        if let summary {
                            statsCard(summary)
                        }

                        if services.workout.localHistory.isEmpty {
                            Text("No completed workouts yet.")
                                .font(.subheadline)
                                .foregroundStyle(ClockdTheme.textSecondary)
                                .padding(.top, 32)
                        } else {
                            ForEach(services.workout.localHistory) { session in
                                Button {
                                    selectedSession = session
                                } label: {
                                    sessionRow(session)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Workout Log")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                let goal = services.auth.preferences?.weeklyGoalSessions ?? 3
                summary = await services.stats.fetchSummary(weeklyGoal: goal)
            }
            .sheet(item: $selectedSession) { session in
                SessionDetailSheet(session: session, storage: services.storage)
            }
        }
    }

    @ViewBuilder
    private var syncStatusBanner: some View {
        if !services.sync.permanentFailures.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(services.sync.permanentFailures) { failure in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(ClockdTheme.danger)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Sync stopped (\(failure.lastErrorCode ?? "Error"))")
                                .font(.caption.bold())
                                .foregroundStyle(ClockdTheme.textPrimary)
                            Text(failure.lastErrorMessage ?? "Check session data.")
                                .font(.caption2)
                                .foregroundStyle(ClockdTheme.textSecondary)
                        }
                        Spacer()
                        Button("Dismiss") {
                            services.sync.dismissPermanentFailure(failure)
                        }
                        .font(.caption2.bold())
                        .foregroundStyle(ClockdTheme.amber)
                    }
                }
            }
            .clockdCard()
        } else if services.sync.pendingCount > 0 {
            HStack {
                ProgressView().tint(ClockdTheme.amber)
                Text(
                    services.sync.isOnline
                        ? "Syncing \(services.sync.pendingCount) queued item(s)…"
                        : "Offline — \(services.sync.pendingCount) item(s) queued safely on device"
                )
                .font(.caption)
                .foregroundStyle(ClockdTheme.textSecondary)
                Spacer()
            }
            .clockdCard()
        }
    }

    private func statsCard(_ summary: StatsSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("STREAK & WEEKLY GOAL (PREVIEW)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(ClockdTheme.amber)
                Spacer()
                Text("\(summary.sessionsThisWeek)/\(summary.weeklyGoalSessions) this week")
                    .font(.caption.monospaced())
                    .foregroundStyle(ClockdTheme.textPrimary)
            }

            HStack(spacing: 16) {
                statBlock(title: "STREAK", value: "\(summary.currentWeeklyStreak)w")
                statBlock(title: "BEST", value: "\(summary.longestWeeklyStreak)w")
                statBlock(title: "TOTAL", value: "\(summary.totalSessions)")
                statBlock(title: "HOURS", value: "\(summary.totalActiveMinutes / 60)h")
            }
        }
        .clockdCard(highlighted: true)
    }

    private func statBlock(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.monospaced())
                .foregroundStyle(ClockdTheme.textSecondary)
            Text(value)
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(ClockdTheme.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sessionRow(_ session: WorkoutSessionRecord) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(session.title ?? session.gymName ?? "Workout Session")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ClockdTheme.textPrimary)
                Text("\(session.startedAt.formatted(date: .abbreviated, time: .shortened)) • \(session.privacy.displayName)")
                    .font(.caption)
                    .foregroundStyle(ClockdTheme.textSecondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(session.activeSeconds / 60)m")
                    .font(.subheadline.monospaced().bold())
                    .foregroundStyle(ClockdTheme.amber)
                if session.endReason == .pauseTimeout {
                    Text("Pause timeout")
                        .font(.caption2)
                        .foregroundStyle(ClockdTheme.textSecondary)
                }
            }
        }
        .clockdCard()
    }
}

private struct SessionDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let session: WorkoutSessionRecord
    let storage: StorageService

    @State private var photoURLs: [String: URL] = [:]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(session.title ?? session.gymName ?? "Workout")
                        .font(.title2.bold())

                    Text("Active: \(session.activeSeconds / 60) min • Mode: \(session.mode.displayName)")
                        .font(.subheadline.monospaced())
                        .foregroundStyle(ClockdTheme.amber)

                    if session.appsBlocked {
                        Text("Apps blocked • Unlocks: \(session.unlockCount)")
                            .font(.caption.monospaced())
                            .foregroundStyle(ClockdTheme.textSecondary)
                    }

                    if let startURL = photoURLs[session.startPhotoPath] {
                        AsyncImage(url: startURL) { img in
                            img.resizable().scaledToFit()
                        } placeholder: {
                            ProgressView()
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    if let endPath = session.endPhotoPath, let endURL = photoURLs[endPath] {
                        AsyncImage(url: endURL) { img in
                            img.resizable().scaledToFit()
                        } placeholder: {
                            ProgressView()
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    if let notes = session.notes, !notes.isEmpty {
                        Text(notes)
                            .font(.body)
                            .foregroundStyle(ClockdTheme.textPrimary)
                    }
                }
                .padding()
            }
            .navigationTitle("Session Detail")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .task {
                var paths = [session.startPhotoPath]
                if let end = session.endPhotoPath { paths.append(end) }
                if let urls = try? await storage.signedSessionPhotoURLs(paths: paths) {
                    photoURLs = urls
                }
            }
        }
    }
}
