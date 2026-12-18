import SwiftUI

struct CrewsView: View {
    let services: AppServices

    @State private var newCrewName = ""
    @State private var joinCode = ""
    @State private var selectedCrew: CrewRecord?

    var body: some View {
        NavigationStack {
            ZStack {
                ClockdTheme.obsidian.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        if let error = services.social.errorMessage {
                            Text(error)
                                .font(.caption)
                                .foregroundStyle(ClockdTheme.danger)
                        }

                        createAndJoinCard

                        VStack(alignment: .leading, spacing: 10) {
                            Text("YOUR CREWS")
                                .font(.caption2.monospaced())
                                .foregroundStyle(ClockdTheme.textSecondary)

                            if services.social.crews.isEmpty {
                                Text("Create a crew or join with an 8-character invite code.")
                                    .font(.caption)
                                    .foregroundStyle(ClockdTheme.textSecondary)
                            } else {
                                ForEach(services.social.crews) { crew in
                                    Button {
                                        selectedCrew = crew
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(crew.name)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(ClockdTheme.textPrimary)
                                                Text("Code: \(crew.inviteCode)")
                                                    .font(.caption.monospaced())
                                                    .foregroundStyle(ClockdTheme.amber)
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right")
                                                .foregroundStyle(ClockdTheme.textSecondary)
                                        }
                                        .clockdCard()
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Crews")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $selectedCrew) { crew in
                CrewDetailSheet(
                    crew: crew,
                    services: services
                )
            }
        }
    }

    private var createAndJoinCard: some View {
        VStack(spacing: 12) {
            HStack {
                TextField("New crew name", text: $newCrewName)
                    .padding(10)
                    .background(ClockdTheme.obsidian)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Button("Create") {
                    guard let myId = services.auth.currentUserId else { return }
                    let name = newCrewName
                    newCrewName = ""
                    Task { await services.social.createCrew(name: name, myUserId: myId) }
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(ClockdTheme.amber)
                .foregroundStyle(ClockdTheme.obsidian)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack {
                TextField("8-char invite code", text: $joinCode)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .padding(10)
                    .background(ClockdTheme.obsidian)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Button("Join") {
                    guard let myId = services.auth.currentUserId else { return }
                    let code = joinCode
                    joinCode = ""
                    Task { await services.social.joinCrew(code: code, myUserId: myId) }
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(ClockdTheme.surface)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(ClockdTheme.hairline))
                .foregroundStyle(ClockdTheme.textPrimary)
            }
        }
        .clockdCard()
    }
}

private struct CrewDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let crew: CrewRecord
    let services: AppServices

    @State private var leaderboard: [CrewLeaderboardEntry] = []
    @State private var renameText = ""
    @State private var inviteCodeText = ""

    private var isOwner: Bool {
        crew.ownerId == services.auth.currentUserId
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Invite Code") {
                    Text(crew.inviteCode)
                        .font(.headline.monospaced())
                        .foregroundStyle(ClockdTheme.amber)
                    if isOwner {
                        HStack {
                            TextField("Rename crew", text: $renameText)
                            Button("Save") {
                                guard let myId = services.auth.currentUserId else { return }
                                Task {
                                    await services.social.updateCrew(
                                        crewId: crew.id,
                                        name: renameText.isEmpty ? nil : renameText,
                                        inviteCode: nil,
                                        myUserId: myId
                                    )
                                }
                            }
                        }
                        HStack {
                            TextField("New code (A-Z, 2-9)", text: $inviteCodeText)
                                .textInputAutocapitalization(.characters)
                            Button("Update") {
                                guard let myId = services.auth.currentUserId else { return }
                                Task {
                                    await services.social.updateCrew(
                                        crewId: crew.id,
                                        name: nil,
                                        inviteCode: inviteCodeText.uppercased(),
                                        myUserId: myId
                                    )
                                }
                            }
                        }
                    }
                }

                Section("Weekly Leaderboard (Phase 5 Preview)") {
                    ForEach(leaderboard) { row in
                        HStack {
                            Text("@\(row.username)")
                            if row.isCurrentlyTraining {
                                Text("LIVE")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(ClockdTheme.amber)
                            }
                            Spacer()
                            Text("\(row.activeMinutesThisWeek)m")
                                .font(.caption.monospaced())
                        }
                    }
                }

                Section("Members") {
                    let members = services.social.crewMembersByCrew[crew.id] ?? []
                    ForEach(members, id: \.userId) { member in
                        HStack {
                            Text(member.userId.uuidString.prefix(8))
                                .font(.caption.monospaced())
                            Spacer()
                            Text(member.role.rawValue)
                                .font(.caption)
                                .foregroundStyle(ClockdTheme.textSecondary)
                            if isOwner && member.userId != services.auth.currentUserId {
                                Button("Remove", role: .destructive) {
                                    guard let myId = services.auth.currentUserId else { return }
                                    Task {
                                        await services.social.removeCrewMember(crewId: crew.id, userId: member.userId, myUserId: myId)
                                    }
                                }
                                .font(.caption)
                            }
                        }
                    }
                    if let myId = services.auth.currentUserId, !isOwner {
                        Button("Leave Crew", role: .destructive) {
                            Task {
                                await services.social.removeCrewMember(crewId: crew.id, userId: myId, myUserId: myId)
                                dismiss()
                            }
                        }
                    }
                }
            }
            .navigationTitle(crew.name)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .task {
                renameText = crew.name
                inviteCodeText = crew.inviteCode
                await services.social.loadCrewMembers(crewId: crew.id)
                leaderboard = await services.stats.fetchCrewLeaderboard(crewId: crew.id)
            }
        }
    }
}
