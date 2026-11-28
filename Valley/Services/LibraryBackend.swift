import Foundation
#if canImport(Supabase)
import Supabase
#endif

// OWNER: W1-9 (library lane). PLAN 2.11.3.
//
// Storage behind the personal library (highlights, saved verses, notes, prayers).
//  - `SupabaseLibraryBackend`: the four tables from
//    supabase/migrations/20261128200000_personal_library.sql, plus realtime.
//  - `LocalLibraryBackend`: one JSON file on the phone. Used when the supabase-swift package or
//    the Supabase config is missing, and by `LibraryStore` for the rest of the process once the
//    server says the tables do not exist yet (`LibraryBackendError.missingTable`).
//
// `LibraryStore` is the only caller, and it wraps every call here in `withDeadline`.

protocol LibraryBackend: AnyObject, Sendable {
    /// True for the on-phone backend: nothing leaves the device and there is no realtime.
    var isLocal: Bool { get }

    func fetchHighlights(memberId: UUID) async throws -> [HighlightRow]
    func upsertHighlight(_ row: HighlightRow) async throws
    func deleteHighlight(memberId: UUID, versionId: Int, usfm: String) async throws

    func fetchBookmarks(memberId: UUID) async throws -> [BookmarkRow]
    func upsertBookmark(_ row: BookmarkRow) async throws
    func deleteBookmark(memberId: UUID, versionId: Int, usfm: String) async throws

    func fetchNotes(memberId: UUID) async throws -> [NoteRow]
    func upsertNote(_ row: NoteRow) async throws
    func deleteNote(id: UUID) async throws

    /// The member's own prayers (private and group) plus every `visibility == group` prayer in `groupId`.
    func fetchPrayers(memberId: UUID, groupId: UUID) async throws -> [PrayerRow]
    /// Idempotent: a replay of a prayer that already landed overwrites it instead of failing.
    func insertPrayer(_ row: PrayerRow) async throws
    func updatePrayer(id: UUID, answered: Bool) async throws
    func updatePrayerTranslations(id: UUID, translations: [String: String]) async throws
    func deletePrayer(id: UUID) async throws

    /// Live changes to this member's highlights and to the group's prayers. Returns once the channel
    /// has joined, or nil when there is no realtime (local backend) or the join failed.
    func subscribe(memberId: UUID, groupId: UUID,
                   onEvent: @escaping @Sendable (LibraryEvent) -> Void) async -> GroupSubscription?

    /// Same as `subscribe(memberId:groupId:onEvent:)`, and also reports the joined channel's health.
    ///  - `onRejoined`: the channel went down and the SDK rejoined it. Changes made while it was
    ///    down were missed, so the caller should refetch.
    ///  - `onLost`: the channel stayed down past the rejoin grace period (server closed it, or the
    ///    rejoin keeps failing). It has been removed; the caller should drop its subscription so the
    ///    next refresh builds a fresh one.
    /// Neither fires after the returned subscription is cancelled.
    func subscribe(memberId: UUID, groupId: UUID,
                   onEvent: @escaping @Sendable (LibraryEvent) -> Void,
                   onRejoined: @escaping @Sendable () -> Void,
                   onLost: @escaping @Sendable () -> Void) async -> GroupSubscription?
}

extension LibraryBackend {
    /// Backends without channel health (the phone, test doubles) ignore the health callbacks.
    func subscribe(memberId: UUID, groupId: UUID,
                   onEvent: @escaping @Sendable (LibraryEvent) -> Void,
                   onRejoined: @escaping @Sendable () -> Void,
                   onLost: @escaping @Sendable () -> Void) async -> GroupSubscription? {
        await subscribe(memberId: memberId, groupId: groupId, onEvent: onEvent)
    }
}

/// One realtime change.
enum LibraryEvent: Sendable {
    case highlightUpserted(HighlightRow)
    case highlightDeleted(memberId: UUID, versionId: Int, usfm: String)
    case prayerUpserted(PrayerRow)
    case prayerDeleted(UUID)
}

enum LibraryBackendError: Error, Sendable {
    /// The library tables are not on the server yet (the migration has not been run).
    case missingTable
    case notConfigured
    case decoding
}

enum LibraryBackends {
    /// The single on-phone backend. Every store that falls back to the phone shares this instance,
    /// so they all read and write one file under one lock.
    static let local: any LibraryBackend = LocalLibraryBackend()

    /// Supabase when the group backend is live, otherwise the phone.
    static let current: any LibraryBackend = {
        #if canImport(Supabase)
        if let service = GroupBackends.current as? SupabaseService {
            return SupabaseLibraryBackend(client: service.client)
        }
        #endif
        return local
    }()
}

