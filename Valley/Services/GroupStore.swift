import Foundation
import Observation

// OWNER: Kynaston (Lanes B + D).
// Main-actor state for one group doing one canonical plan together.
// PlanDayView and GroupFeedView share a single instance via `.environment(...)`.

@MainActor
@Observable final class GroupStore {
    let groupId: UUID
    /// The plan the group is reading now. Change it with `selectPlan(_:)`.
    private(set) var plan: CanonicalPlan
    private let backend: any GroupBackend

    private(set) var members: [GroupMember] = []
    private(set) var progress: [MemberProgress] = []
    private(set) var comments: [GroupComment] = []
    private(set) var lastError: String?
    /// Most recent check-in by someone else, for the "Ah Ma finished Day 1" caption.
    private(set) var latestCheckIn: MemberProgress?

    var currentDay = 1
    var isLive: Bool { backend.isLive }

    @ObservationIgnored private var subscription: GroupSubscription?
    @ObservationIgnored private var currentMemberId: UUID?

    init(groupId: UUID = SeedIDs.group,
         plan: CanonicalPlan? = nil,
         backend: any GroupBackend = GroupBackends.current) {
        self.groupId = groupId
        self.plan = plan ?? PlanCatalog.plan(id: UserDefaults.standard.string(forKey: Self.selectedPlanKey))
        self.backend = backend
    }

    private static let selectedPlanKey = "bridgeword.selectedPlanId"

    /// Switch the plan the group reads. Progress and comments are kept per plan.
    func selectPlan(_ newPlan: CanonicalPlan) {
        guard newPlan.id != plan.id else { return }
        plan = newPlan
        currentDay = 1
        latestCheckIn = nil
        UserDefaults.standard.set(newPlan.id, forKey: Self.selectedPlanKey)
    }


    // MARK: Derived

    /// True if anyone in the group reads in more than one language, or members differ.
    /// When false, the UI hides every language tag.
    var isGroupMultilingual: Bool {
        Set(members.flatMap(\.languages)).count > 1
    }

    /// Every language someone in the group reads in — the translation targets.
    var groupLanguages: Set<AppLang> {
        Set(members.flatMap(\.languages))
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
        comments.filter { $0.planId == plan.id && $0.day == day }.sorted { $0.createdAt < $1.createdAt }
    }

    // MARK: Lifecycle

    /// Loads everything and opens the realtime channel. Safe to call repeatedly.
    func start(currentMemberId: UUID) async {
        self.currentMemberId = currentMemberId
        await refresh()
        guard subscription == nil else { return }
        subscription = backend.subscribeToGroup(
            groupId: groupId,
            onProgress: { [weak self] row in
                Task { @MainActor in self?.apply(progress: row, fromRealtime: true) }
            },
            onComment: { [weak self] comment in
                Task { @MainActor in self?.apply(comment: comment) }
            }
        )
    }

    func setCurrentMember(_ id: UUID) {
        currentMemberId = id
        latestCheckIn = nil
    }

    func stop() {
        subscription?.cancel()
        subscription = nil
    }

    func refresh() async {
        do {
            let backend = self.backend
            let groupId = self.groupId
            members = try await backend.fetchMembers(groupId: groupId)
            let memberIds = members.map(\.id)
            async let fetchedProgress = backend.fetchProgress(memberIds: memberIds)
            async let fetchedComments = backend.fetchComments(groupId: groupId)
            progress = try await fetchedProgress
            comments = try await fetchedComments
            lastError = nil
        } catch {
            lastError = error.localizedDescription
            print("[BridgeWord] refresh failed: \(error)")
        }
    }

    // MARK: Actions

    func markDayComplete(memberId: UUID, day: Int, readLang: AppLang) async {
        // Optimistic: show the checkmark immediately.
        let planId = plan.id
        let optimistic = MemberProgress(memberId: memberId, planId: planId, day: day, completedAt: .now, readLang: readLang)
        apply(progress: optimistic, fromRealtime: false)
        do {
            _ = try await backend.markDayComplete(memberId: memberId, planId: planId, day: day, readLang: readLang)
        } catch {
            progress.removeAll { $0.memberId == memberId && $0.planId == planId && $0.day == day }
            lastError = error.localizedDescription
        }
    }

    /// Optimistic insert → translate for everyone else's languages → persist with translations.
    func postComment(text: String, verseRef: String?, authorId: UUID, lang: AppLang, day: Int) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        var comment = GroupComment(groupId: groupId, planId: plan.id, day: day, verseRef: verseRef,
                                   authorId: authorId, lang: lang, text: trimmed)
        comments.append(comment)

        comment.translations = await TranslationService.translate(
            trimmed, from: lang, to: groupLanguages, backend: backend
        )
        replace(comment)

        do {
            try await backend.insertComment(comment)
        } catch {
            comments.removeAll { $0.id == comment.id }
            lastError = error.localizedDescription
        }
    }

    // MARK: Merge helpers

    private func apply(progress row: MemberProgress, fromRealtime: Bool) {
        guard members.isEmpty || members.contains(where: { $0.id == row.memberId }) else { return }
        let isNew = !progress.contains { $0.memberId == row.memberId && $0.planId == row.planId && $0.day == row.day }
        progress.removeAll { $0.memberId == row.memberId && $0.planId == row.planId && $0.day == row.day }
        progress.append(row)
        if fromRealtime, isNew, row.memberId != currentMemberId, row.planId == plan.id {
            latestCheckIn = row
        }
    }

    private func apply(comment: GroupComment) {
        // Our own optimistic insert echoes back via realtime — keep one copy.
        if comments.contains(where: { $0.id == comment.id }) {
            replace(comment)
        } else {
            comments.append(comment)
        }
    }

    private func replace(_ comment: GroupComment) {
        if let index = comments.firstIndex(where: { $0.id == comment.id }) {
            comments[index] = comment
        }
    }
}
