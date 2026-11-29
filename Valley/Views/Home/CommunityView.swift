import SwiftUI

// Home > Community (PLAN W1-4): group header, progress strip, group prayers, then the live
// feed. Expects AppRouter, LanguageProfileStore and GroupStore in the environment.
//
// The header is GroupFeedView's `header`, so header, prayers and reflections scroll as one
// page above the pinned composer (one ScrollView, nothing overlaps at any text size). The page
// opens at the top. Your own new post scrolls the feed, and so does someone else's while you rest
// at the top or near the newest posts (GroupFeedView.scrollsToLatestOnAppear, FeedPosition).

struct CommunityView: View {
    @Environment(AppRouter.self) private var router
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group

    /// Passage carried in from the verse sheet's Reflect action; GroupFeedView clears it after posting.
    @State private var draftRef: PassageRef?

    private var lang: AppLang { languages.profile.primary }

    var body: some View {
        GroupFeedView(prefilledRef: $draftRef, scrollsToLatestOnAppear: false) { header }
        .refreshable { await refreshGroup() }
        .onAppear {
            group.currentDay = GroupRhythm.todayDay(planLength: group.plan.days.count)
        }
        .onChange(of: router.pendingReflection, initial: true) { _, draft in
            if let draft {
                draftRef = draft.ref
                router.pendingReflection = nil
            }
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !group.members.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text(HomeStrings.t(.communityHeader, lang, group.members.count))
                        .font(.headline)
                        .foregroundStyle(ValleyTheme.ink)
                    if group.isGroupMultilingual {
                        Text(languageLine)
                            .font(.subheadline)
                            .foregroundStyle(ValleyTheme.metaText)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }

            GroupProgressStrip(day: group.currentDay)

            GroupPrayersSection()

            // Where the reflections start, now that they share the page with the header.
            Divider()
                .padding(.top, ValleyTheme.Space.xs)
                .accessibilityHidden(true)
        }
        // GroupFeedView pads the page horizontally.
        .padding(.top, ValleyTheme.Space.xs)
        .padding(.bottom, ValleyTheme.Space.xxs)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Every language someone in the group reads, in a stable order, written in that language.
    private var languageLine: String {
        AppLang.allCases
            .filter { group.groupLanguages.contains($0) }
            .map(\.displayName)
            .joined(separator: " · ")
    }

    /// Pull to refresh never spins past the deadline; GroupStatusBanner in the feed reports failures.
    private func refreshGroup() async {
        let group = self.group
        _ = await withDeadline(VerseTiming.deadline) { () async -> Bool? in
            await group.refresh()
            return true
        }
    }
}
