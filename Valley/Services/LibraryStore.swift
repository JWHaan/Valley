import Foundation
import Observation
import YouVersionPlatform

// OWNER: W1-9 (library lane). PLAN 2.11.4.
//
// The personal library for the current member: highlights, saved verses, notes and prayers.
//
// How a write works. Every mutator is synchronous and optimistic: it updates the arrays, marks the
// row pending, saves the snapshot to disk and returns. A background task then sends the row's
// current state to the backend inside `withDeadline`. Success clears the pending mark. Failure
// keeps it, and the row shows "Not synced yet" until `retryUnsynced()` (Try again, refresh, the
// next launch) gets it through. A write is never dropped.
//
// Row keys. `pendingKeys`, `isUnsynced(_:)` and the `key(…)` helpers below use these strings
// (a UUID is interpolated as `uuidString`, upper case):
//   highlight  "h|\(versionId)|\(usfm)"    LibraryStore.key(row) or key(highlightVersionId:usfm:)
//   saved      "b|\(versionId)|\(usfm)"    LibraryStore.key(row) or key(bookmarkVersionId:usfm:)
//   note       "n|\(id)"                   LibraryStore.key(row) or key(noteId:)
//   prayer     "p|\(id)"                   LibraryStore.key(row) or key(prayerId:)
// `usfm` is `PassageRef.usfmLabel`, e.g. "ROM 8:28".
//
// Where the rows live. Supabase when the library tables exist. When the server says they are
// missing, the store switches to `LibraryBackends.local` for the rest of the process, copies the
// pending rows into the on-phone file and reports `.phoneOnly`. A cache of everything shown is kept
// per member in Application Support/Valley/library-cache-<memberId>.json and shown first on start.
// Once the server answers in a later process, rows left on the phone file that the server lacks are
// marked pending and uploaded (`adoptPhoneRows`).
//
// Honesty. A private prayer is stored without a group and is never sent to translation. Only a
// group prayer in a group with more than one language is translated.

enum LibrarySyncState: Equatable, Sendable { case live, phoneOnly, offline }

@MainActor @Observable final class LibraryStore {
    // State (read by views)
    private(set) var highlights: [HighlightRow] = []
    private(set) var bookmarks: [BookmarkRow] = []
    private(set) var notes: [NoteRow] = []               // newest updatedAt first
    private(set) var prayers: [PrayerRow] = []           // own, newest first
    private(set) var groupPrayers: [PrayerRow] = []      // visibility == .group in this group, newest first
    private(set) var syncState: LibrarySyncState = .live
    private(set) var isLoaded: Bool = false
    private(set) var unsyncedCount: Int = 0              // writes not yet confirmed by the server

    // Identity
    @ObservationIgnored private var memberId: UUID?
    @ObservationIgnored private var groupId: UUID?
    /// Bumped on every member switch. Work started for an earlier member drops its results.
    @ObservationIgnored private var memberEpoch = 0

    // Backend
    @ObservationIgnored private var backend: any LibraryBackend
    @ObservationIgnored private let cacheDirectory: URL?
    @ObservationIgnored private let paintsHighlights: Bool

    // Pending writes
    /// Keys whose last write has not reached the backend, in the order they were written.
    @ObservationIgnored private var pendingKeys: [String] = []
    /// Keys with a write on the wire right now. They are not counted as unsynced while it runs.
    private var inFlightKeys: Set<String> = []
    @ObservationIgnored private var writeGeneration: [String: Int] = [:]
    @ObservationIgnored private var writeTasks: [String: Task<Void, Never>] = [:]
    /// Keys this member wrote in this process. Their local state is newer than anything on the phone file.
    @ObservationIgnored private var writtenKeys: Set<String> = []

    // Stale-fetch guard
    /// Bumped on every local write and every realtime change.
    @ObservationIgnored private var changeClock = 0
    /// The clock value of each key's latest change. A fetch keeps the local row for any key changed
    /// after the fetch started.
    @ObservationIgnored private var changedAt: [String: Int] = [:]

    // Rows written to the phone file while the server had no library tables
    /// Members whose phone-file rows were already checked against the server in this process.
    @ObservationIgnored private var phoneImportedMembers: Set<UUID> = []
    /// Keys adopted from the phone file; the phone copy is removed once the server confirms them.
    @ObservationIgnored private var phoneImportKeys: Set<String> = []

    // Prayers
    /// Own prayer ids the backend is known to hold. Translations for a prayer not in here go out
    /// with the full row instead of a translations patch.
    @ObservationIgnored private var confirmedPrayerIds: Set<UUID> = []
    /// Other members' group prayers in this group.
    @ObservationIgnored private var othersGroupPrayers: [PrayerRow] = []
    /// The group's languages when each group prayer was written. Kept on disk per member
    /// (library-translate-<memberId>.json) so a repair survives a relaunch.
    @ObservationIgnored private var translationTargets: [UUID: Set<AppLang>] = [:]
    private var translationTasks: [UUID: Task<Void, Never>] = [:]

    // Sync and realtime
    @ObservationIgnored private var syncTask: (epoch: Int, task: Task<Void, Never>)?
    @ObservationIgnored private var subscription: GroupSubscription?
    @ObservationIgnored private var subscriptionToken: UUID?
    @ObservationIgnored private var isSubscribing = false

    // Highlights painted into the SDK's cache by this store, so a repaint can take them back out.
    @ObservationIgnored private var paintedRefs: [BibleReference] = []

    /// Translation repair schedule, the same as GroupStore's (seconds before each retry).
    private static let repairDelays: [Double] = [3, 10, 30, 60, 120]
    /// Someone else's group prayer younger than this may still be getting its translation.
    private static let othersTranslationGrace: TimeInterval = 240
    private static let noteLimit = 4000
    private static let prayerLimit = 2000
    private static let cacheQueue = DispatchQueue(label: "valley.library.cache")

    convenience init(backend: any LibraryBackend = LibraryBackends.current) {
        self.init(backend: backend, cacheDirectory: LibraryStore.defaultCacheDirectory, paintsHighlights: true)
    }

    /// `cacheDirectory: nil` keeps nothing on disk; `paintsHighlights: false` leaves the SDK's
    /// highlight cache alone (the self-test uses both).
    init(backend: any LibraryBackend, cacheDirectory: URL?, paintsHighlights: Bool) {
        self.backend = backend
        self.cacheDirectory = cacheDirectory
        self.paintsHighlights = paintsHighlights
        self.syncState = backend.isLocal ? .phoneOnly : .live
    }

    // MARK: - Row keys

