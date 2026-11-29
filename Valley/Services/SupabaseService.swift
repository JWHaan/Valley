import Foundation
#if canImport(Supabase)
import Supabase
#endif

// OWNER: Kynaston (Lanes B + D).
//
// `GroupBackend` is what the views talk to. Two implementations:
//  - `SupabaseService`  — live Postgres + Realtime + Edge Functions (needs the
//    supabase-swift package AND the Supabase URL/key in AppKey.swift).
//  - `LocalDemoBackend` — in-memory, single-device fallback so the app always
//    runs, e.g. before the package is added or if venue Wi-Fi dies.
//
// `GroupBackends.current` picks the live one automatically when it can.

protocol GroupBackend: AnyObject, Sendable {
    var isLive: Bool { get }
    func fetchMembers(groupId: UUID) async throws -> [GroupMember]
    /// The groups `memberId` belongs to, each with its head count, oldest first.
    func fetchGroups(memberId: UUID) async throws -> [GroupSummary]
    /// Everyone who can be invited to a group.
    func fetchFriends() async throws -> [Friend]
    /// Stores the group and its members. Idempotent, so a retry after a lost response is safe.
    func createGroup(_ group: GroupSummary, memberIds: [UUID]) async throws
    func fetchProgress(memberIds: [UUID]) async throws -> [MemberProgress]
    func fetchComments(groupId: UUID) async throws -> [GroupComment]
    func markDayComplete(memberId: UUID, planId: String, day: Int, readLang: AppLang) async throws -> MemberProgress
    /// Idempotent: sending a comment the server already has (an earlier attempt landed but its
    /// response was lost) succeeds and overwrites the stored row with this copy.
    func insertComment(_ comment: GroupComment) async throws
    /// Replaces the stored translations of a comment that went out without them.
    func updateCommentTranslations(id: UUID, translations: [String: String]) async throws
    /// The single translate call (the `translate` Edge Function). The source can be any BCP-47
    /// language ("en", "es", "ko"…), e.g. a plan someone shared in a language this app doesn't
    /// otherwise support. Call it only through `TranslationService`.
    func translate(text: String, sourceTag: String, targetLangs: [AppLang]) async throws -> [String: String]
    /// Streams live changes. Call `cancel()` on the returned token when the view goes away.
    /// `onSubscribed` fires when the channel joins, and again each time it rejoins after a
    /// dropped connection; events from while it was down are lost, so the caller should re-fetch.
    /// `onFailure` fires once if the channel can't be joined, or stays down (the server closed
    /// it, or reconnecting keeps failing); the caller should drop the token and subscribe again later.
    func subscribeToGroup(
        groupId: UUID,
        onEvent: @escaping @Sendable (GroupEvent) -> Void,
        onSubscribed: @escaping @Sendable () -> Void,
        onFailure: @escaping @Sendable () -> Void
    ) -> GroupSubscription
}

/// One realtime change for the group.
enum GroupEvent: Sendable {
    case progress(MemberProgress)
    case progressDeleted(memberId: UUID, planId: String, day: Int)
    case comment(GroupComment)
    case commentDeleted(id: UUID)
}

/// Readable message for the in-app error banner.
enum GroupBackendError {
    static func message(for error: any Error) -> String {
        let text = String(describing: error)
        if text.contains("PGRST205") || text.contains("Could not find the table") {
            return "Group tables aren't set up on Supabase yet (run the migration SQL)."
        }
        if let urlError = error as? URLError {
            return urlError.localizedDescription
        }
        return error.localizedDescription
    }
}

final class GroupSubscription: Sendable {
    private let onCancel: @Sendable () -> Void
    init(onCancel: @escaping @Sendable () -> Void) { self.onCancel = onCancel }
    func cancel() { onCancel() }
}

enum GroupBackends {
    static let current: any GroupBackend = {
        #if canImport(Supabase)
        if let config = SupabaseConfig.load() {
            return SupabaseService(config: config)
        }
        print("[BridgeWord] Supabase URL/key not set in AppKey.swift — using LocalDemoBackend.")
        #else
        print("[BridgeWord] supabase-swift package not added — using LocalDemoBackend.")
        #endif
        return LocalDemoBackend()
    }()
}

// MARK: - Config

/// Reads the Supabase URL + anon key from `ValleyAppKey` in the gitignored AppKey.swift
/// (template: AppKey.sample.swift). Placeholder values mean "not configured".
struct SupabaseConfig: Sendable {
    let url: URL
    let anonKey: String

    static func load() -> SupabaseConfig? {
        let urlString = ValleyAppKey.supabaseURL
        let key = ValleyAppKey.supabaseAnonKey
        guard let url = URL(string: urlString), let host = url.host,
              !host.hasPrefix("YOUR_PROJECT_REF"),
              !key.isEmpty, !key.hasPrefix("PASTE_")
        else { return nil }
        return SupabaseConfig(url: url, anonKey: key)
    }
}

