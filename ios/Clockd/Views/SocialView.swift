import SwiftUI

struct SocialView: View {
    let services: AppServices

    @State private var feedPreview: [MockFeedEntry] = []
    @State private var searchQuery = ""
    @State private var searchResults: [Profile] = []
    @State private var activeChatFriend: Profile?
    @State private var activeCommentsSessionId: UUID?

    private var myUserId: UUID? { services.auth.currentUserId }

    var body: some View {
        NavigationStack {
            ZStack {
                ClockdTheme.obsidian.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        if let banner = services.social.statusBanner {
                            Text(banner)
                                .font(.caption)
                                .foregroundStyle(ClockdTheme.amber)
                        }
                        if let error = services.social.errorMessage {
                            Text(error)
                                .font(.caption)
                                .foregroundStyle(ClockdTheme.danger)
                        }

                        searchFriendsCard
                        pendingRequestsSection
                        friendsListSection
                        feedPreviewSection
                    }
                    .padding()
                }
            }
            .navigationTitle("Friends")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                feedPreview = await services.stats.fetchFriendFeedPreview()
            }
            .sheet(item: $activeChatFriend) { friend in
                if let myId = myUserId {
                    MessageThreadSheet(
                        social: services.social,
                        friend: friend,
                        myUserId: myId
                    )
                }
            }
            .sheet(isPresented: Binding(
                get: { activeCommentsSessionId != nil },
                set: { if !$0 { activeCommentsSessionId = nil } }
            )) {
                if let sessionId = activeCommentsSessionId {
                    CommentsSheet(
                        social: services.social,
                        sessionId: sessionId,
                        myUserId: myUserId
                    )
                }
            }
        }
    }

    private var searchFriendsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("FIND FRIENDS")
                .font(.caption2.monospaced())
                .foregroundStyle(ClockdTheme.textSecondary)

            HStack {
                TextField("Search @username", text: $searchQuery)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(10)
                    .background(ClockdTheme.obsidian)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                Button("Search") {
                    Task {
                        searchResults = await services.social.searchUsers(query: searchQuery)
                    }
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(ClockdTheme.amber)
                .foregroundStyle(ClockdTheme.obsidian)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            ForEach(searchResults) { user in
                if user.id != myUserId {
                    HStack {
                        Text("@\(user.username ?? "user")")
                            .font(.subheadline)
                        Spacer()
                        Button("Add") {
                            guard let myId = myUserId else { return }
                            Task {
                                await services.social.sendFriendRequest(addresseeId: user.id, myUserId: myId)
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ClockdTheme.amber)
                    }
                }
            }
        }
        .clockdCard()
    }

    @ViewBuilder
    private var pendingRequestsSection: some View {
        if let myId = myUserId {
            let incoming = services.social.friendships.filter {
                $0.status == .pending && $0.addresseeId == myId
            }
            if !incoming.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("FRIEND REQUESTS")
                        .font(.caption2.monospaced())
                        .foregroundStyle(ClockdTheme.amber)

                    ForEach(incoming) { req in
                        let sender = services.social.friendProfiles[req.requesterId]
                        HStack {
                            Text("@\(sender?.username ?? "user")")
                                .font(.subheadline)
                            Spacer()
                            Button("Accept") {
                                Task { await services.social.acceptFriendRequest(friendshipId: req.id, myUserId: myId) }
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ClockdTheme.amber)

                            Button("Decline") {
                                Task { await services.social.deleteFriendship(friendshipId: req.id, myUserId: myId) }
                            }
                            .font(.caption)
                            .foregroundStyle(ClockdTheme.textSecondary)
                        }
                    }
                }
                .clockdCard()
            }
        }
    }

    private var friendsListSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("YOUR FRIENDS")
                .font(.caption2.monospaced())
                .foregroundStyle(ClockdTheme.textSecondary)

            if let myId = myUserId {
                let accepted = services.social.friendships.filter { $0.status == .accepted }
                if accepted.isEmpty {
                    Text("No friends connected yet.")
                        .font(.caption)
                        .foregroundStyle(ClockdTheme.textSecondary)
                } else {
                    ForEach(accepted) { row in
                        let otherId = row.requesterId == myId ? row.addresseeId : row.requesterId
                        let profile = services.social.friendProfiles[otherId] ?? Profile(id: otherId, username: "friend", displayName: nil, avatarPath: nil, homeGym: nil)
                        HStack {
                            VStack(alignment: .leading) {
                                Text(profile.displayName ?? "@\(profile.username ?? "friend")")
                                    .font(.subheadline.weight(.medium))
                                Text("@\(profile.username ?? "friend")")
                                    .font(.caption)
                                    .foregroundStyle(ClockdTheme.textSecondary)
                            }
                            Spacer()
                            Button("Nudge") {
                                Task { await services.social.sendNudge(to: otherId) }
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ClockdTheme.amber)

                            Button("Message") {
                                activeChatFriend = profile
                            }
                            .font(.caption)
                            .foregroundStyle(ClockdTheme.textPrimary)

                            Menu {
                                Button("Unfriend", role: .destructive) {
                                    Task { await services.social.deleteFriendship(friendshipId: row.id, myUserId: myId) }
                                }
                                Button("Block", role: .destructive) {
                                    Task { await services.social.blockUser(otherId, myUserId: myId) }
                                }
                            } label: {
                                Image(systemName: "ellipsis.circle")
                                    .foregroundStyle(ClockdTheme.textSecondary)
                            }
                        }
                    }
                }
            }
        }
        .clockdCard()
    }

    private var feedPreviewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("FRIEND FEED (PHASE 5 PREVIEW)")
                .font(.caption2.monospaced())
                .foregroundStyle(ClockdTheme.textSecondary)

            ForEach(feedPreview) { entry in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("@\(entry.authorUsername)")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(entry.activeSeconds / 60)m")
                            .font(.caption.monospaced().bold())
                            .foregroundStyle(ClockdTheme.amber)
                    }
                    if let title = entry.title {
                        Text(title)
                            .font(.subheadline)
                            .foregroundStyle(ClockdTheme.textPrimary)
                    }
                    if let gym = entry.gymName {
                        Text(gym)
                            .font(.caption)
                            .foregroundStyle(ClockdTheme.textSecondary)
                    }
                    HStack(spacing: 16) {
                        Button("Kudos (\(entry.kudosCount))") {
                            Task {
                                if entry.hasKudosFromMe, let myId = myUserId {
                                    await services.social.removeKudos(sessionId: entry.id, myUserId: myId)
                                } else {
                                    await services.social.addKudos(sessionId: entry.id)
                                }
                            }
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(ClockdTheme.amber)

                        Button("Comments (\(entry.commentsCount))") {
                            activeCommentsSessionId = entry.id
                        }
                        .font(.caption)
                        .foregroundStyle(ClockdTheme.textSecondary)
                    }
                }
                .clockdCard()
            }
        }
    }
}

