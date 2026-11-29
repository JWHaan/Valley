import SwiftUI

/// The You tab (layout spec 04 §3): the reader's name and initials, their language profile and
/// group, then text sub-tabs Activity | Saved | Profile.
///
/// Every number here comes from a store: the streak and badges from `LibraryStore.activitySummary`,
/// the stat cards from `GroupStore`. Nothing is seeded or padded, and a one-language reader sees
/// no second language anywhere on this screen.
struct YouView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    @Environment(LibraryStore.self) private var library
    @Environment(AppRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// How long the group's first load has been pending (drives the loading, slow and failed states).
    @State private var groupWait: GroupWait = .waiting
    @State private var groupRetryToken = 0
    @State private var showNewGroup = false

    init() {}

    private var lang: AppLang { languages.profile.primary }
    private var memberId: UUID { languages.currentMemberId }

    var body: some View {
        @Bindable var router = router

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.horizontal, ValleyTheme.margin)
                    .padding(.top, 8)

                YouSubTabBar(selection: $router.youSegment, lang: lang)
                    .padding(.horizontal, ValleyTheme.margin)
                    .padding(.top, 28)

                Group {
                    switch router.youSegment {
                    case .activity:
                        activity
                            .padding(.horizontal, ValleyTheme.margin)
                    case .saved:
                        LibraryListsView()
                    case .profile:
                        profile(showDemoSwitcher: $router.showDemoSwitcher)
                            .padding(.horizontal, ValleyTheme.margin)
                    }
                }
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable {
            // Never spins past the deadline; both run at once so one deadline covers them.
            // GroupStatusBanner reports any failure.
            let group = self.group
            let library = self.library
            _ = await withDeadline(VerseTiming.deadline) { () async -> Bool? in
                async let g: Void = group.refresh()
                async let l: Void = library.refresh()
                _ = await (g, l)
                return true
            }
        }
        .navigationTitle(YouStrings.t(.youTitle, lang))   // used by the back button of pushed screens
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // The name in the content is the title (spec 04 §3); keep the bar itself empty.
            ToolbarItem(placement: .principal) {
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityHidden(true)
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingsView(showDemoSwitcher: $router.showDemoSwitcher)
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel(YouStrings.t(.settings, lang))
            }
        }
        .task(id: groupRetryToken) {
            await trackGroupWait()
        }
        .sheet(isPresented: $showNewGroup) { NewGroupSheet() }
        .onChange(of: router.dismissTransientSheets) { _, _ in showNewGroup = false }
    }

    // MARK: Header

    private var displayName: String {
        languages.currentPersona?.name ?? group.member(memberId)?.name ?? YouStrings.t(.youTitle, lang)
    }

    /// Persona initials, else the first letter of the member's name; nil shows a person symbol.
    private var initials: String? {
        if let persona = languages.currentPersona { return persona.initials }
        if let first = group.member(memberId)?.name.first { return String(first).uppercased() }
        return nil
    }

    /// "English", or "English · 简体中文" only for a multilingual profile.
    private var profileLine: String {
        let profile = languages.profile
        guard let heart = profile.effectiveHeart else { return profile.primary.displayName }
        return profile.primary.displayName + " · " + heart.displayName
    }

    /// The avatar leads, so nothing big sits under the Settings button when the page scrolls
    /// beneath the bar.
    private var header: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 16))

        return layout {
            avatar

            VStack(alignment: .leading, spacing: 4) {
                Text(displayName)
                    .font(.largeTitle.bold())
                    .foregroundStyle(ValleyTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                Text(profileLine)
                    .font(.callout)
                    .foregroundStyle(ValleyTheme.metaText)

                if let groupLineText {
                    groupLine(groupLineText)
                        .transition(.valleyReveal)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .valleyAnimation(value: groupLineText)
        }
    }

    /// "Reading in 2 groups" once the reader is in more than one; else the one group by name;
    /// else, while names are still loading, the open group's size. Nil until anything is known.
    private var groupLineText: String? {
        let count = group.groups.count
        if count >= 2 { return YouStrings.t(.groupsCount, lang, count) }
        let name = group.groupName.isEmpty ? (group.groups.first?.name ?? "") : group.groupName
        if !name.isEmpty { return YouStrings.t(.groupNamed, lang, name) }
        if !group.members.isEmpty { return YouStrings.t(.groupLine, lang, group.members.count) }
        return nil
    }

    private func groupLine(_ text: String) -> some View {
        Button {
            openCommunity()
        } label: {
            Label(text, systemImage: "person.3")
                .font(.callout)
                .foregroundStyle(ValleyTheme.ink)
                .multilineTextAlignment(.leading)
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(YouStrings.t(.openCommunityHint, lang))
    }

    private func openCommunity() {
        router.homePath = NavigationPath()
        router.homeSegment = .community
        router.tab = .home
    }

    private var avatar: some View {
        Circle()
            .fill(ValleyTheme.accent.opacity(0.14))
            .overlay(Circle().strokeBorder(Color(uiColor: .separator), lineWidth: 0.5))
            .overlay {
                if let initials {
                    Text(initials)
                        .font(.title.weight(.semibold))
                        .foregroundStyle(ValleyTheme.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(10)
                } else {
                    Image(systemName: "person.fill")
                        .font(.title)
                        .foregroundStyle(ValleyTheme.accent)
                }
            }
            .frame(width: 72, height: 72)
            .accessibilityHidden(true)
    }

    // MARK: Activity

    private var groupHasData: Bool {
        !group.members.isEmpty || !group.progress.isEmpty || !group.comments.isEmpty
    }

    /// Numbers are redacted while the group's first load is still within its deadline.
    private var statsArePlaceholder: Bool {
        !groupHasData && group.lastError == nil && groupWait != .timedOut
    }

    /// The load failed or timed out with nothing to show: say "—", never a made-up 0.
    private var statsAreUnknown: Bool {
        !groupHasData && !statsArePlaceholder
    }

    private var daysRead: Int {
        group.progress.filter { $0.memberId == memberId && $0.planId == group.plan.id }.count
    }

    private var reflectionsShared: Int {
        group.comments.filter { $0.authorId == memberId }.count
    }

    private func statValue(_ value: Int) -> String {
        statsAreUnknown ? "—" : value.formatted()
    }

    private var activity: some View {
        let summary = library.activitySummary(progress: group.progress,
                                              comments: group.comments,
                                              planId: group.plan.id,
                                              planLength: group.plan.days.count)
        let pairLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        let loadingText = ShellStrings.t(.loading, lang)
        // Spoken instead of the visual "—" when the number is unknown.
        let unavailableText: String? = statsAreUnknown ? ShellStrings.failure(lang) : nil

        return VStack(alignment: .leading, spacing: 8) {
            GroupStatusBanner(lang: lang)

            StreakCard(summary: summary)
            BadgesRow(summary: summary)

            pairLayout {
                StatCard(title: YouStrings.t(.statDays, lang),
                         value: statValue(daysRead),
                         systemImage: "checkmark.rectangle.stack",
                         caption: group.plan.title(for: lang),
                         isPlaceholder: statsArePlaceholder,
                         loadingText: loadingText,
                         unavailableText: unavailableText)
                StatCard(title: YouStrings.t(.statReflections, lang),
                         value: statValue(reflectionsShared),
                         systemImage: "paperplane",
                         caption: nil,
                         isPlaceholder: statsArePlaceholder,
                         loadingText: loadingText,
                         unavailableText: unavailableText)
            }
            .fixedSize(horizontal: false, vertical: true)

            // A language count is shown only to a multilingual reader (ground rule 8).
            if languages.profile.isMultilingual {
                StatCard(title: YouStrings.t(.statGroupLanguages, lang),
                         value: statValue(group.groupLanguages.count),
                         systemImage: "character.bubble",
                         caption: nil,
                         isPlaceholder: statsArePlaceholder,
                         loadingText: loadingText,
                         unavailableText: unavailableText,
                         style: .wide)
            }

            groupLoadStatus
        }
    }

    /// "Still working…" from 4 s; failed + Try again at 10 s. A backend error is shown by the
    /// GroupStatusBanner above instead, which has its own Retry.
    @ViewBuilder
    private var groupLoadStatus: some View {
        if !groupHasData && group.lastError == nil {
            switch groupWait {
            case .waiting:
                EmptyView()
            case .slow:
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text(ShellStrings.t(.stillWorking, lang))
                        .font(.subheadline)
                        .foregroundStyle(ValleyTheme.metaText)
                }
                .frame(minHeight: 44)
                .accessibilityElement(children: .combine)
            case .timedOut:
                HStack(spacing: 12) {
                    Text(ShellStrings.failure(lang))
                        .font(.subheadline)
                        .foregroundStyle(ValleyTheme.metaText)
                    Spacer(minLength: 8)
                    RetryButton(lang: lang) {
                        groupRetryToken += 1
                        Task { await group.refresh() }
                    }
                }
                .frame(minHeight: 44)
            }
        }
    }

    private func trackGroupWait() async {
        groupWait = .waiting
        try? await Task.sleep(for: .seconds(VerseTiming.slowAfter))
        guard !Task.isCancelled else { return }
        groupWait = .slow
        try? await Task.sleep(for: .seconds(VerseTiming.deadline - VerseTiming.slowAfter))
        guard !Task.isCancelled else { return }
        groupWait = .timedOut
    }

    // MARK: Profile

    private func profile(showDemoSwitcher: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: ValleyTheme.Space.l) {
            VStack(spacing: 0) {
                NavigationLink {
                    LanguageProfileForm()
                } label: {
                    ProfileRow(title: YouStrings.t(.languagesRow, lang),
                               value: profileLine,
                               systemImage: "character.bubble")
                }
                .buttonStyle(.plain)

                Divider()
                    .padding(.leading, 56)

                NavigationLink {
                    SettingsView(showDemoSwitcher: showDemoSwitcher)
                } label: {
                    ProfileRow(title: YouStrings.t(.settings, lang),
                               value: nil,
                               systemImage: "gearshape")
                }
                .buttonStyle(.plain)
            }
            .valleyCard()

            groupsSection
        }
    }

    // MARK: Groups (Profile)

    /// The reader's groups; just the open one (by its known name) while the list loads.
    private var profileGroups: [GroupSummary] {
        if !group.groups.isEmpty { return group.groups }
        guard !group.groupName.isEmpty else { return [] }
        return [GroupSummary(id: group.groupId, name: group.groupName, canonicalPlanId: group.plan.id,
                             createdBy: nil, memberCount: group.members.count)]
    }

    /// The open group's live roster, else the count from the group list; nil when unknown.
    private func headCount(_ summary: GroupSummary) -> Int? {
        let count = summary.id == group.groupId && !group.members.isEmpty ? group.members.count : summary.memberCount
        return count > 0 ? count : nil
    }

    /// "Meet Jesus · 4 people": only the parts that are known.
    private func groupDetail(_ summary: GroupSummary) -> String {
        let planId = summary.id == group.groupId ? group.plan.id : summary.canonicalPlanId
        var parts: [String] = []
        if let plan = PlanCatalog.all.first(where: { $0.id == planId }) { parts.append(plan.title(for: lang)) }
        if let people = headCount(summary) { parts.append(GroupStrings.t(.peopleCount, lang, people)) }
        return parts.joined(separator: " · ")
    }

    private var groupsSection: some View {
        VStack(alignment: .leading, spacing: ValleyTheme.Space.xs) {
            Text(GroupStrings.t(.yourGroups, lang))
                .font(.title3.bold())
                .foregroundStyle(ValleyTheme.ink)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                ForEach(profileGroups) { summary in
                    let isOpen = summary.id == group.groupId
                    Button {
                        if !isOpen { Task { await group.openGroup(summary.id) } }
                        openCommunity()
                    } label: {
                        YouGroupRow(name: summary.name,
                                    detail: groupDetail(summary),
                                    planId: isOpen ? group.plan.id : summary.canonicalPlanId,
                                    isOpen: isOpen)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(YouStrings.t(.openCommunityHint, lang))
                    .accessibilityIdentifier("you.group.\(summary.id.uuidString)")

                    Divider()
                        .padding(.leading, 64)
                }

                Button {
                    showNewGroup = true
                } label: {
                    ProfileRow(title: GroupStrings.t(.newGroup, lang),
                               value: nil,
                               systemImage: "plus",
                               showsChevron: false)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("you.newGroup")
            }
            .valleyCard()
        }
        .valleyAnimation(value: profileGroups.map(\.id))
    }
}

// MARK: - Pieces

private enum GroupWait: Equatable {
    case waiting, slow, timedOut
}

/// Activity / Saved / Profile as text tabs: the selected one has a 2 pt ink underline exactly the
/// width of its word, laid over a full-width 1 pt rule (spec 04 §3.2 #6).
private struct YouSubTabBar: View {
    @Binding var selection: YouSegment
    let lang: AppLang

    @Namespace private var underline
    @ScaledMetric(relativeTo: .body) private var labelSize: CGFloat = 18

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .bottom, spacing: 24) {
                ForEach(YouSegment.allCases, id: \.self) { segment in
                    tab(segment)
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .background(alignment: .bottom) {
            Rectangle()
                .fill(Color(uiColor: .separator))
                .frame(height: 1)
        }
        .accessibilityElement(children: .contain)
    }

    private func tab(_ segment: YouSegment) -> some View {
        let isSelected = selection == segment
        return Button {
            guard !isSelected else { return }
            withValleyAnimation(ValleyMotion.quick) { selection = segment }
        } label: {
            Text(title(segment))
                .font(.system(size: labelSize, weight: isSelected ? .medium : .regular))
                .foregroundStyle(isSelected ? AnyShapeStyle(ValleyTheme.ink) : AnyShapeStyle(.secondary))
                .lineLimit(1)
                .padding(.top, 8)
                .padding(.bottom, 12)
                .overlay(alignment: .bottom) {
                    if isSelected {
                        Rectangle()
                            .fill(ValleyTheme.ink)
                            .frame(height: 2)
                            .matchedGeometryEffect(id: "underline", in: underline)
                    }
                }
                .frame(minHeight: 44, alignment: .bottom)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }

    private func title(_ segment: YouSegment) -> String {
        switch segment {
        case .activity: YouStrings.t(.activity, lang)
        case .saved: YouStrings.t(.saved, lang)
        case .profile: YouStrings.t(.profile, lang)
        }
    }
}

/// A stat card: 177 × 139 at the default size (tall), or a full-width row like YouVersion's
/// "Encouragements" card (wide). Grows with Dynamic Type; no fixed text heights.
private struct StatCard: View {
    enum Style { case tall, wide }

    let title: String
    let value: String
    let systemImage: String
    let caption: String?
    let isPlaceholder: Bool
    let loadingText: String
    /// When set, the value is unknown: VoiceOver says this instead of the visual "—".
    var unavailableText: String? = nil
    var style: Style = .tall

    var body: some View {
        Group {
            switch style {
            case .tall: tall
            case .wide: wide
            }
        }
        .padding(16)
        .valleyCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        if isPlaceholder { return loadingText }
        let spokenValue = unavailableText ?? value
        guard let caption else { return spokenValue }
        return spokenValue + ", " + caption
    }

    private var valueText: some View {
        Text(value)
            .monospacedDigit()
            .contentTransition(.numericText())
            .redacted(reason: isPlaceholder ? .placeholder : [])
    }

    private var tall: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.callout)
                .foregroundStyle(ValleyTheme.ink)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 12)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                valueText
                    .font(.largeTitle.weight(.heavy))
                    .foregroundStyle(ValleyTheme.ink)
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            if let caption {
                Text(caption)
                    .font(.subheadline)
                    .foregroundStyle(ValleyTheme.metaText)
                    .lineLimit(2)
                    .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 107, maxHeight: .infinity, alignment: .topLeading)
    }

    private var wide: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                valueText
                    .font(.title2.bold())
                    .foregroundStyle(ValleyTheme.ink)
                Text(title)
                    .font(.footnote)
                    .foregroundStyle(ValleyTheme.metaText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(ValleyTheme.ink)
        }
        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
    }
}

