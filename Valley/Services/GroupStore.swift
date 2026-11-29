import Foundation
import Observation

// OWNER: Kynaston (Lanes B + D).
// Main-actor state for the open group doing one canonical plan together, plus the list of
// groups the reader belongs to (switch with `openGroup(_:)`, start one with `createGroup`).
// PlanDayView and GroupFeedView share a single instance via `.environment(...)`.

@MainActor
@Observable final class GroupStore {
    /// The open group. Change it with `openGroup(_:)`.
    private(set) var groupId: UUID
    /// Every group the current member is in, oldest first (`loadGroups()`).
    private(set) var groups: [GroupSummary] = []
    /// Everyone the current member can invite to a new group.
    private(set) var friends: [Friend] = []
    /// The plan the group is reading now. Change it with `selectPlan(_:)`.
    private(set) var plan: CanonicalPlan
    private let backend: any GroupBackend

    private(set) var members: [GroupMember] = []
    private(set) var progress: [MemberProgress] = []
    private(set) var comments: [GroupComment] = []
    /// Shown as a banner with a Retry button (GroupStatusBanner). Cleared once a refresh succeeds
    /// and no failed write is left for Retry to re-send.
    private(set) var lastError: String?
    /// Most recent check-in by someone else, for the "Ah Ma finished Day 1" caption.
    private(set) var latestCheckIn: MemberProgress?
    /// Comments whose insert failed. They stay in the feed with "Not sent · Tap to retry".
    private(set) var failedCommentIds: Set<UUID> = []

    var currentDay = 1
    var isLive: Bool { backend.isLive }

    @ObservationIgnored private var subscription: GroupSubscription?
    @ObservationIgnored private var subscriptionGeneration = 0
    @ObservationIgnored private var resubscribeTask: Task<Void, Never>?
    @ObservationIgnored private var currentMemberId: UUID?
    @ObservationIgnored private var isStarted = false
    /// True once the first fetch has succeeded. Observed, so the feed can tell "still loading"
    /// apart from "no reflections yet".
    private(set) var hasLoaded = false
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    /// Realtime events that arrive while a fetch is in flight; replayed over the snapshot.
    @ObservationIgnored private var eventsDuringRefresh: [GroupEvent]?
    /// Optimistic writes not yet confirmed by the backend; a refresh must not drop them.
    @ObservationIgnored private var pendingCommentIds: Set<UUID> = []
    @ObservationIgnored private var pendingProgressKeys: Set<String> = []
    /// A refresh was asked for while one was in flight; run one more once it finishes.
    @ObservationIgnored private var refreshAgain = false
    /// Pending writes the server has already shown back to us (realtime echo or a snapshot).
    /// If the request then reports an error, only its response was lost: the write landed.
    @ObservationIgnored private var echoedCommentIds: Set<UUID> = []
    @ObservationIgnored private var echoedProgressKeys: Set<String> = []
    /// What Retry has to redo. `lastError` stays until all of it is clear.
    @ObservationIgnored private var lastRefreshFailed = false
    @ObservationIgnored private var failedCheckIns: [String: MemberProgress] = [:]
    /// Comments sent without some translations, being filled in later (the first attempt right
    /// after posting, then the backed-off repair schedule). Observed, because
    /// `isAwaitingTranslation` reads it and the "Translation on its way" caption must go away
    /// when a repair gives up.
    private var translationRepairs: [UUID: Task<Void, Never>] = [:]

    /// Insert-first: a reflection is stored (and so reaches every phone) before it is translated,
    /// and its translations are patched in afterwards. The send-and-wait fallback is flipping this
    /// to `false`: translate first (bounded by `VerseTiming.deadline`), then insert.
    static let sendsBeforeTranslating = true

    init(groupId: UUID? = nil,
         plan: CanonicalPlan? = nil,
         backend: any GroupBackend = GroupBackends.current) {
        let defaults = UserDefaults.standard
        let savedGroup = defaults.string(forKey: Self.selectedGroupKey).flatMap(UUID.init(uuidString:))
        let openGroup = groupId ?? savedGroup ?? SeedIDs.group
        self.groupId = openGroup
        self.plan = plan ?? PlanCatalog.plan(id: defaults.string(forKey: Self.planKey(for: openGroup))
                                                ?? defaults.string(forKey: Self.selectedPlanKey))
        self.backend = backend
    }

