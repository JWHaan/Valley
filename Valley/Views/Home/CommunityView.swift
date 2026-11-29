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
    @State private var showingNewGroup = false

    private var lang: AppLang { languages.profile.primary }

    var body: some View {
        GroupFeedView(prefilledRef: $draftRef, scrollsToLatestOnAppear: false) { header }
        .refreshable { await refreshGroup() }
        .onAppear {
            group.currentDay = GroupRhythm.todayDay(planLength: group.plan.days.count)
        }
        .onChange(of: group.groupId) {
            // Another group may be reading another plan; land on its day.
            group.currentDay = GroupRhythm.todayDay(planLength: group.plan.days.count)
        }
        .onChange(of: router.pendingReflection, initial: true) { _, draft in
            if let draft {
                draftRef = draft.ref
                router.pendingReflection = nil
            }
        }
        .sheet(isPresented: $showingNewGroup) { NewGroupSheet() }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                groupSwitcher
                if !group.members.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(rosterLine)
                        if group.isGroupMultilingual {
                            Text(languageLine)
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(ValleyTheme.metaText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(rosterAccessibilityLabel)
                }
            }
            .valleyAnimation(value: group.groupId)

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

    /// The open group's name; tap it to switch group or start a new one.
    private var groupSwitcher: some View {
        Menu {
            Section(GroupStrings.t(.yourGroups, lang)) {
                ForEach(switchableGroups) { summary in
                    Button {
                        Task { await group.openGroup(summary.id) }
                    } label: {
                        if summary.id == group.groupId {
                            Label(summary.name, systemImage: "checkmark")
                        } else {
                            Text(summary.name)
                        }
                        Text(GroupStrings.t(.peopleCount, lang, headCount(summary)))
                    }
                }
            }
            Button {
                showingNewGroup = true
            } label: {
                Label(GroupStrings.t(.newGroup, lang), systemImage: "plus")
            }
            .accessibilityIdentifier("group.new")
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(groupTitle)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ValleyTheme.ink)
                    .multilineTextAlignment(.leading)
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(ValleyTheme.metaText)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("group.switcher")
        .accessibilityHint(GroupStrings.t(.switcherHint, lang))
        .accessibilityAddTraits(.isHeader)
    }

    private var groupTitle: String {
        group.groupName.isEmpty ? GroupStrings.t(.yourGroups, lang) : group.groupName
    }

    /// The reader's groups; just the open one while the list is still loading.
    private var switchableGroups: [GroupSummary] {
        guard group.groups.isEmpty else { return group.groups }
        return [GroupSummary(id: group.groupId, name: groupTitle, canonicalPlanId: group.plan.id,
                             createdBy: nil, memberCount: group.members.count)]
    }

    /// The open group's live roster count, else the count from the group list.
    private func headCount(_ summary: GroupSummary) -> Int {
        summary.id == group.groupId && !group.members.isEmpty ? group.members.count : summary.memberCount
    }

    /// Each country someone in the group lives in, first-seen order.
    private var countries: [String] {
        var seen: [String] = []
        for code in group.members.compactMap(\.country) where !seen.contains(code) { seen.append(code) }
        return seen
    }

    /// "5 people · 🇸🇬 🇲🇾 🇮🇳 🇵🇭"
    private var rosterLine: String {
        let people = GroupStrings.t(.peopleCount, lang, group.members.count)
        let flags = countries.map { CountryFlag.emoji($0) }.filter { !$0.isEmpty }.joined(separator: " ")
        return flags.isEmpty ? people : "\(people) · \(flags)"
    }

    /// VoiceOver reads country names, not "flag, flag, flag".
    private var rosterAccessibilityLabel: String {
        var parts = [GroupStrings.t(.peopleCount, lang, group.members.count)]
        let names = countries.map { CountryFlag.name($0, in: lang) }
        if !names.isEmpty { parts.append(names.joined(separator: ", ")) }
        if group.isGroupMultilingual { parts.append(languageLine) }
        return parts.joined(separator: ". ")
    }

    /// Every language someone in the group reads, in a stable order, written in that language.
    private var languageLine: String {
        AppLang.allCases
            .filter { group.groupLanguages.contains($0) }
            .map(\.displayName)
            .joined(separator: " · ")
    }

    /// Pull to refresh never spins past the deadline; GroupStatusBanner in the feed reports failures.
    /// Also re-reads the group list, in case a friend added us to a group.
    private func refreshGroup() async {
        let group = self.group
        _ = await withDeadline(VerseTiming.deadline) { () async -> Bool? in
            async let groups: Void = group.loadGroups()
            await group.refresh()
            await groups
            return true
        }
    }
}