    nonisolated static func key(highlightVersionId versionId: Int, usfm: String) -> String { "h|\(versionId)|\(usfm)" }
    nonisolated static func key(bookmarkVersionId versionId: Int, usfm: String) -> String { "b|\(versionId)|\(usfm)" }
    nonisolated static func key(noteId id: UUID) -> String { "n|\(id)" }
    nonisolated static func key(prayerId id: UUID) -> String { "p|\(id)" }
    nonisolated static func key(_ row: HighlightRow) -> String { key(highlightVersionId: row.versionId, usfm: row.usfm) }
    nonisolated static func key(_ row: BookmarkRow) -> String { key(bookmarkVersionId: row.versionId, usfm: row.usfm) }
    nonisolated static func key(_ row: NoteRow) -> String { key(noteId: row.id) }
    nonisolated static func key(_ row: PrayerRow) -> String { key(prayerId: row.id) }

    // MARK: - Lifecycle (RootTabView calls these)

    func start(memberId: UUID, groupId: UUID) async {    // safe to call repeatedly
        #if DEBUG
        Self.runSelfTestsOnce()
        #endif
        if self.memberId == memberId, self.groupId == groupId {
            await refresh()
            return
        }
        if self.groupId != groupId {
            self.groupId = groupId
            dropSubscription()
        }
        if self.memberId != memberId {
            switchMember(to: memberId)
        }
        await runSync()
    }

    func setCurrentMember(_ id: UUID) {
        guard id != memberId else { return }
        switchMember(to: id)
        guard groupId != nil else { return }   // start() has not run yet; it will load this member
        Task { await runSync() }
    }

    func refresh() async {
        await runSync()
    }

    /// Sends every pending row once, oldest write first, each inside `withDeadline`.
    func retryUnsynced() async {
        let epoch = memberEpoch
        for key in pendingKeys {
            guard epoch == memberEpoch else { return }
            guard pendingKeys.contains(key), writeTasks[key] == nil else { continue }
            send(key)
            await writeTasks[key]?.value
        }
    }

    // MARK: - Highlights

    func highlightColor(for ref: PassageRef, versionId: Int) -> HighlightColor? {
        let usfm = ref.usfmLabel
        guard let row = highlights.first(where: { $0.versionId == versionId && $0.usfm == usfm }) else { return nil }
        return HighlightColor(rawValue: row.color.lowercased())
    }

    func setHighlight(_ ref: PassageRef, versionId: Int, color: HighlightColor?) {   // nil removes
        guard let memberId else { return logNotStarted() }
        let usfm = ref.usfmLabel
        let existing = highlights.firstIndex { $0.versionId == versionId && $0.usfm == usfm }
        if let color {
            let row = HighlightRow(memberId: memberId, versionId: versionId, usfm: usfm,
                                   color: color.rawValue, updatedAt: .now)
            if let existing { highlights.remove(at: existing) }
            highlights.insert(row, at: 0)
        } else {
            guard let existing else { return }
            highlights.remove(at: existing)
        }
        repaintHighlights()
        recordWrite(Self.key(highlightVersionId: versionId, usfm: usfm))
    }

    /// Re-applies this member's highlights to the SDK cache (and removes the ones painted before).
    func repaintHighlights() {
        guard paintsHighlights else { return }
        let cache = BibleHighlightsCache.shared
        if !paintedRefs.isEmpty { cache.removeHighlights(paintedRefs) }
        let painted: [BibleHighlight] = highlights.compactMap { row in
            guard let ref = row.passageRef else { return nil }
            return BibleHighlight(BibleService.bibleReference(ref, versionId: row.versionId), color: row.color)
        }
        if !painted.isEmpty { cache.addHighlights(painted) }
        paintedRefs = painted.map(\.reference)
    }

    // MARK: - Saves and notes

    func isSaved(_ ref: PassageRef, versionId: Int) -> Bool {
        let usfm = ref.usfmLabel
        return bookmarks.contains { $0.versionId == versionId && $0.usfm == usfm }
    }

    func toggleSaved(_ ref: PassageRef, versionId: Int) {
        guard let memberId else { return logNotStarted() }
        let usfm = ref.usfmLabel
        if let index = bookmarks.firstIndex(where: { $0.versionId == versionId && $0.usfm == usfm }) {
            bookmarks.remove(at: index)
        } else {
            bookmarks.insert(BookmarkRow(memberId: memberId, versionId: versionId, usfm: usfm, createdAt: .now), at: 0)
        }
        recordWrite(Self.key(bookmarkVersionId: versionId, usfm: usfm))
    }

    func note(for ref: PassageRef, versionId: Int) -> NoteRow? {    // newest note on that verse
        let usfm = ref.usfmLabel
        return notes.first { $0.versionId == versionId && $0.usfm == usfm }
    }