// MARK: - JSON (Postgres timestamptz is ISO-8601 with up to 6 fractional digits)

enum BridgeJSON {
    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            if let date = parseDate(string) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Bad date: \(string)")
        }
        return decoder
    }()

    static func parseDate(_ raw: String) -> Date? {
        // Normalise "2026-11-28 10:00:00.123456+00" → ISO-8601 with millisecond precision.
        var s = raw.replacingOccurrences(of: " ", with: "T")
        if let dot = s.firstIndex(of: ".") {
            let fractionEnd = s[dot...].dropFirst().firstIndex { !$0.isNumber } ?? s.endIndex
            let digits = s[s.index(after: dot)..<fractionEnd]
            s.replaceSubrange(s.index(after: dot)..<fractionEnd, with: String(digits.prefix(3)).padding(toLength: 3, withPad: "0", startingAt: 0))
        }
        if s.hasSuffix("+00") { s += ":00" }
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: s) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: s)
    }
}

// MARK: - Live Supabase

#if canImport(Supabase)
final class SupabaseService: GroupBackend {
    let client: SupabaseClient
    var isLive: Bool { true }

    init(config: SupabaseConfig) {
        client = SupabaseClient(supabaseURL: config.url, supabaseKey: config.anonKey)
    }

    func fetchMembers(groupId: UUID) async throws -> [GroupMember] {
        // group_roster (groups_and_friends.sql): members joined to group_members, so one person
        // can be in several groups; group_id is the membership's.
        try await client.from("group_roster")
            .select("id,group_id,name,primary_lang,heart_lang,country")
            .eq("group_id", value: groupId)
            .order("name")
            .execute()
            .value
    }

    func fetchGroups(memberId: UUID) async throws -> [GroupSummary] {
        struct Membership: Decodable, Sendable { let groups: GroupSummary? }
        struct RosterRow: Decodable, Sendable {
            let groupId: UUID
            enum CodingKeys: String, CodingKey { case groupId = "group_id" }
        }
        let memberships: [Membership] = try await client.from("group_members")
            .select("groups(id,name,canonical_plan_id,created_by)")
            .eq("member_id", value: memberId)
            .order("joined_at", ascending: true)
            .execute()
            .value
        var groups = memberships.compactMap(\.groups)
        guard !groups.isEmpty else { return [] }
        let roster: [RosterRow] = try await client.from("group_members")
            .select("group_id")
            .in("group_id", values: groups.map(\.id))
            .execute()
            .value
        let counts = Dictionary(grouping: roster, by: \.groupId).mapValues(\.count)
        for index in groups.indices { groups[index].memberCount = counts[groups[index].id] ?? 0 }
        return groups
    }

    func fetchFriends() async throws -> [Friend] {
        try await client.from("members")
            .select("id,name,primary_lang,heart_lang,country")
            .order("name")
            .execute()
            .value
    }

    func createGroup(_ group: GroupSummary, memberIds: [UUID]) async throws {
        struct MemberRow: Encodable, Sendable {
            let groupId: UUID
            let memberId: UUID
            enum CodingKeys: String, CodingKey {
                case groupId = "group_id"
                case memberId = "member_id"
            }
        }
        try await client.from("groups")
            .upsert(group, onConflict: "id", returning: .minimal)
            .execute()
        let rows = memberIds.map { MemberRow(groupId: group.id, memberId: $0) }
        try await client.from("group_members")
            .upsert(rows, onConflict: "group_id,member_id", returning: .minimal, ignoreDuplicates: true)
            .execute()
    }

    func fetchProgress(memberIds: [UUID]) async throws -> [MemberProgress] {
        guard !memberIds.isEmpty else { return [] }
        return try await client.from("progress")
            .select()
            .in("member_id", values: memberIds)
            .execute()
            .value
    }

    func fetchComments(groupId: UUID) async throws -> [GroupComment] {
        try await client.from("comments")
            .select()
            .eq("group_id", value: groupId)
            .order("created_at", ascending: true)
            .execute()
            .value
    }

    func markDayComplete(memberId: UUID, planId: String, day: Int, readLang: AppLang) async throws -> MemberProgress {
        let row = MemberProgress(memberId: memberId, planId: planId, day: day, completedAt: .now, readLang: readLang)
        // Needs supabase/migrations/20261128120000_multi_plan.sql (plan_id in the primary key).
        try await client.from("progress")
            .upsert(row, onConflict: "member_id,plan_id,day", returning: .minimal)
            .execute()
        return row
    }

    func insertComment(_ comment: GroupComment) async throws {
        // ON CONFLICT (id) DO UPDATE: a retry of a comment that already landed succeeds instead of
        // failing on the primary key, and saves the translations this attempt added.
        try await client.from("comments")
            .upsert(comment, onConflict: "id", returning: .minimal)
            .execute()
    }