    private static let selectedPlanKey = "bridgeword.selectedPlanId"
    private static let selectedGroupKey = "bridgeword.selectedGroupId"
    /// Each group remembers the plan it was last reading.
    private static func planKey(for groupId: UUID) -> String { "bridgeword.selectedPlanId.\(groupId.uuidString)" }

    /// Switch the plan the group reads. Progress and comments are kept per plan.
    func selectPlan(_ newPlan: CanonicalPlan) {
        guard newPlan.id != plan.id else { return }
        plan = newPlan
        currentDay = 1
        latestCheckIn = nil
        UserDefaults.standard.set(newPlan.id, forKey: Self.selectedPlanKey)
        UserDefaults.standard.set(newPlan.id, forKey: Self.planKey(for: groupId))
    }

    // MARK: Groups

    /// The open group's row, once `loadGroups()` has run.
    var currentGroup: GroupSummary? { groups.first { $0.id == groupId } }

    /// The open group's name ("Tan Family Cell Group"); empty until the group list has loaded.
    var groupName: String {
        currentGroup?.name ?? (groupId == SeedIDs.group ? SeedPlanData.demoGroup.name : "")
    }

    /// Re-reads the current member's groups and the people they can invite. If the member isn't
    /// in the open group (another persona was picked), opens the first group they are in.
    func loadGroups() async {
        guard let me = currentMemberId else { return }
        let backend = self.backend
        async let fetchedGroups = withDeadline(VerseTiming.deadline) { [backend] () async -> [GroupSummary]? in
            try? await backend.fetchGroups(memberId: me)
        }
        async let fetchedFriends = withDeadline(VerseTiming.deadline) { [backend] () async -> [Friend]? in
            try? await backend.fetchFriends()
        }
        let (newGroups, newFriends) = await (fetchedGroups, fetchedFriends)
        guard me == currentMemberId else { return }   // the persona changed while we were fetching
        if let newFriends, !newFriends.isEmpty { friends = newFriends }
        guard let newGroups, !newGroups.isEmpty else { return }
        groups = newGroups
        if !newGroups.contains(where: { $0.id == groupId }) {
            let fallback = newGroups.first { $0.id == SeedIDs.group } ?? newGroups[0]
            await openGroup(fallback.id)
        }
    }

    /// Opens another group: its own feed, people, prayers and realtime channel, and the plan it
    /// was last reading. Check-ins belong to the reader, so they carry over.
    func openGroup(_ id: UUID) async {
        guard switchGroup(to: id) else { return }
        await refresh()
    }

    /// Swaps in `id`'s (still empty) state and channel; false if it is already open.
    /// The caller fetches it with `refresh()`.
    private func switchGroup(to id: UUID) -> Bool {
        guard id != groupId else { return false }
        // Leave the old group's channel; a late join or failure from it is ignored (generation).
        resubscribeTask?.cancel()
        resubscribeTask = nil
        subscription?.cancel()
        subscription = nil
        subscriptionGeneration += 1

        groupId = id
        UserDefaults.standard.set(id.uuidString, forKey: Self.selectedGroupKey)
        let defaults = UserDefaults.standard
        let planId = defaults.string(forKey: Self.planKey(for: id)) ?? currentGroup?.canonicalPlanId
        if let planId { selectPlan(PlanCatalog.plan(id: planId)) }

        // Keep only writes still in flight (or failed, for Retry); each carries its own group.
        members = []
        comments = comments.filter { pendingCommentIds.contains($0.id) || failedCommentIds.contains($0.id) }
        progress = progress.filter { pendingProgressKeys.contains(Self.key($0)) }
        latestCheckIn = nil
        hasLoaded = false

        if isStarted { ensureSubscribed() }
        return true
    }