    func saveNote(id: UUID?, ref: PassageRef, versionId: Int, body: String) {   // nil id creates
        guard let memberId else { return logNotStarted() }
        let text = String(body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.noteLimit))
        guard !text.isEmpty else {
            // An emptied note is a deleted note (the table refuses an empty body).
            if let id, notes.contains(where: { $0.id == id }) { deleteNote(id) }
            return
        }
        let now = Date.now
        let noteId = id ?? UUID()
        if let index = notes.firstIndex(where: { $0.id == noteId }) {
            notes[index].body = text
            notes[index].updatedAt = now
        } else {
            notes.append(NoteRow(id: noteId, memberId: memberId, versionId: versionId,
                                 usfm: ref.usfmLabel, body: text, createdAt: now, updatedAt: now))
        }
        notes.sort { $0.updatedAt > $1.updatedAt }
        recordWrite(Self.key(noteId: noteId))
    }

    func deleteNote(_ id: UUID) {
        guard notes.contains(where: { $0.id == id }) else { return }
        notes.removeAll { $0.id == id }
        recordWrite(Self.key(noteId: id))
    }

    // MARK: - Prayers

    func addPrayer(text: String, lang: AppLang, verseRef: PassageRef?, visibility: PrayerVisibility,
                   groupLanguages: Set<AppLang>) {
        guard let memberId else { return logNotStarted() }
        let body = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.prayerLimit))
        guard !body.isEmpty else { return }
        // A group prayer needs a group; a private prayer never carries one.
        let shared = visibility == .group && groupId != nil
        let row = PrayerRow(id: UUID(), memberId: memberId, groupId: shared ? groupId : nil,
                            verseRef: verseRef?.usfmLabel, lang: lang, text: body, translations: [:],
                            visibility: shared ? .group : .private, answered: false, createdAt: .now)
        prayers.insert(row, at: 0)
        rebuildGroupPrayers()
        recordWrite(Self.key(prayerId: row.id))

        // Only a group prayer in a group with more than one language is translated.
        if row.visibility == .group && groupLanguages.count > 1 {
            translationTargets[row.id] = groupLanguages
            saveTranslationTargets()
            startTranslation(for: row.id)
        }
    }

    func setAnswered(_ id: UUID, _ answered: Bool) {
        guard let index = prayers.firstIndex(where: { $0.id == id }), prayers[index].answered != answered else { return }
        prayers[index].answered = answered
        rebuildGroupPrayers()
        recordWrite(Self.key(prayerId: id))
    }

    func deletePrayer(_ id: UUID) {                     // own prayers only
        guard prayers.contains(where: { $0.id == id }) else { return }
        prayers.removeAll { $0.id == id }
        translationTasks[id]?.cancel()
        translationTasks[id] = nil
        dropTranslationTarget(id)
        rebuildGroupPrayers()
        recordWrite(Self.key(prayerId: id))
    }

    func isAwaitingTranslation(_ prayer: PrayerRow, groupLanguages: Set<AppLang>) -> Bool {
        guard prayer.visibility == .group, groupLanguages.count > 1 else { return false }
        let missing = groupLanguages.subtracting([prayer.lang]).contains { (prayer.translations[$0.rawValue] ?? "").isEmpty }
        guard missing else { return false }
        if prayer.memberId == memberId {
            return translationTasks[prayer.id] != nil   // this phone is still trying
        }
        return Date().timeIntervalSince(prayer.createdAt) < Self.othersTranslationGrace
    }

    func isUnsynced(_ id: String) -> Bool {      // row key; lists show "Not synced yet"
        pendingKeys.contains(id) && !inFlightKeys.contains(id)
    }

    // MARK: - Activity

    func activitySummary(progress: [MemberProgress], comments: [GroupComment],
                         planId: String, planLength: Int) -> ActivitySummary {
        guard let me = memberId else { return .empty }
        let myProgress = progress.filter { $0.memberId == me }
        let myComments = comments.filter { $0.authorId == me }
        let myPrayers = prayers.filter { $0.memberId == me }
        let planDays = Set(myProgress.filter { $0.planId == planId }.map(\.day)).count

        var counts = ActivityCounts()
        counts.highlights = highlights.count
        counts.notes = notes.count
        counts.saves = bookmarks.count
        counts.prayers = myPrayers.count
        counts.reflections = myComments.count
        counts.planDays = planDays
        counts.planComplete = planLength > 0 && planDays >= planLength

        var dates: [Date] = []
        dates += myProgress.map(\.completedAt)
        dates += highlights.map(\.updatedAt)
        dates += bookmarks.map(\.createdAt)
        dates += notes.map(\.updatedAt)
        dates += myPrayers.map(\.createdAt)
        dates += myComments.map(\.createdAt)
        return ActivitySummary.compute(activityDates: dates, counts: counts)
    }

    // MARK: - Member switch

    /// Clears everything shown before loading the new member, so no frame shows the previous
    /// member's rows.
    private func switchMember(to id: UUID) {
        memberEpoch += 1
        dropSubscription()
        for task in translationTasks.values { task.cancel() }
        translationTasks = [:]
        writeTasks = [:]
        writeGeneration = [:]
        writtenKeys = []
        changedAt = [:]
        phoneImportKeys = []
        inFlightKeys = []
        confirmedPrayerIds = []
        syncTask = nil

        memberId = id
        translationTargets = loadTranslationTargets(for: id)
        let snapshot = loadSnapshot(for: id)
        highlights = (snapshot?.highlights ?? []).filter { $0.memberId == id }
        bookmarks = (snapshot?.bookmarks ?? []).filter { $0.memberId == id }
        notes = (snapshot?.notes ?? []).filter { $0.memberId == id }.sorted { $0.updatedAt > $1.updatedAt }
        prayers = (snapshot?.prayers ?? []).filter { $0.memberId == id }.sorted { $0.createdAt > $1.createdAt }
        othersGroupPrayers = (snapshot?.groupPrayers ?? []).filter { $0.memberId != id }
        pendingKeys = snapshot?.pendingKeys ?? []
        rebuildGroupPrayers()
        isLoaded = snapshot != nil
        recount()
        repaintHighlights()
    }

    // MARK: - Fetch and merge

    private struct FetchedLibrary: Sendable {
        let highlights: [HighlightRow]
        let bookmarks: [BookmarkRow]
        let notes: [NoteRow]
        let prayers: [PrayerRow]
    }

    private enum FetchOutcome: Sendable {
        case ok(FetchedLibrary)
        case missingTable
        case failed
    }

    private enum WriteOutcome: Sendable { case ok, missingTable, failed }

    /// One sync per member at a time; a second caller waits for the running one.
    private func runSync() async {
        if let running = syncTask, running.epoch == memberEpoch {
            await running.task.value
            return
        }
        let epoch = memberEpoch
        let task = Task { await self.sync() }
        syncTask = (epoch, task)
        await task.value
        if let current = syncTask, current.epoch == epoch, current.task == task { syncTask = nil }
    }

    private func sync() async {
        guard let memberId, let groupId else { return }
        let epoch = memberEpoch
        let backend = self.backend
        // What the snapshot may be older than: rows pending now, and rows changed after this point.
        let pendingAtStart = Set(pendingKeys)
        let startClock = changeClock
        let outcome: FetchOutcome = await withDeadline(VerseTiming.deadline) { [backend] in
            do {
                async let highlights = backend.fetchHighlights(memberId: memberId)
                async let bookmarks = backend.fetchBookmarks(memberId: memberId)
                async let notes = backend.fetchNotes(memberId: memberId)
                async let prayers = backend.fetchPrayers(memberId: memberId, groupId: groupId)
                let fetched = FetchedLibrary(highlights: try await highlights, bookmarks: try await bookmarks,
                                             notes: try await notes, prayers: try await prayers)
                return FetchOutcome.ok(fetched)
            } catch LibraryBackendError.missingTable {
                return FetchOutcome.missingTable
            } catch {
                return FetchOutcome.failed
            }
        } ?? .failed

        guard epoch == memberEpoch else { return }
        guard backend === self.backend else { return }   // switched to the phone meanwhile; that reload wins

        switch outcome {
        case .ok(let fetched):
            merge(fetched, memberId: memberId, groupId: groupId, pendingAtStart: pendingAtStart, since: startClock)
            syncState = backend.isLocal ? .phoneOnly : .live
            isLoaded = true
            await ensureSubscribed()
            resumeTranslationRepairs()
            retryInBackground(adoptingPhoneRowsAgainst: backend.isLocal ? nil : fetched)
        case .missingTable:
            switchToPhone()
        case .failed:
            // Tables present (or unknown) but unreachable: keep showing the cache.
            syncState = backend.isLocal ? .phoneOnly : .offline
            isLoaded = true
            retryInBackground(adoptingPhoneRowsAgainst: nil)
        }
    }

    /// Replays pending rows without holding up the sync (and so refresh and pull-to-refresh): each
    /// write has its own deadline, so several of them in a row could take far longer than one.
    /// After a successful server fetch it first adopts rows left on the phone file (see below).
    private func retryInBackground(adoptingPhoneRowsAgainst server: FetchedLibrary?) {
        let epoch = memberEpoch
        Task {
            guard epoch == memberEpoch else { return }
            if let server { await adoptPhoneRows(server, epoch: epoch) }
            guard epoch == memberEpoch else { return }
            await retryUnsynced()
        }
    }

    /// Server rows replace cached rows, except rows the snapshot may be older than: local wins for a
    /// row that was pending when the fetch started, is pending now, or changed while it was in flight.
    private func merge(_ fetched: FetchedLibrary, memberId: UUID, groupId: UUID,
                       pendingAtStart: Set<String>, since startClock: Int) {
        let local = pendingAtStart
            .union(pendingKeys)
            .union(changedAt.filter { $0.value > startClock }.keys)

        highlights = (fetched.highlights.filter { $0.memberId == memberId && !local.contains(Self.key($0)) }
                      + highlights.filter { local.contains(Self.key($0)) })
            .sorted { $0.updatedAt > $1.updatedAt }
        bookmarks = (fetched.bookmarks.filter { $0.memberId == memberId && !local.contains(Self.key($0)) }
                     + bookmarks.filter { local.contains(Self.key($0)) })
            .sorted { $0.createdAt > $1.createdAt }
        notes = (fetched.notes.filter { $0.memberId == memberId && !local.contains(Self.key($0)) }
                 + notes.filter { local.contains(Self.key($0)) })
            .sorted { $0.updatedAt > $1.updatedAt }

        let serverOwn = fetched.prayers.filter { $0.memberId == memberId }
        confirmedPrayerIds = Set(serverOwn.map(\.id))
            .union(confirmedPrayerIds.filter { local.contains(Self.key(prayerId: $0)) })
        prayers = (serverOwn.filter { !local.contains(Self.key($0)) }
                   + prayers.filter { local.contains(Self.key($0)) })
            .sorted { $0.createdAt > $1.createdAt }
        let serverOthers = fetched.prayers.filter {
            $0.memberId != memberId && $0.visibility == .group && $0.groupId == groupId
        }
        othersGroupPrayers = serverOthers.filter { !local.contains(Self.key($0)) }
            + othersGroupPrayers.filter { local.contains(Self.key($0)) }
        // Only one sync runs per member, so older marks are no longer needed.
        changedAt = changedAt.filter { $0.value > startClock }
        rebuildGroupPrayers()
        recount()
        repaintHighlights()
        saveSnapshot()
    }

    private func rebuildGroupPrayers() {
        let own = prayers.filter { $0.visibility == .group && $0.groupId != nil && $0.groupId == groupId }
        groupPrayers = (own + othersGroupPrayers).sorted { $0.createdAt > $1.createdAt }
    }

    // MARK: - Missing tables

    /// The server has no library tables: keep everything on the phone for the rest of the process,
    /// copy the pending rows into the on-phone file, then load from it.
    private func switchToPhone() {
        guard !backend.isLocal else { return }
        print("[Library] Library tables are not on Supabase yet; keeping the library on this phone.")
        backend = LibraryBackends.local
        syncState = .phoneOnly
        dropSubscription()
        confirmedPrayerIds = []   // nothing is on the phone file until it is written there
        let epoch = memberEpoch
        Task {
            guard epoch == memberEpoch else { return }
            await retryUnsynced()
            guard epoch == memberEpoch else { return }
            syncTask = nil
            await runSync()
        }
    }

    /// Rows written to the phone file while the server had no library tables (`switchToPhone` lasts
    /// only for that process) would otherwise vanish once the tables exist: the server does not hold
    /// them and they are not pending. After the first successful server fetch for a member, each such
    /// row the server lacks is put back and marked pending, so `retryUnsynced` uploads it; its phone
    /// copy is removed when the server confirms. Phone copies of rows the server already holds, or
    /// that this phone changed since, are removed at once (the pending row lives in the cache).
    private func adoptPhoneRows(_ server: FetchedLibrary, epoch: Int) async {
        guard let memberId, let groupId, cacheDirectory != nil,   // the self-test store keeps nothing on disk
              !backend.isLocal, !phoneImportedMembers.contains(memberId) else { return }
        let phone = LibraryBackends.local
        guard phone !== backend else { return }
        let stored: FetchedLibrary? = await withDeadline(VerseTiming.deadline) { [phone] in
            do {
                return FetchedLibrary(highlights: try await phone.fetchHighlights(memberId: memberId),
                                      bookmarks: try await phone.fetchBookmarks(memberId: memberId),
                                      notes: try await phone.fetchNotes(memberId: memberId),
                                      prayers: try await phone.fetchPrayers(memberId: memberId, groupId: groupId))
            } catch {
                return nil
            }
        }
        guard epoch == memberEpoch, !backend.isLocal, let stored else { return }
        phoneImportedMembers.insert(memberId)

        var decided = Set(server.highlights.map { Self.key($0) })   // on the server, or already decided here
        decided.formUnion(server.bookmarks.map { Self.key($0) })
        decided.formUnion(server.notes.map { Self.key($0) })
        decided.formUnion(server.prayers.map { Self.key($0) })
        decided.formUnion(pendingKeys)
        decided.formUnion(writtenKeys)
        var obsolete: [String] = []
        var adopted: [String] = []
        func adopt(_ key: String) -> Bool {   // true: adopt the phone row
            if decided.contains(key) { obsolete.append(key); return false }
            adopted.append(key)
            return true
        }
        for row in stored.highlights where row.memberId == memberId && adopt(Self.key(row)) {
            highlights.removeAll { Self.key($0) == Self.key(row) }
            highlights.append(row)
        }
        for row in stored.bookmarks where row.memberId == memberId && adopt(Self.key(row)) {
            bookmarks.removeAll { Self.key($0) == Self.key(row) }
            bookmarks.append(row)
        }
        for row in stored.notes where row.memberId == memberId && adopt(Self.key(row)) {
            notes.removeAll { $0.id == row.id }
            notes.append(row)
        }
        for row in stored.prayers where row.memberId == memberId && adopt(Self.key(row)) {
            prayers.removeAll { $0.id == row.id }
            prayers.append(row)
        }

        if !adopted.isEmpty {
            highlights.sort { $0.updatedAt > $1.updatedAt }
            bookmarks.sort { $0.createdAt > $1.createdAt }
            notes.sort { $0.updatedAt > $1.updatedAt }
            prayers.sort { $0.createdAt > $1.createdAt }
            for key in adopted {
                pendingKeys.removeAll { $0 == key }
                pendingKeys.append(key)
                phoneImportKeys.insert(key)
                markChanged(key)
            }
            print("[Library] Uploading \(adopted.count) library row(s) kept on this phone before the tables existed.")
            rebuildGroupPrayers()
            recount()
            repaintHighlights()
            saveSnapshot()
        }
        removeFromPhone(obsolete)
    }

    private enum RowRef: Sendable {
        case highlight(versionId: Int, usfm: String)
        case bookmark(versionId: Int, usfm: String)
        case note(UUID)
        case prayer(UUID)

        /// Parses a row key (see the file header).
        init?(key: String) {
            let parts = key.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
            switch parts.first {
            case "h":
                guard parts.count == 3, let versionId = Int(parts[1]) else { return nil }
                self = .highlight(versionId: versionId, usfm: parts[2])
            case "b":
                guard parts.count == 3, let versionId = Int(parts[1]) else { return nil }
                self = .bookmark(versionId: versionId, usfm: parts[2])
            case "n":
                guard parts.count == 2, let id = UUID(uuidString: parts[1]) else { return nil }
                self = .note(id)
            case "p":
                guard parts.count == 2, let id = UUID(uuidString: parts[1]) else { return nil }
                self = .prayer(id)
            default:
                return nil
            }
        }
    }

    /// Deletes these rows from the phone file (best effort, inside the deadline). Never used while the
    /// phone file is the live backend.
    private func removeFromPhone(_ keys: [String]) {
        guard let memberId, !keys.isEmpty else { return }
        let phone = LibraryBackends.local
        guard phone !== backend else { return }
        let refs = keys.compactMap { RowRef(key: $0) }
        guard !refs.isEmpty else { return }
        Task {
            _ = await withDeadline(VerseTiming.deadline) { [phone] in
                for ref in refs {
                    switch ref {
                    case .highlight(let versionId, let usfm):
                        try? await phone.deleteHighlight(memberId: memberId, versionId: versionId, usfm: usfm)
                    case .bookmark(let versionId, let usfm):
                        try? await phone.deleteBookmark(memberId: memberId, versionId: versionId, usfm: usfm)
                    case .note(let id):
                        try? await phone.deleteNote(id: id)
                    case .prayer(let id):
                        try? await phone.deletePrayer(id: id)
                    }
                }
                return true
            }
        }
    }

    // MARK: - Writes

    /// A mutator's common tail: mark the row pending, save the snapshot, send it.
    private func recordWrite(_ key: String) {
        pendingKeys.removeAll { $0 == key }
        pendingKeys.append(key)
        writtenKeys.insert(key)
        markChanged(key)
        saveSnapshot()
        send(key)
    }

    /// Notes that this key's local state changed now, so a fetch already in flight keeps it.
    private func markChanged(_ key: String) {
        changeClock += 1
        changedAt[key] = changeClock
    }

    /// Sends the row's current state. Writes to one key run one after another; when several are
    /// queued, only the newest reaches the backend.
    private func send(_ key: String) {
        let generation = (writeGeneration[key] ?? 0) + 1
        writeGeneration[key] = generation
        inFlightKeys.insert(key)
        recount()
        let previous = writeTasks[key]
        let epoch = memberEpoch
        writeTasks[key] = Task {
            await previous?.value
            await self.deliver(key, generation: generation, epoch: epoch)
        }
    }

    private func deliver(_ key: String, generation: Int, epoch: Int) async {
        guard epoch == memberEpoch, writeGeneration[key] == generation else { return }   // superseded
        guard let operation = operation(for: key) else {
            // Unknown key (for example from an older build): nothing to send.
            finishWrite(key, generation: generation, confirmed: true)
            return
        }
        let backend = self.backend
        let outcome: WriteOutcome = await withDeadline(VerseTiming.deadline) { [backend] in
            do {
                switch operation {
                case .upsertHighlight(let row): try await backend.upsertHighlight(row)
                case .deleteHighlight(let memberId, let versionId, let usfm):
                    try await backend.deleteHighlight(memberId: memberId, versionId: versionId, usfm: usfm)
                case .upsertBookmark(let row): try await backend.upsertBookmark(row)
                case .deleteBookmark(let memberId, let versionId, let usfm):
                    try await backend.deleteBookmark(memberId: memberId, versionId: versionId, usfm: usfm)
                case .upsertNote(let row): try await backend.upsertNote(row)
                case .deleteNote(let id): try await backend.deleteNote(id: id)
                case .insertPrayer(let row): try await backend.insertPrayer(row)
                case .deletePrayer(let id): try await backend.deletePrayer(id: id)
                }
                return WriteOutcome.ok
            } catch LibraryBackendError.missingTable {
                return WriteOutcome.missingTable
            } catch {
                return WriteOutcome.failed
            }
        } ?? .failed

        guard epoch == memberEpoch else { return }
        guard writeGeneration[key] == generation else { return }   // a newer write is queued behind this one

        switch outcome {
        case .ok:
            if case .insertPrayer(let row) = operation {
                confirmedPrayerIds.insert(row.id)
            }
            finishWrite(key, generation: generation, confirmed: true)
            // A row adopted from the phone file is on the server now; drop its phone copy.
            if !backend.isLocal, phoneImportKeys.remove(key) != nil {
                removeFromPhone([key])
            }
        case .missingTable:
            finishWrite(key, generation: generation, confirmed: false)
            if backend === self.backend {
                switchToPhone()        // replays this key and every other pending one
            } else {
                send(key)              // sent to the server before the switch; send it to the phone now
            }
        case .failed:
            finishWrite(key, generation: generation, confirmed: false)
        }
    }

    private func finishWrite(_ key: String, generation: Int, confirmed: Bool) {
        if confirmed { pendingKeys.removeAll { $0 == key } }
        inFlightKeys.remove(key)
        writeTasks[key] = nil
        recount()
        saveSnapshot()
    }

    private enum PendingOperation: Sendable {
        case upsertHighlight(HighlightRow)
        case deleteHighlight(memberId: UUID, versionId: Int, usfm: String)
        case upsertBookmark(BookmarkRow)
        case deleteBookmark(memberId: UUID, versionId: Int, usfm: String)
        case upsertNote(NoteRow)
        case deleteNote(UUID)
        case insertPrayer(PrayerRow)   // an upsert by id
        case deletePrayer(UUID)
    }

    /// What to send for a key, from the current state: the row if it exists, otherwise a delete.
    private func operation(for key: String) -> PendingOperation? {
        guard let memberId else { return nil }
        let parts = key.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
        switch parts.first {
        case "h":
            guard parts.count == 3, let versionId = Int(parts[1]) else { return nil }
            let usfm = parts[2]
            if let row = highlights.first(where: { $0.versionId == versionId && $0.usfm == usfm }) {
                return .upsertHighlight(row)
            }
            return .deleteHighlight(memberId: memberId, versionId: versionId, usfm: usfm)
        case "b":
            guard parts.count == 3, let versionId = Int(parts[1]) else { return nil }
            let usfm = parts[2]
            if let row = bookmarks.first(where: { $0.versionId == versionId && $0.usfm == usfm }) {
                return .upsertBookmark(row)
            }
            return .deleteBookmark(memberId: memberId, versionId: versionId, usfm: usfm)
        case "n":
            guard parts.count == 2, let id = UUID(uuidString: parts[1]) else { return nil }
            if let row = notes.first(where: { $0.id == id }) { return .upsertNote(row) }
            return .deleteNote(id)
        case "p":
            guard parts.count == 2, let id = UUID(uuidString: parts[1]) else { return nil }
            guard let row = prayers.first(where: { $0.id == id }) else { return .deletePrayer(id) }
            // Always the whole row, an idempotent upsert by id. A pending prayer may carry new text or
            // translations as well as `answered`, and which of those changed is not kept across a
            // relaunch, so an answered-only patch could leave the translations off the server.
            return .insertPrayer(row)
        default:
            return nil
        }
    }

    private func recount() {
        unsyncedCount = pendingKeys.filter { !inFlightKeys.contains($0) }.count
    }

    // MARK: - Translation

    private func startTranslation(for id: UUID) {
        guard translationTasks[id] == nil else { return }
        let epoch = memberEpoch
        translationTasks[id] = Task { [weak self] in
            await self?.runTranslation(id, epoch: epoch)
        }
    }

    /// Tries at once, then on the repair schedule, until the prayer carries every translation.
    private func runTranslation(_ id: UUID, epoch: Int) async {
        var delays = Self.repairDelays[...]
        while true {
            if Task.isCancelled || epoch != memberEpoch { break }
            if await attemptTranslation(id, epoch: epoch) { break }
            guard let delay = delays.popFirst() else { break }
            try? await Task.sleep(for: .seconds(delay))
        }
        if epoch == memberEpoch, !Task.isCancelled { translationTasks[id] = nil }
    }

    /// Refresh restarts translation for own group prayers still missing one. The group's languages
    /// are the ones recorded when the prayer was written (kept on disk, so this works after a relaunch).
    private func resumeTranslationRepairs() {
        for (id, targets) in translationTargets where translationTasks[id] == nil {
            guard let row = prayers.first(where: { $0.id == id }), row.visibility == .group else { continue }
            let missing = targets.subtracting([row.lang]).contains { (row.translations[$0.rawValue] ?? "").isEmpty }
            if missing { startTranslation(for: id) }
        }
    }

    /// True when there is nothing left to do for this prayer.
    private func attemptTranslation(_ id: UUID, epoch: Int) async -> Bool {
        guard epoch == memberEpoch else { return true }
        guard let row = prayers.first(where: { $0.id == id }),
              row.visibility == .group,                      // private prayers are never translated
              let targets = translationTargets[id] else {
            dropTranslationTarget(id)
            return true
        }
        let wanted = targets.subtracting([row.lang])
        let missing = wanted.contains { (row.translations[$0.rawValue] ?? "").isEmpty }
        guard missing else {
            dropTranslationTarget(id)
            return true
        }

        let text = row.text
        let lang = row.lang
        let result = await withDeadline(VerseTiming.deadline) {
            await TranslationService.translate(text, from: lang, to: wanted)
        }
        // nil, [:] and empty strings count as failed (2.3); an empty string never overwrites a translation.
        let arrived = (result ?? [:]).filter { !$0.value.isEmpty }
        guard epoch == memberEpoch, !arrived.isEmpty,
              let index = prayers.firstIndex(where: { $0.id == id }) else { return false }
        prayers[index].translations.merge(arrived) { _, new in new }
        // A partial result stores what arrived and keeps the repair going for the rest.
        let complete = !wanted.contains { (prayers[index].translations[$0.rawValue] ?? "").isEmpty }
        rebuildGroupPrayers()
        saveSnapshot()
        if complete { dropTranslationTarget(id) }
        await storeTranslations(id, epoch: epoch)
        return complete
    }

    /// Forgets a prayer's translation targets once nothing is left to translate.
    private func dropTranslationTarget(_ id: UUID) {
        guard translationTargets.removeValue(forKey: id) != nil else { return }
        saveTranslationTargets()
    }

    /// Writes the prayer's translations with `updatePrayerTranslations`. A prayer the backend does not
    /// hold yet, or a failed patch, goes out as a full row through the pending write instead.
    private func storeTranslations(_ id: UUID, epoch: Int) async {
        guard epoch == memberEpoch, let row = prayers.first(where: { $0.id == id }) else { return }
        let key = Self.key(prayerId: id)
        guard confirmedPrayerIds.contains(id), !pendingKeys.contains(key) else {
            recordWrite(key)   // the pending write always carries the whole row
            return
        }
        let translations = row.translations
        let backend = self.backend
        let outcome: WriteOutcome = await withDeadline(VerseTiming.deadline) { [backend] in
            do {
                try await backend.updatePrayerTranslations(id: id, translations: translations)
                return WriteOutcome.ok
            } catch LibraryBackendError.missingTable {
                return WriteOutcome.missingTable
            } catch {
                return WriteOutcome.failed
            }
        } ?? .failed
        guard epoch == memberEpoch else { return }
        switch outcome {
        case .ok:
            break
        case .missingTable, .failed:
            recordWrite(key)   // a missing table is handled by the write path (switch to the phone)
        }
    }

    // MARK: - Realtime

    private func ensureSubscribed() async {
        guard subscription == nil, !isSubscribing, !backend.isLocal,
              let memberId, let groupId else { return }
        isSubscribing = true
        defer { isSubscribing = false }
        let epoch = memberEpoch
        let token = UUID()
        subscriptionToken = token
        let backend = self.backend
        let onEvent: @Sendable (LibraryEvent) -> Void = { [weak self] event in
            Task { @MainActor in self?.apply(event, token: token) }
        }
        // The token guard stops a stale channel's callbacks from touching a newer subscription.
        // refresh() is safe to call while a sync is running: runSync() coalesces them.
        let onRejoined: @Sendable () -> Void = { [weak self] in
            Task { @MainActor in
                guard let self, self.subscriptionToken == token else { return }
                await self.refresh()   // changes made while the channel was down were missed
            }
        }
        let onLost: @Sendable () -> Void = { [weak self] in
            Task { @MainActor in
                guard let self, self.subscriptionToken == token else { return }
                self.subscription = nil   // the backend already removed the channel
                self.subscriptionToken = nil
                await self.refresh()      // refetch and rejoin now, not at the next foreground refresh
            }
        }
        let joined = await withDeadline(VerseTiming.deadline) { [backend] in
            await backend.subscribe(memberId: memberId, groupId: groupId, onEvent: onEvent,
                                    onRejoined: onRejoined, onLost: onLost)
        }
        guard epoch == memberEpoch, backend === self.backend, subscriptionToken == token else {
            joined?.cancel()
            return
        }
        if let joined {
            subscription = joined
        } else {
            subscriptionToken = nil   // the next refresh tries again
        }
    }

    private func dropSubscription() {
        subscription?.cancel()
        subscription = nil
        subscriptionToken = nil
    }

    private func apply(_ event: LibraryEvent, token: UUID) {
        guard token == subscriptionToken, let memberId else { return }
        switch event {
        case .highlightUpserted(let row):
            guard row.memberId == memberId, !pendingKeys.contains(Self.key(row)) else { return }
            markChanged(Self.key(row))
            highlights.removeAll { $0.versionId == row.versionId && $0.usfm == row.usfm }
            highlights.insert(row, at: 0)
            highlights.sort { $0.updatedAt > $1.updatedAt }
            repaintHighlights()
        case .highlightDeleted(let member, let versionId, let usfm):
            guard member == memberId,
                  !pendingKeys.contains(Self.key(highlightVersionId: versionId, usfm: usfm)) else { return }
            markChanged(Self.key(highlightVersionId: versionId, usfm: usfm))
            let before = highlights.count
            highlights.removeAll { $0.versionId == versionId && $0.usfm == usfm }
            guard highlights.count != before else { return }
            repaintHighlights()
        case .prayerUpserted(let row):
            markChanged(Self.key(row))   // pending own rows return below; their local state wins anyway
            if row.memberId == memberId {
                guard !pendingKeys.contains(Self.key(row)) else { return }   // local wins until confirmed
                confirmedPrayerIds.insert(row.id)
                prayers.removeAll { $0.id == row.id }
                prayers.append(row)
                prayers.sort { $0.createdAt > $1.createdAt }
            } else {
                othersGroupPrayers.removeAll { $0.id == row.id }
                // Someone else's prayer is shown only while it is shared with this group.
                if row.visibility == .group, row.groupId == groupId {
                    othersGroupPrayers.append(row)
                }
            }
            rebuildGroupPrayers()
        case .prayerDeleted(let id):
            if prayers.contains(where: { $0.id == id }) {
                guard !pendingKeys.contains(Self.key(prayerId: id)) else { return }
                prayers.removeAll { $0.id == id }
            }
            markChanged(Self.key(prayerId: id))
            confirmedPrayerIds.remove(id)
            othersGroupPrayers.removeAll { $0.id == id }
            rebuildGroupPrayers()
        }
        saveSnapshot()
    }

    // MARK: - Cache on disk

    static var defaultCacheDirectory: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Valley", isDirectory: true)
    }

    private func cacheURL(for memberId: UUID) -> URL? {
        cacheDirectory?.appendingPathComponent("library-cache-\(memberId.uuidString.lowercased()).json",
                                               isDirectory: false)
    }

    private func saveSnapshot() {
        guard let memberId, let url = cacheURL(for: memberId) else { return }
        let snapshot = LibrarySnapshot(highlights: highlights, bookmarks: bookmarks, notes: notes,
                                       prayers: prayers, groupPrayers: groupPrayers, pendingKeys: pendingKeys)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        // Serial queue: writes land in order, and a later load waits for them.
        Self.cacheQueue.async {
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                        withIntermediateDirectories: true)
                try data.write(to: url, options: .atomic)
            } catch {
                print("[Library] Could not save the library cache: \(error.localizedDescription)")
            }
        }
    }

    /// A missing or unreadable cache is nil (the fetch fills the lists).
    private func loadSnapshot(for memberId: UUID) -> LibrarySnapshot? {
        guard let url = cacheURL(for: memberId) else { return nil }
        let data: Data? = Self.cacheQueue.sync { try? Data(contentsOf: url) }
        guard let data else { return nil }
        return try? JSONDecoder().decode(LibrarySnapshot.self, from: data)
    }

    private func translationTargetsURL(for memberId: UUID) -> URL? {
        cacheDirectory?.appendingPathComponent("library-translate-\(memberId.uuidString.lowercased()).json",
                                               isDirectory: false)
    }

    /// Saves each own group prayer's target languages (prayer id -> AppLang raw values).
    private func saveTranslationTargets() {
        guard let memberId, let url = translationTargetsURL(for: memberId) else { return }
        var stored: [String: [String]] = [:]
        for (id, langs) in translationTargets { stored[id.uuidString] = langs.map(\.rawValue).sorted() }
        guard let data = try? JSONEncoder().encode(stored) else { return }
        Self.cacheQueue.async {
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                        withIntermediateDirectories: true)
                try data.write(to: url, options: .atomic)
            } catch {
                print("[Library] Could not save the translation repairs: \(error.localizedDescription)")
            }
        }
    }

    /// A missing or unreadable file is no targets; unknown ids or languages are skipped.
    private func loadTranslationTargets(for memberId: UUID) -> [UUID: Set<AppLang>] {
        guard let url = translationTargetsURL(for: memberId) else { return [:] }
        let data: Data? = Self.cacheQueue.sync { try? Data(contentsOf: url) }
        guard let data, let stored = try? JSONDecoder().decode([String: [String]].self, from: data) else { return [:] }
        var targets: [UUID: Set<AppLang>] = [:]
        for (key, raws) in stored {
            guard let id = UUID(uuidString: key) else { continue }
            let langs = Set(raws.compactMap { AppLang(rawValue: $0) })
            if !langs.isEmpty { targets[id] = langs }
        }
        return targets
    }

    private func logNotStarted() {
        print("[Library] Ignored a library change made before start(memberId:groupId:).")
    }

    // MARK: - Self-test (DEBUG)

    #if DEBUG
    private static var didSelfTest = false

    private static func runSelfTestsOnce() {
        guard !didSelfTest else { return }
        didSelfTest = true
        // Records failures and prints them; never traps, so a stale check can't crash the demo phone.
        var check = SelfCheck()
        ActivitySummary.selfTest(into: &check)
        check.report("ActivitySummary")
        Task { await LibraryStore.selfTest() }
    }

    /// Runs the store against an in-memory fake: save toggled twice, a highlight set and removed,
    /// and a private prayer that must never be translated. Prints the result; never crashes.
    static func selfTest() async {
        let fake = SelfTestBackend()
        let store = LibraryStore(backend: fake, cacheDirectory: nil, paintsHighlights: false)
        let member = UUID()
        let group = UUID()
        var failures: [String] = []
        func check(_ condition: Bool, _ label: String) { if !condition { failures.append(label) } }

        await store.start(memberId: member, groupId: group)
        check(store.isLoaded, "loaded after start")
        check(store.syncState == .live, "live after a successful fetch")

        let ref = PassageRef(bookId: "ROM", chapter: 8, verse: 28)
        let version = BibleService.defaultVersionId

        store.toggleSaved(ref, versionId: version)
        check(store.isSaved(ref, versionId: version), "saved after the first toggle")
        store.toggleSaved(ref, versionId: version)
        check(!store.isSaved(ref, versionId: version), "not saved after the second toggle")

        store.setHighlight(ref, versionId: version, color: .yellow)
        check(store.highlightColor(for: ref, versionId: version) == .yellow, "highlight set")
        store.setHighlight(ref, versionId: version, color: nil)
        check(store.highlightColor(for: ref, versionId: version) == nil, "highlight removed")

        store.addPrayer(text: "Please pray for my family", lang: .en, verseRef: ref, visibility: .private,
                        groupLanguages: [.en, .zhHans])
        let prayer = store.prayers.first
        check(prayer?.visibility == .private, "prayer is private")
        check(prayer?.groupId == nil, "private prayer has no group")
        check(prayer?.translations.isEmpty == true, "private prayer has no translations")
        check(store.translationTasks.isEmpty, "no translation started for a private prayer")
        if let prayer {
            check(!store.isAwaitingTranslation(prayer, groupLanguages: [.en, .zhHans]), "private prayer is not awaiting translation")
        }

        await store.waitForWrites()
        let calls = await fake.recordedCalls()
        let state = await fake.counts()
        check(!calls.contains("updatePrayerTranslations"), "no translation write for a private prayer")
        check(store.prayers.first?.translations.isEmpty == true, "private prayer translations still empty")
        check(store.unsyncedCount == 0, "every write confirmed")
        check(state.bookmarks == 0, "server holds no bookmark after two toggles")
        check(state.highlights == 0, "server holds no highlight after set and remove")
        check(state.prayers == 1, "server holds the prayer")

        if failures.isEmpty {
            print("[LibrarySelfTest] LibraryStore.selfTest passed")
        } else {
            print("[LibrarySelfTest] LibraryStore.selfTest FAILED: \(failures.joined(separator: "; "))")
        }
    }

    /// Waits until no write is queued or on the wire.
    private func waitForWrites() async {
        var rounds = 0
        while !writeTasks.isEmpty, rounds < 50 {
            for task in Array(writeTasks.values) { await task.value }
            rounds += 1
        }
    }
    #endif
}