// MARK: - Lossy decoding

/// Decodes a JSON array, dropping elements that fail to decode instead of failing the whole list.
private struct LossyRows<Row: Decodable>: Decodable {
    let rows: [Row]

    init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        var rows: [Row] = []
        while !container.isAtEnd {
            if let row = try? container.decode(Row.self) {
                rows.append(row)
            } else if (try? container.decode(SkippedElement.self)) == nil {
                break   // cannot step past the element; stop rather than loop forever
            }
        }
        self.rows = rows
    }
}

/// Decodes any JSON value and discards it, so `LossyRows` can step past a bad element.
private struct SkippedElement: Decodable {
    init(from decoder: any Decoder) throws {}
}

// MARK: - Live Supabase

#if canImport(Supabase)
final class SupabaseLibraryBackend: LibraryBackend {
    let client: SupabaseClient
    var isLocal: Bool { false }

    init(client: SupabaseClient) {
        self.client = client
    }

    // Highlights

    func fetchHighlights(memberId: UUID) async throws -> [HighlightRow] {
        try await mapped {
            let data = try await client.from("highlights")
                .select()
                .eq("member_id", value: memberId)
                .order("updated_at", ascending: false)
                .execute()
                .data
            return try Self.decodeRows(HighlightRow.self, from: data)
        }
    }

    func upsertHighlight(_ row: HighlightRow) async throws {
        // The row is passed straight to the request encoder, the same way SupabaseService
        // writes GroupComment, so dates go out as ISO-8601 strings.
        try await mapped {
            try await client.from("highlights")
                .upsert(row, onConflict: "member_id,version_id,usfm", returning: .minimal)
                .execute()
        }
    }

    func deleteHighlight(memberId: UUID, versionId: Int, usfm: String) async throws {
        try await mapped {
            try await client.from("highlights")
                .delete(returning: .minimal)
                .eq("member_id", value: memberId)
                .eq("version_id", value: versionId)
                .eq("usfm", value: usfm)
                .execute()
        }
    }

    // Bookmarks

    func fetchBookmarks(memberId: UUID) async throws -> [BookmarkRow] {
        try await mapped {
            let data = try await client.from("bookmarks")
                .select()
                .eq("member_id", value: memberId)
                .order("created_at", ascending: false)
                .execute()
                .data
            return try Self.decodeRows(BookmarkRow.self, from: data)
        }
    }

    func upsertBookmark(_ row: BookmarkRow) async throws {
        try await mapped {
            try await client.from("bookmarks")
                .upsert(row, onConflict: "member_id,version_id,usfm", returning: .minimal)
                .execute()
        }
    }

    func deleteBookmark(memberId: UUID, versionId: Int, usfm: String) async throws {
        try await mapped {
            try await client.from("bookmarks")
                .delete(returning: .minimal)
                .eq("member_id", value: memberId)
                .eq("version_id", value: versionId)
                .eq("usfm", value: usfm)
                .execute()
        }
    }

    // Notes

    func fetchNotes(memberId: UUID) async throws -> [NoteRow] {
        try await mapped {
            let data = try await client.from("notes")
                .select()
                .eq("member_id", value: memberId)
                .order("updated_at", ascending: false)
                .execute()
                .data
            return try Self.decodeRows(NoteRow.self, from: data)
        }
    }

    func upsertNote(_ row: NoteRow) async throws {
        try await mapped {
            try await client.from("notes")
                .upsert(row, onConflict: "id", returning: .minimal)
                .execute()
        }
    }

    func deleteNote(id: UUID) async throws {
        try await mapped {
            try await client.from("notes")
                .delete(returning: .minimal)
                .eq("id", value: id)
                .execute()
        }
    }

    // Prayers

    func fetchPrayers(memberId: UUID, groupId: UUID) async throws -> [PrayerRow] {
        let member = memberId.uuidString.lowercased()
        let group = groupId.uuidString.lowercased()
        return try await mapped {
            let data = try await client.from("prayers")
                .select()
                .or("member_id.eq.\(member),and(group_id.eq.\(group),visibility.eq.group)")
                .order("created_at", ascending: false)
                .execute()
                .data
            return try Self.decodeRows(PrayerRow.self, from: data)
        }
    }

    func insertPrayer(_ row: PrayerRow) async throws {
        // ON CONFLICT (id) DO UPDATE, so a retry of a prayer that already landed succeeds.
        try await mapped {
            try await client.from("prayers")
                .upsert(row, onConflict: "id", returning: .minimal)
                .execute()
        }
    }

