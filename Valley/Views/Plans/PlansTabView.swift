import SwiftUI

// Plans tab (PLAN W1-5, spec 04 frames f_38 / f_39). Hosted by RootTabView inside its own
// NavigationStack, so pushes go through `.navigationDestination(for: PlansRoute.self)` here.
// Expects LanguageProfileStore, GroupStore, AppRouter and ContentTranslator (for SharedPlansCard /
// TranslatedPlanView) in the environment.
//
// Honesty: no star ratings, category tiles or "See all" links, because Valley has no data behind
// them. Language counts and the Plan languages row only show for multilingual readers.

struct PlansTabView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The plan the reader tapped Start on, waiting for confirmation.
    @State private var pendingPlanId: String?
    @State private var showNewGroup = false
    @ScaledMetric(relativeTo: .title2) private var bannerHeight: CGFloat = 168
    /// A plan opened from "Plans in every language" (DiscoverPlansView).
    @State private var discoverOpenId: String?

    init() {}

    private var lang: AppLang { languages.profile.primary }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    chips
                        .padding(.bottom, 16)
                        .id(Self.topId)

                    switch router.plansChip {
                    case .mine: myPlans
                    case .find: findPlans
                    }

                    utilityCard
                        .padding(.horizontal, ValleyTheme.margin)
                        .padding(.top, 28)
                }
                .padding(.bottom, 32)
            }
            .onChange(of: group.groupId) { _, _ in
                // Opening another group from "Also reading" swaps the card at the top; show it.
                withValleyAnimation { proxy.scrollTo(Self.topId, anchor: .top) }
            }
        }
        .background(Color(.systemBackground))
        .navigationTitle(PlansTabStrings.t(.plansTitle, lang))
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(for: PlansRoute.self) { route in
            destination(for: route)
        }
        // Plans in every language (Kynaston): opens translated when not in the reader's language.
        .navigationDestination(item: $discoverOpenId) { id in
            if let entry = PlanLibrary.all.first(where: { $0.id == id }) {
                TranslatedPlanView(plan: entry.plan)
            }
        }
        .confirmationDialog(
            PlansTabStrings.t(.switchConfirm, lang),
            isPresented: Binding(
                get: { pendingPlanId != nil },
                set: { if !$0 { pendingPlanId = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingPlanId.map { PlanCatalog.plan(id: $0) }
        ) { plan in
            Button(PlansTabStrings.t(.switchAction, lang)) {
                confirmSwitch(to: plan)
            }
            Button(PlansTabStrings.t(.cancel, lang), role: .cancel) {
                pendingPlanId = nil
            }
        } message: { plan in
            Text(plan.title(for: lang) + "\n" + PlansTabStrings.t(.switchNote, lang))
        }
        .onChange(of: router.dismissTransientSheets) { _, _ in
            pendingPlanId = nil
            showNewGroup = false
        }
        .sheet(isPresented: $showNewGroup) { NewGroupSheet() }
        .sensoryFeedback(.success, trigger: group.plan.id)
    }

    private static let topId = "plans.top"

    // MARK: - Chips

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(PlansChip.allCases, id: \.self) { chip in
                    PlansChipButton(
                        title: chipTitle(chip),
                        isSelected: router.plansChip == chip
                    ) {
                        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
                            router.plansChip = chip
                        }
                    }
                }
            }
            .padding(.horizontal, ValleyTheme.margin)
        }
        .sensoryFeedback(.selection, trigger: router.plansChip)
    }

    private func chipTitle(_ chip: PlansChip) -> String {
        switch chip {
        case .mine: PlansTabStrings.t(.chipMine, lang)
        case .find: PlansTabStrings.t(.chipFind, lang)
        }
    }

    // MARK: - My plans

    private var myPlans: some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupStatusBanner(lang: lang)
                .padding(.horizontal, ValleyTheme.margin)
                .padding(.bottom, group.lastError == nil ? 0 : 12)

            featuredCard
                .padding(.horizontal, ValleyTheme.margin)

            if !otherGroups.isEmpty {
                alsoReading
                    .padding(.horizontal, ValleyTheme.margin)
                    .padding(.top, 28)
            }

            // Plans friends shared in whatever language they wrote them (Kynaston, #4).
            SharedPlansCard(lang: lang)
                .padding(.horizontal, ValleyTheme.margin)
                .padding(.top, 28)
        }
        .valleyAnimation(value: group.groupId)
        .valleyAnimation(value: group.hasLoaded)
    }

    /// The open group's plan: art and title on top, then today's day, the group, the reader's
    /// own progress (once loaded) and who has read today.
    private var featuredCard: some View {
        let detailLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))

        return VStack(alignment: .leading, spacing: 0) {
            NavigationLink(value: heroRoute) {
                featuredBanner
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(heroTitle + ", " + dayLine)
            .accessibilityHint(PlansTabStrings.t(.openPlanHint, lang))
            .accessibilityAddTraits(.isButton)

            VStack(alignment: .leading, spacing: 14) {
                detailLayout {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(dayLine)
                            .font(.headline)
                            .foregroundStyle(ValleyTheme.ink)
                        if !openGroupLine.isEmpty {
                            Text(openGroupLine)
                                .font(.subheadline)
                                .foregroundStyle(ValleyTheme.metaText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)

                    NavigationLink(value: heroRoute) {
                        PlanCapsuleLabel(title: PlansTabStrings.t(.continueAction, lang), isProminent: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(PlansTabStrings.t(.continueA11y, lang, heroTitle))
                    .accessibilityIdentifier("plans.continue")
                }

                if group.hasLoaded {
                    readProgress(planId: group.plan.id, total: group.plan.days.count)
                        .transition(.opacity)
                }

                if !group.members.isEmpty {
                    GroupProgressStrip(day: todayDay)
                }
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: ValleyTheme.cardRadius, style: .continuous))
        .valleyCard()
    }

    /// The plan's art with its title set over a dark scrim, so white text reads on every tint.
    private var featuredBanner: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(heroTitle)
                .font(.title2.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            if let heartTitle {
                Text(heartTitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.88))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: bannerHeight, alignment: .bottomLeading)
        .background {
            ZStack {
                DiscoverPlanArtwork(planId: group.plan.id, style: .banner)
                LinearGradient(stops: [.init(color: .clear, location: 0.2),
                                       .init(color: .black.opacity(0.5), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
        }
        .contentShape(Rectangle())
    }

    /// "You've read 2 of 7 days": the reader's own check-ins on this plan, counted once per day.
    private func readProgress(planId: String, total: Int) -> some View {
        let done = min(daysRead(planId: planId), total)
        let text = PlansTabStrings.t(.youRead, lang, done, total)
        return VStack(alignment: .leading, spacing: 6) {
            ProgressView(value: Double(done), total: Double(max(total, 1)))
                .tint(ValleyTheme.accent)
            Text(text)
                .font(.footnote)
                .foregroundStyle(ValleyTheme.metaText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }

    private func daysRead(planId: String) -> Int {
        let me = languages.currentMemberId
        return Set(group.progress.filter { $0.memberId == me && $0.planId == planId }.map(\.day)).count
    }

    /// "Tan Family Cell Group · 5 people": only the parts that are known.
    private var openGroupLine: String {
        var parts: [String] = []
        if !group.groupName.isEmpty { parts.append(group.groupName) }
        let people = group.members.isEmpty ? (group.currentGroup?.memberCount ?? 0) : group.members.count
        if people > 0 { parts.append(GroupStrings.t(.peopleCount, lang, people)) }
        return parts.joined(separator: " · ")
    }

    // MARK: - Also reading (the reader's other groups)

    private var otherGroups: [GroupSummary] {
        group.groups.filter { $0.id != group.groupId }
    }

    private var alsoReading: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(PlansTabStrings.t(.alsoReading, lang))
                .font(.title3.bold())
                .foregroundStyle(ValleyTheme.ink)
                .accessibilityAddTraits(.isHeader)

            ForEach(otherGroups) { summary in
                let plan = PlanCatalog.all.first { $0.id == summary.canonicalPlanId }
                Button {
                    Task { await group.openGroup(summary.id) }
                } label: {
                    PlansGroupRow(
                        planId: summary.canonicalPlanId,
                        title: plan?.title(for: lang) ?? summary.name,
                        groupLine: plan == nil ? nil : otherGroupLine(summary),
                        dayLine: plan.map { dayLine(for: $0) },
                        progress: group.hasLoaded ? plan.map { plan in
                            (min(daysRead(planId: plan.id), plan.days.count), plan.days.count)
                        } : nil,
                        openTitle: PlansTabStrings.t(.openGroup, lang)
                    )
                }
                .buttonStyle(.valleyPress)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(otherGroupA11y(summary, plan: plan))
                .accessibilityHint(PlansTabStrings.t(.openGroupHint, lang))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("plans.openGroup.\(summary.id.uuidString)")
                .transition(.valleyReveal)
            }
        }
    }

    private func otherGroupLine(_ summary: GroupSummary) -> String {
        summary.memberCount > 0
            ? summary.name + " · " + GroupStrings.t(.peopleCount, lang, summary.memberCount)
            : summary.name
    }

    private func otherGroupA11y(_ summary: GroupSummary, plan: CanonicalPlan?) -> String {
        guard let plan else { return summary.name }
        var parts = [plan.title(for: lang), otherGroupLine(summary), dayLine(for: plan)]
        if group.hasLoaded {
            parts.append(PlansTabStrings.t(.youRead, lang, min(daysRead(planId: plan.id), plan.days.count),
                                           plan.days.count))
        }
        return parts.joined(separator: ", ")
    }

    private var heroTitle: String { group.plan.title(for: lang) }

    /// The heart-language title, only for multilingual readers and only when it reads differently.
    private var heartTitle: String? {
        guard let heart = languages.profile.effectiveHeart,
              let title = group.plan.titles[heart],
              title != heroTitle else { return nil }
        return title
    }

    /// Today in the group's shared rhythm (GroupRhythm), the same day Home and Community show.
    private var todayDay: Int { GroupRhythm.todayDay(planLength: group.plan.days.count) }

    private var dayLine: String { dayLine(for: group.plan) }

    private func dayLine(for plan: CanonicalPlan) -> String {
        PlanStrings.t(.dayOf, lang, GroupRhythm.todayDay(planLength: plan.days.count), plan.days.count)
    }

    private var heroRoute: PlansRoute {
        ReadingPlanLibrary.readingPlan(for: group.plan.id) != nil ? .detail(group.plan.id) : .today
    }

    // MARK: - Find plans

    private var findPlans: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Plans in every language, with a language filter (Kynaston).
            DiscoverPlansView(openPlanId: $discoverOpenId)

            Text(PlansTabStrings.t(.groupPlans, lang))
                .font(.title2.bold())
                .foregroundStyle(ValleyTheme.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, ValleyTheme.margin)
                .padding(.bottom, 12)

            VStack(spacing: 0) {
                ForEach(Array(PlanCatalog.all.enumerated()), id: \.element.id) { index, plan in
                    if index > 0 {
                        Divider()
                            .padding(.leading, ValleyTheme.margin + ValleyTheme.thumbSize + 12)
                    }
                    PlanRow(
                    plan: plan,
                    lang: lang,
                    metaLine: metaLine(for: plan),
                    isCurrent: plan.id == group.plan.id,
                    currentLabel: PlansTabStrings.t(.current, lang),
                    openRoute: ReadingPlanLibrary.readingPlan(for: plan.id) != nil ? .detail(plan.id) : nil,
                    currentRoute: heroRoute,
                    actionTitle: plan.id == group.plan.id
                        ? PlansTabStrings.t(.continueAction, lang)
                        : PlansTabStrings.t(.start, lang),
                    actionA11y: plan.id == group.plan.id
                        ? PlansTabStrings.t(.continueA11y, lang, plan.title(for: lang))
                        : PlansTabStrings.t(.startA11y, lang, plan.title(for: lang)),
                    openHint: PlansTabStrings.t(.openPlanHint, lang),
                    onStart: { pendingPlanId = plan.id }
                )
                }
            }
            .valleyCard()
            .padding(.horizontal, ValleyTheme.margin)
        }
    }

    /// "7 days · 4 languages" for multilingual readers; one-language readers see only "7 days".
    private func metaLine(for plan: CanonicalPlan) -> String {
        let days = plan.days.count
        guard languages.profile.isMultilingual else {
            return PlansTabStrings.t(.daysOnly, lang, days)
        }
        let written = AppLang.allCases.filter { plan.titles[$0] != nil }.count
        return PlansTabStrings.t(.daysLangs, lang, days, written)
    }

    private func confirmSwitch(to plan: CanonicalPlan) {
        group.selectPlan(plan)
        pendingPlanId = nil
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
            router.plansChip = .mine
        }
    }

    // MARK: - Plan languages

    /// Start a group (everyone), then Plan languages (multilingual readers only, ground rule 8).
    private var utilityCard: some View {
        VStack(spacing: 0) {
            Button {
                showNewGroup = true
            } label: {
                PlansUtilityRow(systemImage: "person.badge.plus",
                                title: GroupStrings.t(.startGroup, lang),
                                subtitle: PlansTabStrings.t(.startGroupNote, lang),
                                value: nil)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("plans.startGroup")

            if languages.profile.isMultilingual {
                Divider()
                    .padding(.leading, 60)

                Button {
                    router.youSegment = .profile
                    router.tab = .you
                } label: {
                    PlansUtilityRow(systemImage: "character.bubble",
                                    title: PlansTabStrings.t(.planLanguages, lang),
                                    subtitle: nil,
                                    value: planLanguagesValue)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(PlansTabStrings.t(.planLanguages, lang) + ", " + planLanguagesValue)
                .accessibilityHint(PlansTabStrings.t(.languagesHint, lang))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("plans.planLanguages")
            }
        }
        .valleyCard()
    }

    private var planLanguagesValue: String {
        let profile = languages.profile
        guard let heart = profile.effectiveHeart else { return profile.primary.displayName }
        return profile.primary.displayName + " · " + heart.displayName
    }

    // MARK: - Routes

    @ViewBuilder
    private func destination(for route: PlansRoute) -> some View {
        switch route {
        case .detail(let id):
            if let plan = ReadingPlanLibrary.readingPlan(for: id) {
                // Translated on open if it isn't written in the reader's language (Kynaston, #4).
                TranslatedPlanView(plan: plan)
            } else {
                PlanDayView()
            }
        case .today:
            PlanDayView()
        }
    }
}

// MARK: - Route

private enum PlansRoute: Hashable {
    /// Plan detail for a catalog plan with a reading-plan library entry.
    case detail(String)
    /// The group's current day.
    case today
}

// MARK: - Pieces

/// 32 pt capsule chip; selected is black with white text (f_38).
private struct PlansChipButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isSelected ? Color(.systemBackground) : ValleyTheme.ink)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .frame(minHeight: 32)
                .background(
                    Capsule().fill(isSelected ? ValleyTheme.chipSelectedFill : ValleyTheme.chipFill)
                )
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// The Start / Continue capsule: 64 x 40, chip fill, bold (f_39).
private struct PlanCapsuleLabel: View {
    let title: String
    /// Ink fill with background-colour text (like the selected chip), for the one main action.
    var isProminent = false

    var body: some View {
        Text(title)
            .font(.callout.bold())
            .foregroundStyle(isProminent ? Color(.systemBackground) : ValleyTheme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, isProminent ? 18 : 14)
            .frame(minWidth: 64, minHeight: 40)
            .background(Capsule().fill(isProminent ? ValleyTheme.chipSelectedFill : ValleyTheme.chipFill))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

/// One plan in Find plans: thumbnail, day count, title, and a sibling Start / Continue capsule
/// (never a button nested inside a link).
private struct PlanRow: View {
    let plan: CanonicalPlan
    let lang: AppLang
    let metaLine: String
    let isCurrent: Bool
    let currentLabel: String
    let openRoute: PlansRoute?
    let currentRoute: PlansRoute
    let actionTitle: String
    let actionA11y: String
    let openHint: String
    let onStart: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            main
            Spacer(minLength: 8)
            action
        }
        .padding(.horizontal, ValleyTheme.margin)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var main: some View {
        if let openRoute {
            NavigationLink(value: openRoute) { rowContent }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(a11yLabel)
                .accessibilityHint(openHint)
                .accessibilityAddTraits(.isButton)
        } else if isCurrent {
            NavigationLink(value: currentRoute) { rowContent }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(a11yLabel)
                .accessibilityHint(openHint)
                .accessibilityAddTraits(.isButton)
        } else {
            Button(action: onStart) { rowContent }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(a11yLabel)
                .accessibilityAddTraits(.isButton)
        }
    }

    @ViewBuilder
    private var action: some View {
        if isCurrent {
            NavigationLink(value: currentRoute) {
                PlanCapsuleLabel(title: actionTitle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(actionA11y)
        } else {
            Button(action: onStart) {
                PlanCapsuleLabel(title: actionTitle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(actionA11y)
        }
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 12) {
            DiscoverPlanArtwork(planId: plan.id, style: .thumbnail)
                .frame(width: ValleyTheme.thumbSize, height: ValleyTheme.thumbSize)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(metaLine)
                        .foregroundStyle(.secondary)
                    if isCurrent {
                        Text(verbatim: "·")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text(currentLabel)
                            .foregroundStyle(ValleyTheme.accentText)
                            .fontWeight(.semibold)
                    }
                }
                .font(.footnote)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

                Text(plan.title(for: lang))
                    .font(.body)
                    .foregroundStyle(ValleyTheme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .contentShape(Rectangle())
    }

    private var a11yLabel: String {
        var parts = [plan.title(for: lang), metaLine]
        if isCurrent { parts.append(currentLabel) }
        return parts.joined(separator: ", ")
    }
}

/// One row of the card under the plans: icon tile, title, optional note or value, chevron.
private struct PlansUtilityRow: View {
    let systemImage: String
    let title: String
    let subtitle: String?
    let value: String?

    @ScaledMetric(relativeTo: .body) private var tile: CGFloat = 32

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(ValleyTheme.accentText)
                .frame(width: tile, height: tile)
                .background(ValleyTheme.accentSoft,
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ValleyTheme.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(ValleyTheme.metaText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)

            Spacer(minLength: 8)

            if let value {
                Text(value)
                    .font(.subheadline)
                    .foregroundStyle(ValleyTheme.metaText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .layoutPriority(1)
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// One of the reader's other groups under "Also reading": its plan's art, title, group, today's
/// day and (once loaded) the reader's progress, with an Open capsule. The whole row is the button.
private struct PlansGroupRow: View {
    let planId: String
    let title: String
    let groupLine: String?
    let dayLine: String?
    let progress: (done: Int, total: Int)?
    let openTitle: String

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            DiscoverPlanArtwork(planId: planId, style: .thumbnail)
                .frame(width: ValleyTheme.thumbSize, height: ValleyTheme.thumbSize)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ValleyTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let groupLine {
                    Text(groupLine)
                        .font(.footnote)
                        .foregroundStyle(ValleyTheme.metaText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let dayLine {
                    Text(dayLine)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(ValleyTheme.ink)
                }
                if let progress {
                    ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1)))
                        .tint(ValleyTheme.accent)
                        .padding(.top, 4)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(openTitle)
                .font(.callout.bold())
                .foregroundStyle(ValleyTheme.ink)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(Capsule().fill(ValleyTheme.chipFill))
        }
        .padding(12)
        .valleyCard()
        .contentShape(RoundedRectangle(cornerRadius: ValleyTheme.cardRadius, style: .continuous))
    }
}