#if DEBUG
/// In-memory backend for `LibraryStore.selfTest()`. Immutable apart from its actor, so it is
/// Sendable without `@unchecked`.
private final class SelfTestBackend: LibraryBackend {
    private actor Tables {
        var calls: [String] = []
        var highlights: [String: HighlightRow] = [:]
        var bookmarks: [String: BookmarkRow] = [:]
        var notes: [UUID: NoteRow] = [:]
        var prayers: [UUID: PrayerRow] = [:]

        func record(_ call: String) { calls.append(call) }
        func setHighlight(_ key: String, _ row: HighlightRow?) { highlights[key] = row }
        func setBookmark(_ key: String, _ row: BookmarkRow?) { bookmarks[key] = row }
        func setNote(_ id: UUID, _ row: NoteRow?) { notes[id] = row }
        func setPrayer(_ id: UUID, _ row: PrayerRow?) { prayers[id] = row }
        func updatePrayer(_ id: UUID, _ change: @Sendable (inout PrayerRow) -> Void) {
            if var row = prayers[id] { change(&row); prayers[id] = row }
        }
        func allHighlights(_ member: UUID) -> [HighlightRow] { highlights.values.filter { $0.memberId == member } }
        func allBookmarks(_ member: UUID) -> [BookmarkRow] { bookmarks.values.filter { $0.memberId == member } }
        func allNotes(_ member: UUID) -> [NoteRow] { notes.values.filter { $0.memberId == member } }
        func allPrayers(_ member: UUID, _ group: UUID) -> [PrayerRow] {
            prayers.values.filter { $0.memberId == member || ($0.visibility == .group && $0.groupId == group) }
        }
        func counts() -> (highlights: Int, bookmarks: Int, notes: Int, prayers: Int) {
            (highlights.count, bookmarks.count, notes.count, prayers.count)
        }
    }