    func updatePrayer(id: UUID, answered: Bool) async throws {
        struct Patch: Encodable, Sendable { let answered: Bool }
        try await mapped {
            try await client.from("prayers")
                .update(Patch(answered: answered), returning: .minimal)
                .eq("id", value: id)
                .execute()
        }
    }

    func updatePrayerTranslations(id: UUID, translations: [String: String]) async throws {
        struct Patch: Encodable, Sendable { let translations: [String: String] }
        try await mapped {
            try await client.from("prayers")
                .update(Patch(translations: translations), returning: .minimal)
                .eq("id", value: id)
                .execute()
        }
    }

    func deletePrayer(id: UUID) async throws {
        try await mapped {
            try await client.from("prayers")
                .delete(returning: .minimal)
                .eq("id", value: id)
                .execute()
        }
    }

    // Realtime

    /// How long a joined channel may stay down (socket reconnecting, SDK rejoining) before we
    /// give up on it and report it lost. Matches SupabaseService.
    private static let rejoinGrace: Duration = .seconds(20)

    func subscribe(memberId: UUID, groupId: UUID,
                   onEvent: @escaping @Sendable (LibraryEvent) -> Void) async -> GroupSubscription? {
        await subscribe(memberId: memberId, groupId: groupId, onEvent: onEvent,
                        onRejoined: {}, onLost: {})
    }

    func subscribe(memberId: UUID, groupId: UUID,
                   onEvent: @escaping @Sendable (LibraryEvent) -> Void,
                   onRejoined: @escaping @Sendable () -> Void,
                   onLost: @escaping @Sendable () -> Void) async -> GroupSubscription? {
        // A fresh topic per subscription: `client.channel(_:)` hands back an existing channel with
        // the same topic, which may still be mid-removal from a previous subscription.
        let topic = "library-\(UUID().uuidString.prefix(8).lowercased())"
        let channel = client.channel(topic)

        // This member's highlights, from any device.
        let highlightInserts = channel.postgresChange(
            InsertAction.self, schema: "public", table: "highlights",
            filter: .eq("member_id", value: memberId)
        )
        let highlightUpdates = channel.postgresChange(
            UpdateAction.self, schema: "public", table: "highlights",
            filter: .eq("member_id", value: memberId)
        )
        // The group's prayers, and this member's own prayers (private ones have no group_id).
        let groupPrayerInserts = channel.postgresChange(
            InsertAction.self, schema: "public", table: "prayers",
            filter: .eq("group_id", value: groupId)
        )
        let groupPrayerUpdates = channel.postgresChange(
            UpdateAction.self, schema: "public", table: "prayers",
            filter: .eq("group_id", value: groupId)
        )
        let ownPrayerInserts = channel.postgresChange(
            InsertAction.self, schema: "public", table: "prayers",
            filter: .eq("member_id", value: memberId)
        )
        let ownPrayerUpdates = channel.postgresChange(
            UpdateAction.self, schema: "public", table: "prayers",
            filter: .eq("member_id", value: memberId)
        )
        // Postgres DELETE events can't be filtered, so these are unfiltered. With RLS on, the old
        // record of a DELETE carries only the primary key (even with replica identity full).
        // Highlights' key is (member_id, version_id, usfm), so the member check below still works;
        // prayers' key is `id` alone, so every prayer delete is forwarded and LibraryStore ignores
        // ids it does not hold.
        let highlightDeletes = channel.postgresChange(DeleteAction.self, schema: "public", table: "highlights")
        let prayerDeletes = channel.postgresChange(DeleteAction.self, schema: "public", table: "prayers")

        let client = self.client
        do {
            try await channel.subscribeWithError()
        } catch {
            print("[Library] Realtime subscribe failed: \(error)")
            await client.removeChannel(channel)
            return nil
        }
        // The caller gave up (deadline or cancellation) while the channel was joining.
        if Task.isCancelled {
            await client.removeChannel(channel)
            return nil
        }

        let decoder = BridgeJSON.decoder
        struct HighlightKey: Decodable {
            let member_id: UUID
            let version_id: Int
            let usfm: String
        }
        struct PrayerKey: Decodable { let id: UUID }
        let grace = Self.rejoinGrace

        let task = Task {
            // Yields once the channel has been down for `grace` without the SDK rejoining it.
            let (channelLost, reportLost) = AsyncStream<Void>.makeStream()
            await withTaskGroup(of: Void.self) { group in
                group.addTask {
                    // After a network drop the SDK reconnects the socket and rejoins by itself
                    // (subscribed → unsubscribed → subscribing → subscribed). A channel the server
                    // closed, or one whose rejoin keeps failing, stays down for good.
                    // `statusChange` replays the current status (subscribed) first.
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
                                if !Task.isCancelled { onRejoined() }   // missed changes while down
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
                    for await action in highlightInserts {
                        if let row = try? action.decodeRecord(as: HighlightRow.self, decoder: decoder),
                           row.memberId == memberId {
                            onEvent(.highlightUpserted(row))
                        }
                    }
                }
                group.addTask {
                    for await action in highlightUpdates {
                        if let row = try? action.decodeRecord(as: HighlightRow.self, decoder: decoder),
                           row.memberId == memberId {
                            onEvent(.highlightUpserted(row))
                        }
                    }
                }
                group.addTask {
                    for await action in highlightDeletes {
                        if let key = try? action.decodeOldRecord(as: HighlightKey.self, decoder: decoder),
                           key.member_id == memberId {
                            onEvent(.highlightDeleted(memberId: key.member_id, versionId: key.version_id, usfm: key.usfm))
                        }
                    }
                }
                group.addTask {
                    for await action in groupPrayerInserts {
                        if let row = try? action.decodeRecord(as: PrayerRow.self, decoder: decoder) {
                            onEvent(.prayerUpserted(row))
                        }
                    }
                }
                group.addTask {
                    for await action in groupPrayerUpdates {
                        if let row = try? action.decodeRecord(as: PrayerRow.self, decoder: decoder) {
                            onEvent(.prayerUpserted(row))
                        }
                    }
                }
                group.addTask {
                    for await action in ownPrayerInserts {
                        if let row = try? action.decodeRecord(as: PrayerRow.self, decoder: decoder) {
                            onEvent(.prayerUpserted(row))
                        }
                    }
                }
                group.addTask {
                    for await action in ownPrayerUpdates {
                        if let row = try? action.decodeRecord(as: PrayerRow.self, decoder: decoder) {
                            onEvent(.prayerUpserted(row))
                        }
                    }
                }
                group.addTask {
                    for await action in prayerDeletes {
                        // Only the primary key arrives (see above), so there is nothing to filter on.
                        if let key = try? action.decodeOldRecord(as: PrayerKey.self, decoder: decoder) {
                            onEvent(.prayerDeleted(key.id))
                        }
                    }
                }
                // Runs until the channel is lost, or until the subscription is cancelled, which
                // also ends every loop above (AsyncStream iteration stops on task cancellation).
                for await _ in channelLost { break }
                group.cancelAll()
            }
            guard !Task.isCancelled else { return }
            print("[Library] Realtime channel stayed down; dropping it.")
            await client.removeChannel(channel)
            onLost()
        }

        return GroupSubscription {
            task.cancel()
            Task { await client.removeChannel(channel) }
        }
    }