    func updateCommentTranslations(id: UUID, translations: [String: String]) async throws {
        struct Patch: Encodable, Sendable { let translations: [String: String] }
        try await client.from("comments")
            .update(Patch(translations: translations), returning: .minimal)
            .eq("id", value: id)
            .execute()
    }

    func translate(text: String, sourceTag: String, targetLangs: [AppLang]) async throws -> [String: String] {
        struct Request: Encodable {
            let text: String
            let source_lang: String
            let target_langs: [String]
        }
        struct Response: Decodable { let translations: [String: String] }
        let request = Request(text: text, source_lang: sourceTag, target_langs: targetLangs.map(\.rawValue))
        let response: Response = try await client.functions.invoke(
            "translate",
            options: FunctionInvokeOptions(body: request)
        )
        return response.translations
    }

    /// How long a joined channel may stay down (socket reconnecting, SDK rejoining) before we
    /// give up on it and tell the caller to start a fresh one.
    private static let rejoinGrace: Duration = .seconds(20)

    func subscribeToGroup(
        groupId: UUID,
        onEvent: @escaping @Sendable (GroupEvent) -> Void,
        onSubscribed: @escaping @Sendable () -> Void,
        onFailure: @escaping @Sendable () -> Void
    ) -> GroupSubscription {
        // A fresh topic per subscription: `client.channel(_:)` hands back an existing channel
        // with the same topic, which may still be mid-removal from a previous subscription.
        let topic = "group-\(groupId.uuidString.lowercased())-\(UUID().uuidString.prefix(8))"
        let channel = client.channel(topic)
        // `progress` has no group_id column, so we listen to the table and the store
        // filters by member id. Fine for a demo-sized group.
        let progressChanges = channel.postgresChange(AnyAction.self, schema: "public", table: "progress")
        let commentInserts = channel.postgresChange(
            InsertAction.self, schema: "public", table: "comments",
            filter: .eq("group_id", value: groupId)
        )
        // Translations patched in after posting (GroupStore retries a failed translation).
        let commentUpdates = channel.postgresChange(
            UpdateAction.self, schema: "public", table: "comments",
            filter: .eq("group_id", value: groupId)
        )
        // Postgres DELETE events can't be filtered, so this one is unfiltered; removing an
        // unknown id is a no-op in the store. Replica identity is full (see migration).
        let commentDeletes = channel.postgresChange(DeleteAction.self, schema: "public", table: "comments")
        let decoder = BridgeJSON.decoder
        let grace = Self.rejoinGrace

        struct ProgressKey: Decodable {
            let member_id: UUID
            let plan_id: String? // absent before the multi-plan migration
            let day: Int
        }
        struct CommentKey: Decodable { let id: UUID }

        let client = self.client
        let task = Task {
            do {
                try await channel.subscribeWithError()
            } catch {
                print("[BridgeWord] Realtime subscribe failed: \(error)")
                await client.removeChannel(channel)
                if !Task.isCancelled { onFailure() }
                return
            }
            guard !Task.isCancelled else { return }
            onSubscribed()

            // Yields once the channel has been down for `grace` without the SDK rejoining it.
            let (channelLost, reportLost) = AsyncStream<Void>.makeStream()
            await withTaskGroup(of: Void.self) { group in
                group.addTask {
                    // After a network drop the SDK reconnects the socket and rejoins by itself
                    // (subscribed → unsubscribed → subscribing → subscribed). A channel the server
                    // closed, or one whose rejoin keeps failing, stays down for good.
                    var isDown = false
                    var giveUp: Task<Void, Never>?
                    defer { giveUp?.cancel() }
                    for await status in channel.statusChange {
                        switch status {
                        case .subscribed:
                            giveUp?.cancel()
                            giveUp = nil
                            if isDown {
                                isDown = false
                                onSubscribed() // rejoined; changes made while it was down were missed
                            }
                        case .unsubscribed, .subscribing:
                            if !isDown {
                                isDown = true
                                giveUp = Task {
                                    try? await Task.sleep(for: grace)
                                    if !Task.isCancelled { reportLost.yield() }
                                }
                            }
                        case .unsubscribing:
                            break
                        }
                    }
                }
                group.addTask {
                    for await change in progressChanges {
                        switch change {
                        case .insert(let action):
                            if let row = try? action.decodeRecord(as: MemberProgress.self, decoder: decoder) {
                                onEvent(.progress(row))
                            }
                        case .update(let action):
                            if let row = try? action.decodeRecord(as: MemberProgress.self, decoder: decoder) {
                                onEvent(.progress(row))
                            }
                        case .delete(let action):
                            if let key = try? action.decodeOldRecord(as: ProgressKey.self, decoder: decoder) {
                                onEvent(.progressDeleted(memberId: key.member_id,
                                                         planId: key.plan_id ?? SeedPlanData.canonicalPlanId,
                                                         day: key.day))
                            }
                        }
                    }
                }
                group.addTask {
                    for await insert in commentInserts {
                        if let comment = try? insert.decodeRecord(as: GroupComment.self, decoder: decoder) {
                            onEvent(.comment(comment))
                        }
                    }
                }
                group.addTask {
                    for await update in commentUpdates {
                        if let comment = try? update.decodeRecord(as: GroupComment.self, decoder: decoder) {
                            onEvent(.comment(comment))
                        }
                    }
                }
                group.addTask {
                    for await delete in commentDeletes {
                        if let key = try? delete.decodeOldRecord(as: CommentKey.self, decoder: decoder) {
                            onEvent(.commentDeleted(id: key.id))
                        }
                    }
                }
                // Runs until the channel is lost, or until the subscription is cancelled, which
                // also ends every loop above (AsyncStream iteration stops on task cancellation).
                for await _ in channelLost { break }
                group.cancelAll()
            }
            guard !Task.isCancelled else { return }
            print("[BridgeWord] Realtime channel stayed down; dropping it.")
            await client.removeChannel(channel)
            onFailure()
        }

        return GroupSubscription {
            task.cancel()
            Task { await client.removeChannel(channel) }
        }
    }
}
#endif

