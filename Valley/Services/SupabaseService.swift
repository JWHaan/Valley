import Foundation
#if canImport(Supabase)
import Supabase
#endif

// OWNER: Kynaston (Lanes B + D).
//
// `GroupBackend` is what the views talk to. Two implementations:
//  - `SupabaseService`  — live Postgres + Realtime + Edge Functions (needs the
//    supabase-swift package AND a bundled SupabaseConfig.plist).
//  - `LocalDemoBackend` — in-memory, single-device fallback so the app always
//    runs, e.g. before the package is added or if venue Wi-Fi dies.
//
// `GroupBackends.current` picks the live one automatically when it can.

protocol GroupBackend: AnyObject, Sendable {
    var isLive: Bool { get }
    func fetchMembers(groupId: UUID) async throws -> [GroupMember]
    func fetchProgress(memberIds: [UUID]) async throws -> [MemberProgress]
    func fetchComments(groupId: UUID) async throws -> [GroupComment]
    func markDayComplete(memberId: UUID, day: Int, readLang: AppLang) async throws -> MemberProgress
    func insertComment(_ comment: GroupComment) async throws
    func translate(text: String, sourceLang: AppLang, targetLangs: [AppLang]) async throws -> [String: String]
    /// Streams live changes. Call `cancel()` on the returned token when the view goes away.
    func subscribeToGroup(
        groupId: UUID,
        onProgress: @escaping @Sendable (MemberProgress) -> Void,
        onComment: @escaping @Sendable (GroupComment) -> Void
    ) -> GroupSubscription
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
        print("[BridgeWord] SupabaseConfig.plist missing or empty — using LocalDemoBackend.")
        #else
        print("[BridgeWord] supabase-swift package not added — using LocalDemoBackend.")
        #endif
        return LocalDemoBackend()
    }()
}

// MARK: - Config

/// Reads `SupabaseConfig.plist` (gitignored) from the app bundle.
/// Copy `SupabaseConfig.sample.plist` from the repo root into `Valley/` and fill it in.
struct SupabaseConfig: Sendable {
    let url: URL
    let anonKey: String

    static func load() -> SupabaseConfig? {
        guard let fileURL = Bundle.main.url(forResource: "SupabaseConfig", withExtension: "plist"),
              let data = try? Data(contentsOf: fileURL),
              let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let urlString = dict["SUPABASE_URL"] as? String,
              let url = URL(string: urlString), url.host != nil,
              let key = dict["SUPABASE_ANON_KEY"] as? String,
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
        try await client.from("members")
            .select()
            .eq("group_id", value: groupId)
            .order("name")
            .execute()
            .value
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

    func markDayComplete(memberId: UUID, day: Int, readLang: AppLang) async throws -> MemberProgress {
        let row = MemberProgress(memberId: memberId, day: day, completedAt: .now, readLang: readLang)
        try await client.from("progress")
            .upsert(row, onConflict: "member_id,day", returning: .minimal)
            .execute()
        return row
    }

    func insertComment(_ comment: GroupComment) async throws {
        try await client.from("comments")
            .insert(comment, returning: .minimal)
            .execute()
    }

    func translate(text: String, sourceLang: AppLang, targetLangs: [AppLang]) async throws -> [String: String] {
        struct Request: Encodable {
            let text: String
            let source_lang: String
            let target_langs: [String]
        }
        struct Response: Decodable { let translations: [String: String] }
        let request = Request(text: text, source_lang: sourceLang.rawValue, target_langs: targetLangs.map(\.rawValue))
        let response: Response = try await client.functions.invoke(
            "translate",
            options: FunctionInvokeOptions(body: request)
        )
        return response.translations
    }

    func subscribeToGroup(
        groupId: UUID,
        onProgress: @escaping @Sendable (MemberProgress) -> Void,
        onComment: @escaping @Sendable (GroupComment) -> Void
    ) -> GroupSubscription {
        let channel = client.channel("group-\(groupId.uuidString.lowercased())")
        // `progress` has no group_id column, so we listen to the table and the store
        // filters by member id. Fine for a demo-sized group.
        let progressChanges = channel.postgresChange(AnyAction.self, schema: "public", table: "progress")
        let commentInserts = channel.postgresChange(
            InsertAction.self, schema: "public", table: "comments",
            filter: .eq("group_id", value: groupId)
        )
        let decoder = BridgeJSON.decoder

        let task = Task {
            do {
                try await channel.subscribeWithError()
            } catch {
                print("[BridgeWord] Realtime subscribe failed: \(error)")
                return
            }
            await withTaskGroup(of: Void.self) { group in
                group.addTask {
                    for await change in progressChanges {
                        let row: MemberProgress?
                        switch change {
                        case .insert(let action): row = try? action.decodeRecord(as: MemberProgress.self, decoder: decoder)
                        case .update(let action): row = try? action.decodeRecord(as: MemberProgress.self, decoder: decoder)
                        case .delete: row = nil
                        }
                        if let row { onProgress(row) }
                    }
                }
                group.addTask {
                    for await insert in commentInserts {
                        if let comment = try? insert.decodeRecord(as: GroupComment.self, decoder: decoder) {
                            onComment(comment)
                        }
                    }
                }
            }
        }

        let client = self.client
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
    var isLive: Bool { false }

    func fetchMembers(groupId: UUID) async throws -> [GroupMember] { SeedPlanData.demoMembers }

    func fetchProgress(memberIds: [UUID]) async throws -> [MemberProgress] {
        lock.withLock { progress.filter { memberIds.contains($0.memberId) } }
    }

    func fetchComments(groupId: UUID) async throws -> [GroupComment] {
        lock.withLock { comments }
    }

    func markDayComplete(memberId: UUID, day: Int, readLang: AppLang) async throws -> MemberProgress {
        let row = MemberProgress(memberId: memberId, day: day, completedAt: .now, readLang: readLang)
        lock.withLock {
            progress.removeAll { $0.memberId == memberId && $0.day == day }
            progress.append(row)
        }
        return row
    }

    func insertComment(_ comment: GroupComment) async throws {
        lock.withLock { comments.append(comment) }
    }

    func translate(text: String, sourceLang: AppLang, targetLangs: [AppLang]) async throws -> [String: String] {
        [:] // No LLM offline; readers see the original text.
    }

    func subscribeToGroup(
        groupId: UUID,
        onProgress: @escaping @Sendable (MemberProgress) -> Void,
        onComment: @escaping @Sendable (GroupComment) -> Void
    ) -> GroupSubscription {
        GroupSubscription {}
    }
}