    // Helpers

    /// Turns "the table does not exist" into `LibraryBackendError.missingTable`; other errors pass through.
    /// Writes call it only for its error mapping, so their result is discardable.
    @discardableResult
    private func mapped<T>(_ operation: () async throws -> T) async throws -> T {
        do {
            return try await operation()
        } catch let error as LibraryBackendError {
            throw error
        } catch {
            if Self.isMissingTable(error) { throw LibraryBackendError.missingTable }
            throw error
        }
    }

    /// PGRST205: PostgREST has no such table in its schema cache. 42P01: Postgres "relation does not exist".
    private static func isMissingTable(_ error: any Error) -> Bool {
        let text = String(describing: error)
        return text.contains("PGRST205") || text.contains("Could not find the table") || text.contains("42P01")
    }

    private static func decodeRows<Row: Decodable>(_ type: Row.Type, from data: Data) throws -> [Row] {
        do {
            return try BridgeJSON.decoder.decode(LossyRows<Row>.self, from: data).rows
        } catch {
            throw LibraryBackendError.decoding
        }
    }
}
#endif

// MARK: - On-phone fallback

/// The library in one JSON file: Application Support/Valley/library-v1.json. Every file access
/// and every read or write of the in-memory copy happens under `lock`. A missing or corrupt file
/// reads as empty and is replaced by the next write. It never throws `missingTable`.
final class LocalLibraryBackend: LibraryBackend, @unchecked Sendable {
    private struct Contents: Codable {
        var highlights: [HighlightRow] = []
        var bookmarks: [BookmarkRow] = []
        var notes: [NoteRow] = []
        var prayers: [PrayerRow] = []
    }

    private let lock = NSLock()
    private let fileURL: URL?
    private var contents: Contents?   // loaded on first access

    var isLocal: Bool { true }

    init(fileURL: URL? = LocalLibraryBackend.defaultFileURL) {
        self.fileURL = fileURL
    }