// MARK: - Offline fallback

final class LocalDemoBackend: GroupBackend, @unchecked Sendable {
    private let lock = NSLock()
    private var progress: [MemberProgress] = []
    private var comments: [GroupComment] = SeedPlanData.demoComments
    private var groups: [GroupSummary] = [SeedPlanData.demoGroup]
    private var memberships: [UUID: [UUID]] = [SeedIDs.group: SeedPlanData.demoMembers.map(\.id)]
    var isLive: Bool { false }

    func fetchMembers(groupId: UUID) async throws -> [GroupMember] {
        let ids = lock.withLock { memberships[groupId] ?? [] }
        return SeedPlanData.demoFriends.filter { ids.contains($0.id) }.map {
            GroupMember(id: $0.id, groupId: groupId, name: $0.name, primaryLang: $0.primaryLang,
                        heartLang: $0.heartLang, country: $0.country)
        }
    }

    func fetchGroups(memberId: UUID) async throws -> [GroupSummary] {
        lock.withLock {
            groups.filter { memberships[$0.id]?.contains(memberId) == true }.map {
                var group = $0
                group.memberCount = memberships[$0.id]?.count ?? 0
                return group
            }
        }
    }

    func fetchFriends() async throws -> [Friend] { SeedPlanData.demoFriends }

    func createGroup(_ group: GroupSummary, memberIds: [UUID]) async throws {
        lock.withLock {
            if !groups.contains(where: { $0.id == group.id }) { groups.append(group) }
            var ids = memberships[group.id] ?? []
            for id in memberIds where !ids.contains(id) { ids.append(id) }
            memberships[group.id] = ids
        }
    }

    func fetchProgress(memberIds: [UUID]) async throws -> [MemberProgress] {
        lock.withLock { progress.filter { memberIds.contains($0.memberId) } }
    }

    func fetchComments(groupId: UUID) async throws -> [GroupComment] {
        lock.withLock { comments.filter { $0.groupId == groupId } }
    }

    func markDayComplete(memberId: UUID, planId: String, day: Int, readLang: AppLang) async throws -> MemberProgress {
        let row = MemberProgress(memberId: memberId, planId: planId, day: day, completedAt: .now, readLang: readLang)
        lock.withLock {
            progress.removeAll { $0.memberId == memberId && $0.planId == planId && $0.day == day }
            progress.append(row)
        }
        return row
    }

    func insertComment(_ comment: GroupComment) async throws {
        lock.withLock {
            if let index = comments.firstIndex(where: { $0.id == comment.id }) {
                comments[index] = comment
            } else {
                comments.append(comment)
            }
        }
    }

    func updateCommentTranslations(id: UUID, translations: [String: String]) async throws {
        lock.withLock {
            guard let index = comments.firstIndex(where: { $0.id == id }) else { return }
            comments[index].translations = translations
        }
    }

    func translate(text: String, sourceTag: String, targetLangs: [AppLang]) async throws -> [String: String] {
        [:] // No LLM offline; readers see the original text.
    }

    func subscribeToGroup(
        groupId: UUID,
        onEvent: @escaping @Sendable (GroupEvent) -> Void,
        onSubscribed: @escaping @Sendable () -> Void,
        onFailure: @escaping @Sendable () -> Void
    ) -> GroupSubscription {
        GroupSubscription {} // Single device: nothing to stream.
    }
}