    /// Starts a group reading `plan` with the current member and `friendIds`, then opens it.
    /// `id` should stay the same across retries of one attempt, so a retry can't make two groups.
    /// Returns nil on success, or a message to show in the sheet.
    func createGroup(id: UUID = UUID(), name: String, plan: CanonicalPlan, friendIds: [UUID]) async -> String? {
        guard let me = currentMemberId else { return GroupBackendError.message(for: URLError(.userAuthenticationRequired)) }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var memberIds = [me]
        for friend in friendIds where !memberIds.contains(friend) { memberIds.append(friend) }
        let summary = GroupSummary(id: id, name: trimmed, canonicalPlanId: plan.id, createdBy: me,
                                   memberCount: memberIds.count)
        let backend = self.backend
        let outcome: Result<Bool, any Error> = await withDeadline(VerseTiming.deadline) { [backend] in
            do {
                try await backend.createGroup(summary, memberIds: memberIds)
                return Result<Bool, any Error>.success(true)
            } catch {
                return Result<Bool, any Error>.failure(error)
            }
        } ?? .failure(URLError(.timedOut))

        switch outcome {
        case .success:
            if let index = groups.firstIndex(where: { $0.id == summary.id }) {
                groups[index] = summary
            } else {
                groups.append(summary)
            }
            UserDefaults.standard.set(plan.id, forKey: Self.planKey(for: summary.id))
            // Open it now and fetch in the background, so the sheet closes as soon as the
            // group exists; the feed shows its loading state until the fetch lands.
            if switchGroup(to: summary.id) { Task { await refresh() } }
            return nil
        case .failure(let error):
            print("[BridgeWord] create group failed: \(error)")
            return GroupBackendError.message(for: error)
        }
    }


    // MARK: Derived

    /// True if anyone in the group reads in more than one language, or members differ.
    /// When false, the UI hides every language tag.
    var isGroupMultilingual: Bool {
        Set(members.flatMap(\.languages)).count > 1
    }

    /// Every language someone in the group reads in — the translation targets.
    /// Falls back to the seeded demo members so a failed member fetch doesn't switch translation off.
    var groupLanguages: Set<AppLang> {
        let source = members.isEmpty ? SeedPlanData.demoMembers : members
        return Set(source.flatMap(\.languages))
    }

    func member(_ id: UUID) -> GroupMember? {
        members.first { $0.id == id }
    }

    func progress(for memberId: UUID, day: Int) -> MemberProgress? {
        progress.first { $0.memberId == memberId && $0.planId == plan.id && $0.day == day }
    }

    func isComplete(memberId: UUID, day: Int) -> Bool {
        progress(for: memberId, day: day) != nil
    }