    static var defaultFileURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Valley", isDirectory: true)
            .appendingPathComponent("library-v1.json", isDirectory: false)
    }

    // Highlights

    func fetchHighlights(memberId: UUID) async throws -> [HighlightRow] {
        read { $0.highlights.filter { $0.memberId == memberId }.sorted { $0.updatedAt > $1.updatedAt } }
    }

    func upsertHighlight(_ row: HighlightRow) async throws {
        write { contents in
            contents.highlights.removeAll { Self.sameVerse($0.memberId, $0.versionId, $0.usfm, row.memberId, row.versionId, row.usfm) }
            contents.highlights.append(row)
        }
    }

    func deleteHighlight(memberId: UUID, versionId: Int, usfm: String) async throws {
        write { contents in
            contents.highlights.removeAll { Self.sameVerse($0.memberId, $0.versionId, $0.usfm, memberId, versionId, usfm) }
        }
    }

    // Bookmarks

    func fetchBookmarks(memberId: UUID) async throws -> [BookmarkRow] {
        read { $0.bookmarks.filter { $0.memberId == memberId }.sorted { $0.createdAt > $1.createdAt } }
    }

    func upsertBookmark(_ row: BookmarkRow) async throws {
        write { contents in
            contents.bookmarks.removeAll { Self.sameVerse($0.memberId, $0.versionId, $0.usfm, row.memberId, row.versionId, row.usfm) }
            contents.bookmarks.append(row)
        }
    }

    func deleteBookmark(memberId: UUID, versionId: Int, usfm: String) async throws {
        write { contents in
            contents.bookmarks.removeAll { Self.sameVerse($0.memberId, $0.versionId, $0.usfm, memberId, versionId, usfm) }
        }
    }

    // Notes

    func fetchNotes(memberId: UUID) async throws -> [NoteRow] {
        read { $0.notes.filter { $0.memberId == memberId }.sorted { $0.updatedAt > $1.updatedAt } }
    }

    func upsertNote(_ row: NoteRow) async throws {
        write { contents in
            contents.notes.removeAll { $0.id == row.id }
            contents.notes.append(row)
        }
    }

    func deleteNote(id: UUID) async throws {
        write { contents in contents.notes.removeAll { $0.id == id } }
    }

    // Prayers

    func fetchPrayers(memberId: UUID, groupId: UUID) async throws -> [PrayerRow] {
        read { contents in
            contents.prayers
                .filter { $0.memberId == memberId || ($0.visibility == .group && $0.groupId == groupId) }
                .sorted { $0.createdAt > $1.createdAt }
        }
    }

    func insertPrayer(_ row: PrayerRow) async throws {
        write { contents in
            contents.prayers.removeAll { $0.id == row.id }
            contents.prayers.append(row)
        }
    }

    func updatePrayer(id: UUID, answered: Bool) async throws {
        write { contents in
            if let index = contents.prayers.firstIndex(where: { $0.id == id }) {
                contents.prayers[index].answered = answered
            }
        }
    }

    func updatePrayerTranslations(id: UUID, translations: [String: String]) async throws {
        write { contents in
            if let index = contents.prayers.firstIndex(where: { $0.id == id }) {
                contents.prayers[index].translations = translations
            }
        }
    }

    func deletePrayer(id: UUID) async throws {
        write { contents in contents.prayers.removeAll { $0.id == id } }
    }

    func subscribe(memberId: UUID, groupId: UUID,
                   onEvent: @escaping @Sendable (LibraryEvent) -> Void) async -> GroupSubscription? {
        nil   // one phone, one writer: nothing to listen to
    }

    // File access (all under `lock`)

    private func read<T>(_ body: (Contents) -> T) -> T {
        lock.withLock { body(loadedLocked()) }
    }

    private func write(_ body: (inout Contents) -> Void) {
        lock.withLock {
            var current = loadedLocked()
            body(&current)
            contents = current
            saveLocked(current)
        }
    }

    private func loadedLocked() -> Contents {
        if let contents { return contents }
        var loaded = Contents()
        if let fileURL, let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(Contents.self, from: data) {
            loaded = decoded
        }
        contents = loaded
        return loaded
    }

    private func saveLocked(_ value: Contents) {
        guard let fileURL else { return }
        do {
            let data = try JSONEncoder().encode(value)
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            // The in-memory copy still holds the change; the next write tries the file again.
            print("[Library] Could not save the on-phone library: \(error.localizedDescription)")
        }
    }

    private static func sameVerse(_ m1: UUID, _ v1: Int, _ u1: String, _ m2: UUID, _ v2: Int, _ u2: String) -> Bool {
        m1 == m2 && v1 == v2 && u1 == u2
    }
}
