import Foundation
import Observation
import Supabase

@MainActor
@Observable
final class SocialService {
    private let supabase: SupabaseClient

    var friendships: [FriendshipRecord] = []
    var friendProfiles: [UUID: Profile] = [:]
    var blockedUserIds: Set<UUID> = []
    var crews: [CrewRecord] = []
    var crewMembersByCrew: [UUID: [CrewMemberRecord]] = [:]
    var errorMessage: String?
    var statusBanner: String?

    init(supabase: SupabaseClient) {
        self.supabase = supabase
    }

    func clearLocalState() {
        friendships = []
        friendProfiles = [:]
        blockedUserIds = []
        crews = []
        crewMembersByCrew = [:]
        errorMessage = nil
        statusBanner = nil
    }

    func refreshAll(myUserId: UUID) async {
        errorMessage = nil
        do {
            let loadedFriendships: [FriendshipRecord] = try await supabase
                .from("friendships")
                .select()
                .execute()
                .value
            friendships = loadedFriendships

            let otherIds = Set(loadedFriendships.map {
                $0.requesterId == myUserId ? $0.addresseeId : $0.requesterId
            })
            if !otherIds.isEmpty {
                let profiles: [Profile] = try await supabase
                    .from("profiles")
                    .select()
                    .in("id", values: otherIds.map { $0.uuidString.lowercased() })
                    .execute()
                    .value
                var map: [UUID: Profile] = [:]
                for p in profiles { map[p.id] = p }
                friendProfiles = map
            } else {
                friendProfiles = [:]
            }

            let blocks: [BlockRecord] = try await supabase
                .from("blocks")
                .select()
                .execute()
                .value
            blockedUserIds = Set(blocks.map(\.blockedId))

            let loadedCrews: [CrewRecord] = try await supabase
                .from("crews")
                .select()
                .execute()
                .value
            crews = loadedCrews
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "social").userMessage
        }
    }

    func searchUsers(query: String) async -> [Profile] {
        let cleaned = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleaned.isEmpty else { return [] }
        do {
            let results: [Profile] = try await supabase
                .from("profiles")
                .select()
                .ilike("username", pattern: "%\(cleaned)%")
                .limit(20)
                .execute()
                .value
            return results
        } catch {
            return []
        }
    }

    // MARK: - Friends & Blocks

    func sendFriendRequest(addresseeId: UUID, myUserId: UUID) async {
        errorMessage = nil
        do {
            try await supabase
                .from("friendships")
                .insert(FriendshipInsertPayload(addresseeId: addresseeId))
                .execute()
            statusBanner = "Friend request sent."
            await refreshAll(myUserId: myUserId)
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "friend").userMessage
        }
    }

    func acceptFriendRequest(friendshipId: UUID, myUserId: UUID) async {
        errorMessage = nil
        do {
            try await supabase
                .from("friendships")
                .update(FriendshipAcceptPayload(status: .accepted))
                .eq("id", value: friendshipId.uuidString.lowercased())
                .execute()
            await refreshAll(myUserId: myUserId)
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "friend").userMessage
        }
    }

    func deleteFriendship(friendshipId: UUID, myUserId: UUID) async {
        errorMessage = nil
        do {
            try await supabase
                .from("friendships")
                .delete()
                .eq("id", value: friendshipId.uuidString.lowercased())
                .execute()
            await refreshAll(myUserId: myUserId)
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "friend").userMessage
        }
    }

    func blockUser(_ userId: UUID, myUserId: UUID) async {
        errorMessage = nil
        do {
            try await supabase
                .from("blocks")
                .insert(BlockInsertPayload(blockedId: userId))
                .execute()
            await refreshAll(myUserId: myUserId)
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "block").userMessage
        }
    }

    func unblockUser(_ userId: UUID, myUserId: UUID) async {
        errorMessage = nil
        do {
            try await supabase
                .from("blocks")
                .delete()
                .eq("blocked_id", value: userId.uuidString.lowercased())
                .execute()
            await refreshAll(myUserId: myUserId)
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "block").userMessage
        }
    }

    // MARK: - Crews

    func createCrew(name: String, myUserId: UUID) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        errorMessage = nil
        do {
            try await supabase
                .from("crews")
                .insert(CrewInsertPayload(name: trimmed))
                .execute()
            await refreshAll(myUserId: myUserId)
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "crew").userMessage
        }
    }

    func joinCrew(code: String, myUserId: UUID) async {
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return }
        errorMessage = nil
        do {
            let _: UUID = try await supabase
                .rpc("join_crew", params: ["code": normalized])
                .execute()
                .value
            statusBanner = "Joined crew."
            await refreshAll(myUserId: myUserId)
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "crew").userMessage
        }
    }

    func updateCrew(crewId: UUID, name: String?, inviteCode: String?, myUserId: UUID) async {
        errorMessage = nil
        if let inviteCode {
            let valid = inviteCode.range(of: "^[A-Z2-9]{8}$", options: .regularExpression) != nil
            guard valid else {
                errorMessage = "Invite code must be 8 characters using A-Z and 2-9."
                return
            }
        }
        do {
            try await supabase
                .from("crews")
                .update(CrewUpdatePayload(name: name, inviteCode: inviteCode))
                .eq("id", value: crewId.uuidString.lowercased())
                .execute()
            await refreshAll(myUserId: myUserId)
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "crew").userMessage
        }
    }

    func loadCrewMembers(crewId: UUID) async {
        do {
            let rows: [CrewMemberRecord] = try await supabase
                .from("crew_members")
                .select()
                .eq("crew_id", value: crewId.uuidString.lowercased())
                .execute()
                .value
            crewMembersByCrew[crewId] = rows
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "crew").userMessage
        }
    }

    func removeCrewMember(crewId: UUID, userId: UUID, myUserId: UUID) async {
        do {
            try await supabase
                .from("crew_members")
                .delete()
                .eq("crew_id", value: crewId.uuidString.lowercased())
                .eq("user_id", value: userId.uuidString.lowercased())
                .execute()
            await loadCrewMembers(crewId: crewId)
            await refreshAll(myUserId: myUserId)
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "crew").userMessage
        }
    }

    // MARK: - Kudos, Comments, Messages, Nudges

    func addKudos(sessionId: UUID) async {
        do {
            try await supabase
                .from("kudos")
                .insert(KudosInsertPayload(sessionId: sessionId))
                .execute()
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "kudos").userMessage
        }
    }

    func removeKudos(sessionId: UUID, myUserId: UUID) async {
        do {
            try await supabase
                .from("kudos")
                .delete()
                .eq("session_id", value: sessionId.uuidString.lowercased())
                .eq("user_id", value: myUserId.uuidString.lowercased())
                .execute()
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "kudos").userMessage
        }
    }

    func fetchComments(sessionId: UUID) async -> [CommentRecord] {
        (try? await supabase
            .from("comments")
            .select()
            .eq("session_id", value: sessionId.uuidString.lowercased())
            .order("created_at", ascending: true)
            .execute()
            .value) ?? []
    }

    func postComment(sessionId: UUID, body: String) async -> CommentRecord? {
        let trimmed = String(body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1000))
        guard !trimmed.isEmpty else { return nil }
        let id = UUID()
        do {
            let row: CommentRecord = try await supabase
                .from("comments")
                .insert(CommentInsertPayload(id: id, sessionId: sessionId, body: trimmed))
                .select()
                .single()
                .execute()
                .value
            return row
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "comment").userMessage
            return nil
        }
    }

    func editComment(commentId: UUID, body: String) async {
        let trimmed = String(body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1000))
        guard !trimmed.isEmpty else { return }
        do {
            try await supabase
                .from("comments")
                .update(CommentUpdatePayload(body: trimmed))
                .eq("id", value: commentId.uuidString.lowercased())
                .execute()
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "comment").userMessage
        }
    }

    func deleteComment(commentId: UUID) async {
        do {
            try await supabase
                .from("comments")
                .delete()
                .eq("id", value: commentId.uuidString.lowercased())
                .execute()
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "comment").userMessage
        }
    }

    func fetchThread(with friendId: UUID, myUserId: UUID) async -> [MessageRecord] {
        let f = friendId.uuidString.lowercased()
        let m = myUserId.uuidString.lowercased()
        return (try? await supabase
            .from("messages")
            .select()
            .or("and(sender_id.eq.\(m),recipient_id.eq.\(f)),and(sender_id.eq.\(f),recipient_id.eq.\(m))")
            .order("created_at", ascending: false)
            .execute()
            .value) ?? []
    }

    func sendMessage(to recipientId: UUID, body: String) async {
        let trimmed = String(body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(2000))
        guard !trimmed.isEmpty else { return }
        let id = UUID()
        do {
            try await supabase
                .from("messages")
                .insert(MessageInsertPayload(id: id, recipientId: recipientId, body: trimmed))
                .execute()
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "message").userMessage
        }
    }

    func markMessageRead(messageId: UUID) async {
        try? await supabase
            .from("messages")
            .update(MessageReadPayload(readAt: Date()))
            .eq("id", value: messageId.uuidString.lowercased())
            .execute()
    }

    func sendNudge(to recipientId: UUID) async {
        errorMessage = nil
        do {
            try await supabase
                .from("nudges")
                .insert(NudgeInsertPayload(recipientId: recipientId))
                .execute()
            statusBanner = "Nudge sent."
        } catch {
            errorMessage = PostgrestErrorMapper.map(error, context: "nudge").userMessage
        }
    }
}
