import SwiftUI

// Home > Community (PLAN W1-4): group header, progress strip, group prayers, then the live
// feed. Expects AppRouter, LanguageProfileStore and GroupStore in the environment.
//
// GroupFeedView owns its own ScrollView and pins its composer to the bottom, so the header
// sits above it rather than inside a second vertical ScrollView (nested same-axis scroll
// views collapse). The header scrolls on its own only if it grows past 45% of the space,
// for example at accessibility text sizes, so the feed always keeps room.

struct CommunityView: View {
    @Environment(AppRouter.self) private var router
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group

    /// Passage carried in from the verse sheet's Reflect action; GroupFeedView clears it after posting.
    @State private var draftRef: PassageRef?
    @State private var headerHeight: CGFloat = 0

    private var lang: AppLang { languages.profile.primary }

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                ScrollView {
                    header
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(headerHeight, proxy.size.height * 0.45))

                Divider()

                GroupFeedView(prefilledRef: $draftRef)
                    .refreshable { await refreshGroup() }
            }
        }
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
                            .foregroundStyle(.secondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }

            GroupProgressStrip(day: group.currentDay)

            GroupPrayersSection()
        }
        .padding(.horizontal, ValleyTheme.margin)
        .padding(.top, 8)
        .padding(.bottom, 12)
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