    private let tables = Tables()
    var isLocal: Bool { false }

    func recordedCalls() async -> [String] { await tables.calls }
    func counts() async -> (highlights: Int, bookmarks: Int, notes: Int, prayers: Int) { await tables.counts() }

    private static func verseKey(_ member: UUID, _ versionId: Int, _ usfm: String) -> String { "\(member)|\(versionId)|\(usfm)" }

    func fetchHighlights(memberId: UUID) async throws -> [HighlightRow] {
        await tables.record("fetchHighlights"); return await tables.allHighlights(memberId)
    }
    func upsertHighlight(_ row: HighlightRow) async throws {
        await tables.record("upsertHighlight")
        await tables.setHighlight(Self.verseKey(row.memberId, row.versionId, row.usfm), row)
    }
    func deleteHighlight(memberId: UUID, versionId: Int, usfm: String) async throws {
        await tables.record("deleteHighlight")
        await tables.setHighlight(Self.verseKey(memberId, versionId, usfm), nil)
    }
    func fetchBookmarks(memberId: UUID) async throws -> [BookmarkRow] {
        await tables.record("fetchBookmarks"); return await tables.allBookmarks(memberId)
    }
    func upsertBookmark(_ row: BookmarkRow) async throws {
        await tables.record("upsertBookmark")
        await tables.setBookmark(Self.verseKey(row.memberId, row.versionId, row.usfm), row)
    }
    func deleteBookmark(memberId: UUID, versionId: Int, usfm: String) async throws {
        await tables.record("deleteBookmark")
        await tables.setBookmark(Self.verseKey(memberId, versionId, usfm), nil)
    }
    func fetchNotes(memberId: UUID) async throws -> [NoteRow] {
        await tables.record("fetchNotes"); return await tables.allNotes(memberId)
    }
    func upsertNote(_ row: NoteRow) async throws {
        await tables.record("upsertNote"); await tables.setNote(row.id, row)
    }
    func deleteNote(id: UUID) async throws {
        await tables.record("deleteNote"); await tables.setNote(id, nil)
    }
    func fetchPrayers(memberId: UUID, groupId: UUID) async throws -> [PrayerRow] {
        await tables.record("fetchPrayers"); return await tables.allPrayers(memberId, groupId)
    }
    func insertPrayer(_ row: PrayerRow) async throws {
        await tables.record("insertPrayer"); await tables.setPrayer(row.id, row)
    }
    func updatePrayer(id: UUID, answered: Bool) async throws {
        await tables.record("updatePrayer"); await tables.updatePrayer(id) { $0.answered = answered }
    }
    func updatePrayerTranslations(id: UUID, translations: [String: String]) async throws {
        await tables.record("updatePrayerTranslations"); await tables.updatePrayer(id) { $0.translations = translations }
    }
    func deletePrayer(id: UUID) async throws {
        await tables.record("deletePrayer"); await tables.setPrayer(id, nil)
    }
    func subscribe(memberId: UUID, groupId: UUID,
                   onEvent: @escaping @Sendable (LibraryEvent) -> Void) async -> GroupSubscription? {
        await tables.record("subscribe"); return nil
    }
}
#endif