    func comments(forDay day: Int) -> [GroupComment] {
        comments.filter { $0.groupId == groupId && $0.planId == plan.id && $0.day == day }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func isFailed(_ comment: GroupComment) -> Bool {
        failedCommentIds.contains(comment.id)
    }

    /// True while a reflection is still waiting for some group language's translation: the
    /// author's phone is still repairing it, or (on a receiver's phone, which runs no repairs; see
    /// `resumeTranslationRepairs`) it is less than 240 s old, about the repair schedule's length.
    /// Never on the local demo backend: it translates nothing, so no translation is on its way.
    func isAwaitingTranslation(_ c: GroupComment) -> Bool {
        let missing = groupLanguages.filter { $0 != c.lang && c.translations[$0.rawValue] == nil }
        return backend.isLive && isGroupMultilingual && !missing.isEmpty &&
            (translationRepairs[c.id] != nil ||
             (c.authorId != currentMemberId && Date().timeIntervalSince(c.createdAt) < 240))
    }

    // MARK: Lifecycle

    /// Opens the realtime channel, then loads everything. Safe to call repeatedly.
    func start(currentMemberId: UUID) async {
        self.currentMemberId = currentMemberId
        isStarted = true
        // Subscribe first so nothing that happens during the initial fetch is missed.
        ensureSubscribed()
        await refresh()
        await loadGroups()
    }

    func setCurrentMember(_ id: UUID) {
        let changed = currentMemberId != id
        currentMemberId = id
        latestCheckIn = nil
        // Another persona may be in other groups (or not in this one).
        if changed && isStarted { Task { await loadGroups() } }
        // A check-in that failed for another persona isn't this one's to retry.
        let othersFailed = failedCheckIns.filter { $0.value.memberId != id }
        if !othersFailed.isEmpty {
            for key in othersFailed.keys { failedCheckIns[key] = nil }
            clearErrorIfSettled()
        }
    }

    func stop() {
        isStarted = false
        resubscribeTask?.cancel()
        resubscribeTask = nil
        subscription?.cancel()
        subscription = nil
    }

    /// Call when the app returns to the foreground: catches up on anything missed while the
    /// phone was locked or the socket was reconnecting.
    func appBecameActive() async {
        guard isStarted else { return }
        ensureSubscribed()
        await refresh()
        await loadGroups()   // a friend may have added us to a group meanwhile
    }

    /// Re-fetches everything. A call made while a fetch is in flight waits for one more fetch
    /// after it, since the one in flight may have started before whatever prompted the call.
    func refresh() async {
        if let refreshTask {
            refreshAgain = true
            await refreshTask.value
            return
        }
        let task = Task {
            repeat {
                refreshAgain = false
                await performRefresh()
            } while refreshAgain
            refreshTask = nil
        }
        refreshTask = task
        await task.value
    }

    /// The banner's Retry: re-fetch, then re-send any check-in or comment that failed.
    func retryFailed() async {
        await refresh()
        let checkIns = failedCheckIns.values.sorted { ($0.planId, $0.day) < ($1.planId, $1.day) }
        for failed in checkIns {
            await markDayComplete(memberId: failed.memberId, day: failed.day,
                                  readLang: failed.readLang, planId: failed.planId)
        }
        let unsent = comments.filter { failedCommentIds.contains($0.id) }.sorted { $0.createdAt < $1.createdAt }
        for comment in unsent {
            await retryComment(comment.id)
        }
    }

    private func performRefresh() async {
        eventsDuringRefresh = []
        defer { eventsDuringRefresh = nil }
        let backend = self.backend
        let groupId = self.groupId
        // Bounded like every other network wait: a stalled fetch reports a timeout at
        // `VerseTiming.deadline`, so the banner gets its Retry instead of waiting on URLSession.
        let outcome: Result<GroupSnapshot, any Error> = await withDeadline(VerseTiming.deadline) { [backend] in
            do {
                let fetchedMembers = try await backend.fetchMembers(groupId: groupId)
                async let fetchedProgress = backend.fetchProgress(memberIds: fetchedMembers.map(\.id))
                async let fetchedComments = backend.fetchComments(groupId: groupId)
                let (serverProgress, serverComments) = try await (fetchedProgress, fetchedComments)
                return Result<GroupSnapshot, any Error>.success(
                    GroupSnapshot(members: fetchedMembers, progress: serverProgress, comments: serverComments))
            } catch {
                return Result<GroupSnapshot, any Error>.failure(error)
            }
        } ?? .failure(URLError(.timedOut))

        // Another group was opened while this fetch was out: drop it and fetch the new group.
        guard groupId == self.groupId else {
            refreshAgain = true
            return
        }

        switch outcome {
        case .success(let snapshot):
            let fetchedMembers = snapshot.members
            let serverProgress = snapshot.progress
            let serverComments = snapshot.comments

            let previousProgress = progress
            members = fetchedMembers

            // Server snapshot + our optimistic check-ins that are still in flight.
            let serverKeys = Set(serverProgress.map(Self.key))
            echoedProgressKeys.formUnion(pendingProgressKeys.intersection(serverKeys))
            var mergedProgress = serverProgress
            for row in progress where pendingProgressKeys.contains(Self.key(row))
                && !serverKeys.contains(Self.key(row)) {
                mergedProgress.append(row)
            }
            progress = mergedProgress

            // Server snapshot + our comments that are still sending or failed to send.
            let serverIds = Set(serverComments.map(\.id))
            echoedCommentIds.formUnion(pendingCommentIds.intersection(serverIds))
            // Reported an error but reached the server after all; its translations may still be missing.
            let landed = failedCommentIds.intersection(serverIds)
            failedCommentIds.subtract(serverIds)
            let localOnly = comments.filter {
                !serverIds.contains($0.id)
                    && (pendingCommentIds.contains($0.id) || failedCommentIds.contains($0.id))
            }
            comments = serverComments + localOnly

            // Anything that streamed in while we were fetching is newer than the snapshot.
            for event in eventsDuringRefresh ?? [] { apply(event) }

            // Catch-up caption: someone else checked in while we weren't listening.
            if hasLoaded {
                let previousKeys = Set(previousProgress.map(Self.key))
                let newCheckIns = progress.filter { row in
                    row.memberId != currentMemberId && row.planId == plan.id
                        && !previousKeys.contains(Self.key(row))
                }
                if let newest = newCheckIns.max(by: { $0.completedAt < $1.completedAt }) {
                    latestCheckIn = newest
                }
            }
            hasLoaded = true
            // A check-in that reported an error but reached the server needs no retry.
            for key in failedCheckIns.keys where serverKeys.contains(key) { failedCheckIns[key] = nil }
            lastRefreshFailed = false
            clearErrorIfSettled()
            for id in landed { repairTranslationsIfNeeded(of: id) }
            resumeTranslationRepairs()
        case .failure(let error):
            lastRefreshFailed = true
            lastError = GroupBackendError.message(for: error)
            print("[BridgeWord] refresh failed: \(error)")
        }
    }

    /// One fetch's results, carried out of the `withDeadline` closure.
    private struct GroupSnapshot: Sendable {
        let members: [GroupMember]
        let progress: [MemberProgress]
        let comments: [GroupComment]
    }

    // MARK: Realtime

    private func ensureSubscribed() {
        guard subscription == nil else { return }
        resubscribeTask?.cancel()
        resubscribeTask = nil
        subscriptionGeneration += 1
        let generation = subscriptionGeneration
        subscription = backend.subscribeToGroup(
            groupId: groupId,
            onEvent: { [weak self] event in
                Task { @MainActor in self?.receive(event) }
            },
            onSubscribed: { [weak self] in
                Task { @MainActor in self?.subscriptionJoined(generation: generation) }
            },
            onFailure: { [weak self] in
                Task { @MainActor in self?.subscriptionFailed(generation: generation) }
            }
        )
    }

    /// The channel joined, or rejoined after a dropped connection. Nothing sent while it was
    /// down arrives as an event, so catch up with a fresh snapshot.
    private func subscriptionJoined(generation: Int) {
        guard generation == subscriptionGeneration, isStarted else { return }
        Task { await refresh() }
    }

    private func subscriptionFailed(generation: Int) {
        guard generation == subscriptionGeneration else { return }
        subscription = nil
        guard isStarted else { return }
        // The SDK already retried with backoff; try a fresh channel again shortly.
        resubscribeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled else { return }
            self?.ensureSubscribed()
        }
    }

