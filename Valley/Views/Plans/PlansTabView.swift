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

    /// The plan the reader tapped Start on, waiting for confirmation.
    @State private var pendingPlanId: String?
    /// A plan opened from "Plans in every language" (DiscoverPlansView).
    @State private var discoverOpenId: String?

    init() {}

    private var lang: AppLang { languages.profile.primary }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                chips
                    .padding(.bottom, 16)

                switch router.plansChip {
                case .mine: myPlans
                case .find: findPlans
                }

                if languages.profile.isMultilingual {
                    planLanguagesRow
                        .padding(.top, 40)
                }
            }
            .padding(.bottom, 32)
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
        }
        .sensoryFeedback(.success, trigger: group.plan.id)
    }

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

            NavigationLink(value: heroRoute) {
                heroCard
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(heroTitle + ", " + dayLine)
            .accessibilityHint(PlansTabStrings.t(.openPlanHint, lang))
            .accessibilityAddTraits(.isButton)

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(heroTitle)
                        .font(.headline)
                        .foregroundStyle(ValleyTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let heartTitle {
                        Text(heartTitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(dayLine)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                NavigationLink(value: heroRoute) {
                    PlanCapsuleLabel(title: PlansTabStrings.t(.continueAction, lang))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(PlansTabStrings.t(.continueA11y, lang, heroTitle))
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            if !group.members.isEmpty {
                GroupProgressStrip(day: group.currentDay)
                    .padding(.horizontal, ValleyTheme.margin)
                    .padding(.top, 20)
            }

            // Plans friends shared in whatever language they wrote them (Kynaston, #4).
            SharedPlansCard(lang: lang)
                .padding(.horizontal, ValleyTheme.margin)
                .padding(.top, 28)
        }
    }

    private var heroCard: some View {
        PlanHeroBanner(title: heroTitle)
            .containerRelativeFrame(.horizontal) { width, _ in max(width - 40, 0) }
            .clipShape(RoundedRectangle(cornerRadius: ValleyTheme.tileRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: ValleyTheme.tileRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: ValleyTheme.tileRadius, style: .continuous))
    }

    private var heroTitle: String { group.plan.title(for: lang) }

    /// The heart-language title, only for multilingual readers and only when it reads differently.
    private var heartTitle: String? {
        guard let heart = languages.profile.effectiveHeart,
              let title = group.plan.titles[heart],
              title != heroTitle else { return nil }
        return title
    }

    private var dayLine: String {
        PlanStrings.t(.dayOf, lang, group.currentDay, group.plan.days.count)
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

            ForEach(PlanCatalog.all) { plan in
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

    private var planLanguagesRow: some View {
        Button {
            router.youSegment = .profile
            router.tab = .you
        } label: {
            PlanLanguagesLabel(
                title: PlansTabStrings.t(.planLanguages, lang),
                value: planLanguagesValue
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PlansTabStrings.t(.planLanguages, lang) + ", " + planLanguagesValue)
        .accessibilityHint(PlansTabStrings.t(.languagesHint, lang))
        .accessibilityAddTraits(.isButton)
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

    var body: some View {
        Text(title)
            .font(.callout.bold())
            .foregroundStyle(ValleyTheme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 14)
            .frame(minWidth: 64, minHeight: 40)
            .background(Capsule().fill(ValleyTheme.chipFill))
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
        .padding(.vertical, 8)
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
            RoundedRectangle(cornerRadius: ValleyTheme.tileRadius, style: .continuous)
                .fill(ValleyTheme.tileFill)
                .frame(width: ValleyTheme.thumbSize, height: ValleyTheme.thumbSize)
                .overlay {
                    Image(systemName: "book.closed")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(metaLine)
                        .foregroundStyle(.secondary)
                    if isCurrent {
                        Text(verbatim: "·")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text(currentLabel)
                            .foregroundStyle(Color.accentColor)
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

/// "Plan languages   English · 简体中文  >" (f_39): title2 bold label, 18 pt value, trailing inset 24.
private struct PlanLanguagesLabel: View {
    let title: String
    let value: String

    @ScaledMetric(relativeTo: .body) private var valueSize: CGFloat = 18

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(title)
                .font(.title2.bold())
                .foregroundStyle(ValleyTheme.ink)
                .lineLimit(2)
            Spacer(minLength: 12)
            HStack(alignment: .center, spacing: 9) {
                Text(value)
                    .font(.system(size: valueSize))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Image(systemName: "chevron.right")
                    .font(.system(size: valueSize * 0.8, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .layoutPriority(1)
        }
        .padding(.leading, ValleyTheme.margin)
        .padding(.trailing, 24)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}