private struct MessageThreadSheet: View {
    @Environment(\.dismiss) private var dismiss
    let social: SocialService
    let friend: Profile
    let myUserId: UUID

    @State private var messages: [MessageRecord] = []
    @State private var draft = ""

    var body: some View {
        NavigationStack {
            VStack {
                List(messages) { msg in
                    HStack {
                        if msg.senderId == myUserId { Spacer() }
                        Text(msg.body)
                            .padding(10)
                            .background(msg.senderId == myUserId ? ClockdTheme.amber : ClockdTheme.surface)
                            .foregroundStyle(msg.senderId == myUserId ? ClockdTheme.obsidian : ClockdTheme.textPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        if msg.senderId != myUserId { Spacer() }
                    }
                    .listRowBackground(Color.clear)
                }
                .listStyle(.plain)

                HStack {
                    TextField("Message @\(friend.username ?? "friend")", text: $draft)
                        .textFieldStyle(.roundedBorder)
                    Button("Send") {
                        let text = draft
                        draft = ""
                        Task {
                            await social.sendMessage(to: friend.id, body: text)
                            messages = await social.fetchThread(with: friend.id, myUserId: myUserId)
                        }
                    }
                    .foregroundStyle(ClockdTheme.amber)
                }
                .padding()
            }
            .navigationTitle("@\(friend.username ?? "friend")")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .task {
                messages = await social.fetchThread(with: friend.id, myUserId: myUserId)
                for msg in messages where msg.recipientId == myUserId && msg.readAt == nil {
                    await social.markMessageRead(messageId: msg.id)
                }
            }
        }
    }
}

private struct CommentsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let social: SocialService
    let sessionId: UUID
    let myUserId: UUID?

    @State private var comments: [CommentRecord] = []
    @State private var draft = ""

    var body: some View {
        NavigationStack {
            VStack {
                List(comments) { c in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(c.body)
                        if c.userId == myUserId {
                            Button("Delete", role: .destructive) {
                                Task {
                                    await social.deleteComment(commentId: c.id)
                                    comments = await social.fetchComments(sessionId: sessionId)
                                }
                            }
                            .font(.caption)
                        }
                    }
                }
                HStack {
                    TextField("Add comment", text: $draft)
                        .textFieldStyle(.roundedBorder)
                    Button("Post") {
                        let text = draft
                        draft = ""
                        Task {
                            _ = await social.postComment(sessionId: sessionId, body: text)
                            comments = await social.fetchComments(sessionId: sessionId)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Comments")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .task {
                comments = await social.fetchComments(sessionId: sessionId)
            }
        }
    }
}