    private func receive(_ event: GroupEvent) {
        eventsDuringRefresh?.append(event)
        apply(event)
    }

    private func apply(_ event: GroupEvent) {
        switch event {
        case .progress(let row):
            apply(progress: row, fromRealtime: true)
        case .progressDeleted(let memberId, let planId, let day):
            let key = Self.key(memberId, planId, day)
            progress.removeAll { Self.key($0) == key }
            if let latest = latestCheckIn, Self.key(latest) == key { latestCheckIn = nil }
        case .comment(let comment):
            apply(comment: comment)
        case .commentDeleted(let id):
            comments.removeAll { $0.id == id }
            if failedCommentIds.remove(id) != nil { clearErrorIfSettled() }
        }
    }

    // MARK: Actions

    /// Optimistic check-in for the current plan (or `planId`). Returns false (and sets `lastError`)
    /// if the backend rejected it; the banner's Retry then sends it again (it's an upsert, so that's safe).
    @discardableResult
    func markDayComplete(memberId: UUID, day: Int, readLang: AppLang, planId: String? = nil) async -> Bool {
        let planId = planId ?? plan.id
        let key = Self.key(memberId, planId, day)
        let optimistic = MemberProgress(memberId: memberId, planId: planId, day: day, completedAt: .now, readLang: readLang)
        pendingProgressKeys.insert(key)
        echoedProgressKeys.remove(key)
        apply(progress: optimistic, fromRealtime: false)
        defer {
            pendingProgressKeys.remove(key)
            echoedProgressKeys.remove(key)
        }
        do {
            _ = try await backend.markDayComplete(memberId: memberId, planId: planId, day: day, readLang: readLang)
        } catch {
            // If the server already showed it back to us, only the response was lost.
            if !echoedProgressKeys.contains(key) {
                progress.removeAll { Self.key($0) == key }
                failedCheckIns[key] = optimistic
                lastError = GroupBackendError.message(for: error)
                return false
            }
        }
        failedCheckIns[key] = nil
        clearErrorIfSettled()
        return true
    }