/// One group in Profile > Your groups: its plan's art, name, plan and size. The open group has a
/// checkmark; the others a chevron.
private struct YouGroupRow: View {
    let name: String
    let detail: String
    let planId: String
    let isOpen: Bool

    @ScaledMetric(relativeTo: .body) private var thumb: CGFloat = 36

    var body: some View {
        HStack(spacing: 12) {
            DiscoverPlanArtwork(planId: planId, style: .thumbnail)
                .frame(width: thumb, height: thumb)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.body)
                    .foregroundStyle(ValleyTheme.ink)
                    .multilineTextAlignment(.leading)
                if !detail.isEmpty {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(ValleyTheme.metaText)
                        .multilineTextAlignment(.leading)
                }
            }

            Spacer(minLength: 12)

            Image(systemName: isOpen ? "checkmark" : "chevron.right")
                .font(isOpen ? .body.weight(.semibold) : .footnote.weight(.semibold))
                .foregroundStyle(isOpen ? AnyShapeStyle(ValleyTheme.accentText) : AnyShapeStyle(.tertiary))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOpen ? [.isSelected, .isButton] : .isButton)
    }
}

/// One row of the Profile card: icon, title, optional value, chevron.
private struct ProfileRow: View {
    let title: String
    let value: String?
    let systemImage: String
    var showsChevron = true

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.body)
                .foregroundStyle(ValleyTheme.ink)
                .frame(width: 28)
                .accessibilityHidden(true)
            Text(title)
                .font(.body)
                .foregroundStyle(ValleyTheme.ink)
            Spacer(minLength: 12)
            if let value {
                Text(value)
                    .font(.body)
                    .foregroundStyle(ValleyTheme.metaText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .layoutPriority(1)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        YouView()
    }
    .environment(LanguageProfileStore(defaults: UserDefaults(suiteName: "preview")!))
    .environment(GroupStore())
    .environment(LibraryStore())
    .environment(AppRouter())
}