    /// Optimistic post. With `sendsBeforeTranslating` the comment is inserted as written and
    /// translated for everyone else's languages afterwards, so posting never waits on translation.
    /// On failure the comment stays in the feed, marked as not sent, so nothing typed is lost.
    /// Returns true once the backend has the comment (its translations may still be on the way).
    @discardableResult
    func postComment(text: String, verseRef: String?, authorId: UUID, lang: AppLang, day: Int) async -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        let comment = GroupComment(groupId: groupId, planId: plan.id, day: day, verseRef: verseRef,
                                   authorId: authorId, lang: lang, text: trimmed)
        comments.append(comment)
        return await send(comment)
    }

    /// Re-sends a comment that failed, translating it afterwards (or first, in send-and-wait mode).
    func retryComment(_ id: UUID) async {
        guard failedCommentIds.contains(id),
              let comment = comments.first(where: { $0.id == id }) else { return }
        failedCommentIds.remove(id)
        await send(comment)
    }

    @discardableResult
    private func send(_ original: GroupComment) async -> Bool {
        if Self.sendsBeforeTranslating {
            return await insertThenTranslate(original)
        }
        return await translateThenInsert(original)
    }

    /// Insert-first (`sendsBeforeTranslating == true`).
    private func insertThenTranslate(_ comment: GroupComment) async -> Bool {
        let id = comment.id
        pendingCommentIds.insert(id)
        echoedCommentIds.remove(id)
        defer {
            pendingCommentIds.remove(id)
            echoedCommentIds.remove(id)
        }

        // 1. Store it as composed (usually no translations yet), so every phone sees it now.
        guard await insert(comment) else { return false }

        // 2. It is confirmed. Clear the pending and echoed marks *before* patching:
        //    patchTranslations skips pending ids, so without this nothing would be translated.
        //    (The defer above removes them again; a second remove is harmless.)
        pendingCommentIds.remove(id)
        echoedCommentIds.remove(id)
        clearErrorIfSettled()

        // 3. Translate in the background; a miss falls back to the repair schedule.
        translateAfterPosting(id)
        return true
    }

    /// Send-and-wait (`sendsBeforeTranslating == false`): translate first, bounded by
    /// VerseTiming.deadline, then insert. A miss posts it as written and repairs it later.
    private func translateThenInsert(_ original: GroupComment) async -> Bool {
        var comment = original
        pendingCommentIds.insert(comment.id)
        echoedCommentIds.remove(comment.id)
        defer {
            pendingCommentIds.remove(comment.id)
            echoedCommentIds.remove(comment.id)
        }

        var needsRepair = false
        let missing = missingTranslations(for: comment)
        if !missing.isEmpty {
            if let result = await boundedTranslate(comment.text, from: comment.lang, to: missing) {
                if result.isEmpty {
                    needsRepair = !emptyResultIsFinal(for: comment.text)
                } else {
                    comment.translations.merge(result) { current, _ in current }
                    replace(comment)
                    needsRepair = !missingTranslations(for: comment).isEmpty
                }
            } else {
                needsRepair = true
            }
        }

        guard await insert(comment) else { return false }
        clearErrorIfSettled()
        if needsRepair { repairTranslations(of: comment.id) }
        return true
    }

    /// One insert attempt. False (with the comment marked failed and the banner set) unless the
    /// backend took it, or the server already echoed it back and only the response was lost.
    private func insert(_ comment: GroupComment) async -> Bool {
        do {
            do {
                try await backend.insertComment(comment)
            } catch let error as URLError where error.code == .networkConnectionLost {
                // iOS hands back a pooled connection that died while the app sat idle (-1005).
                // Try once more on a fresh one; the insert is an upsert on id, so it can't duplicate.
                try await backend.insertComment(comment)
            }
        } catch {
            if !echoedCommentIds.contains(comment.id) {
                failedCommentIds.insert(comment.id)
                lastError = GroupBackendError.message(for: error)
                return false
            }
        }
        return true
    }

    /// The first translation attempt right after an insert-first post. It is tracked in
    /// `translationRepairs` (so the author's phone shows the comment as awaiting translation and
    /// no second repair starts); if it does not finish the job, the backed-off schedule takes over.
    private func translateAfterPosting(_ id: UUID) {
        guard translationRepairs[id] == nil else { return }
        translationRepairs[id] = Task { [weak self] in
            guard let store = self else { return }
            let done = await store.patchTranslations(of: id)
            store.translationRepairs[id] = nil
            guard !Task.isCancelled else { return }
            if !done { store.repairTranslations(of: id) }
        }
    }

    /// The only place GroupStore calls TranslationService.translate, always bounded by
    /// VerseTiming.deadline. Nil means a thrown error, the deadline or cancellation (retry).
    /// `[:]` is returned as is; see `emptyResultIsFinal` for when that ends the job.
    private func boundedTranslate(_ text: String, from source: AppLang,
                                  to targets: Set<AppLang>) async -> [String: String]? {
        let backend = self.backend
        let result = await withDeadline(VerseTiming.deadline) {
            await TranslationService.translate(text, from: source, to: targets, backend: backend)
        }
        guard let result else {
            #if DEBUG
            print("[Valley] translate: failed, timed out or cancelled")
            #endif
            return nil
        }
        guard !result.isEmpty else {
            #if DEBUG
            print("[Valley] translate: empty result (empty input / no target / local backend)")
            #endif
            return [:]
        }
        return result
    }

    /// Whether an empty (non-error) translate result means nothing more will come. True for the
    /// local demo backend, which always answers `[:]`, and for blank text, which
    /// TranslationService never sends. Only a live server answering `[:]` for real text is
    /// worth retrying.
    private func emptyResultIsFinal(for text: String) -> Bool {
        !backend.isLive || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func missingTranslations(for comment: GroupComment) -> Set<AppLang> {
        groupLanguages.subtracting([comment.lang]).filter { comment.translations[$0.rawValue] == nil }
    }

    private func repairTranslationsIfNeeded(of id: UUID) {
        guard let comment = comments.first(where: { $0.id == id }),
              !missingTranslations(for: comment).isEmpty else { return }
        repairTranslations(of: id)
    }

    /// A repair gives up after a few minutes and doesn't survive a relaunch, so every successful
    /// refresh picks up the current member's posted comments that still lack a translation.
    private func resumeTranslationRepairs() {
        guard backend.isLive, let me = currentMemberId else { return }
        for comment in comments where comment.authorId == me
            && translationRepairs[comment.id] == nil
            && !failedCommentIds.contains(comment.id) && !pendingCommentIds.contains(comment.id)
            && !missingTranslations(for: comment).isEmpty {
            repairTranslations(of: comment.id)
        }
    }

    /// Retries the translation of a posted comment a few times, backing off, and saves what it
    /// gets to the stored row so everyone's feed picks it up.
    private func repairTranslations(of id: UUID) {
        guard translationRepairs[id] == nil else { return }
        translationRepairs[id] = Task { [weak self] in
            for delay in [3, 10, 30, 60, 120] {
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled, let store = self else { return }
                if await store.patchTranslations(of: id) { break }
            }
            self?.translationRepairs[id] = nil
        }
    }

    /// One translation attempt. True when there's nothing left to do (or nothing it can do).
    /// Saving the translations is an UPDATE of the stored row. SupabaseService already subscribes
    /// the comments channel to UPDATE as well as INSERT and DELETE, so the patched comment
    /// replaces itself on every phone (see `apply(comment:)`); nothing else needs to be sent.
    private func patchTranslations(of id: UUID) async -> Bool {
        guard let comment = comments.first(where: { $0.id == id }),
              !failedCommentIds.contains(id), !pendingCommentIds.contains(id) else { return true }
        let missing = missingTranslations(for: comment)
        guard !missing.isEmpty else { return true }
        // Nil covers a thrown error, the deadline and cancellation: not done.
        guard let result = await boundedTranslate(comment.text, from: comment.lang, to: missing) else {
            return false
        }
        // An empty map is done unless a live server returned nothing for real text.
        guard !result.isEmpty else { return emptyResultIsFinal(for: comment.text) }
        // Deleted while we were translating: nothing left to patch.
        guard var latest = comments.first(where: { $0.id == id }) else { return true }
        latest.translations.merge(result) { current, _ in current }
        do {
            try await backend.updateCommentTranslations(id: id, translations: latest.translations)
        } catch {
            #if DEBUG
            print("[Valley] saving translations for \(id) failed: \(error)")
            #endif
            return false
        }
        if var current = comments.first(where: { $0.id == id }) {
            current.translations.merge(latest.translations) { current, _ in current }
            replace(current)
            return missingTranslations(for: current).isEmpty
        }
        return true
    }

    /// Clears the banner once nothing is left for Retry to do.
    private func clearErrorIfSettled() {
        guard !lastRefreshFailed, failedCommentIds.isEmpty, failedCheckIns.isEmpty else { return }
        lastError = nil
    }

    // MARK: Merge helpers

    private static func key(_ memberId: UUID, _ planId: String, _ day: Int) -> String {
        "\(memberId.uuidString)|\(planId)|\(day)"
    }

    private static func key(_ row: MemberProgress) -> String {
        key(row.memberId, row.planId, row.day)
    }

    private func apply(progress row: MemberProgress, fromRealtime: Bool) {
        guard members.isEmpty || members.contains(where: { $0.id == row.memberId }) else { return }
        let key = Self.key(row)
        let isNew = !progress.contains { Self.key($0) == key }
        progress.removeAll { Self.key($0) == key }
        progress.append(row)
        guard fromRealtime else { return }
        if pendingProgressKeys.contains(key) { echoedProgressKeys.insert(key) }
        // The server has it, so a check-in that reported an error went through after all.
        if failedCheckIns.removeValue(forKey: key) != nil { clearErrorIfSettled() }
        if isNew, row.memberId != currentMemberId, row.planId == plan.id,
           members.contains(where: { $0.id == row.memberId }) {
            latestCheckIn = row
        }
    }

    private func apply(comment: GroupComment) {
        // Our own optimistic insert echoes back via realtime — keep one copy. Translations only
        // ever grow, so keep any we already have: a late INSERT echo (stored before the patch)
        // must not wipe the translations a realtime UPDATE or our own patch already brought in.
        if let existing = comments.first(where: { $0.id == comment.id }) {
            var merged = comment
            merged.translations.merge(existing.translations) { incoming, _ in incoming }
            replace(merged)
        } else {
            comments.append(comment)
        }
        if pendingCommentIds.contains(comment.id) { echoedCommentIds.insert(comment.id) }
        // The server has it, so an insert that reported an error went through after all.
        if failedCommentIds.remove(comment.id) != nil {
            clearErrorIfSettled()
            repairTranslationsIfNeeded(of: comment.id)
        }
    }

    private func replace(_ comment: GroupComment) {
        if let index = comments.firstIndex(where: { $0.id == comment.id }) {
            comments[index] = comment
        }
    }
}
