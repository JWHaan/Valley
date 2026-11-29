import SwiftUI

// Home tab root (PLAN W1-4): "Today | Community" segment bar and greeting pinned above the
// content, navigation bar hidden. Expects AppRouter, LanguageProfileStore and GroupStore in the
// environment. Home never calls group.start; the app root owns the group session.

struct HomeView: View {
    @Environment(AppRouter.self) private var router
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group

    @ScaledMetric(relativeTo: .title3) private var greetingSize: CGFloat = 20
    @ScaledMetric(relativeTo: .headline) private var planThumbSize: CGFloat = ValleyTheme.thumbSize

    /// The Today cards rise in once per launch; never again on a segment or tab switch.
    @State private var playEntrance = !HomeEntrance.hasPlayed

    private var lang: AppLang { languages.profile.primary }

    var body: some View {
        @Bindable var router = router

        VStack(spacing: 0) {
            HomeSegmentBar(selection: $router.homeSegment, lang: lang)
                .padding(.horizontal, ValleyTheme.margin)
                .padding(.top, 4)
                // Only the segment labels are capped; everything else scales freely.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)

            switch router.homeSegment {
            case .today:
                greeting
                    .padding(.horizontal, ValleyTheme.margin)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                todayContent
            case .community:
                CommunityView()
            }
        }
        .background(ValleyTheme.canvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task {
            // Once per launch: the group's day follows the calendar (GroupRhythm), the same
            // function TodayReadingCard and CommunityView read.
            guard !router.didSyncDay else { return }
            group.currentDay = GroupRhythm.todayDay(planLength: group.plan.days.count)
            router.didSyncDay = true
        }
    }

    // MARK: Greeting

    private var greeting: some View {
        TimelineView(.everyMinute) { context in
            Text(greetingText(at: context.date))
                .font(.system(size: greetingSize, weight: .bold))
                .foregroundStyle(ValleyTheme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    /// Morning before 12:00, afternoon before 18:00, evening otherwise (device local time).
    private func greetingText(at date: Date) -> String {
        let hour = Calendar.current.component(.hour, from: date)
        let name = languages.currentPersona?.name
        switch hour {
        case ..<12:
            return name.map { HomeStrings.t(.morning, lang, $0) } ?? HomeStrings.t(.morningNoName, lang)
        case ..<18:
            return name.map { HomeStrings.t(.afternoon, lang, $0) } ?? HomeStrings.t(.afternoonNoName, lang)
        default:
            return name.map { HomeStrings.t(.evening, lang, $0) } ?? HomeStrings.t(.eveningNoName, lang)
        }
    }

    // MARK: Today

    private var todayContent: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                GroupStatusBanner(lang: lang)
                    .valleyEntrance(index: 0, isActive: playEntrance)
                TodayReadingCard()
                    .valleyEntrance(index: 1, isActive: playEntrance)
                HomeReadingTogetherCard()
                    .valleyEntrance(index: 2, isActive: playEntrance)
                // Hidden until the plan has a reflection.
                HomeLatestReflectionCard()
                    .valleyEntrance(index: 3, isActive: playEntrance)
                HomePlanRhythmCard()
                    .valleyEntrance(index: 4, isActive: playEntrance)
                continuePlanCard
                    .valleyEntrance(index: 5, isActive: playEntrance)
            }
            .padding(.horizontal, ValleyTheme.margin)
            .padding(.top, 4)
            .padding(.bottom, 24)
            // When the group's first fetch lands, the cards below the new content slide down
            // instead of jumping.
            .valleyAnimation(value: group.hasLoaded)
        }
        .refreshable { await refreshGroup() }
        .onAppear { HomeEntrance.hasPlayed = true }
        // The switch rebuilds this subtree on Today -> Community -> Today, which would reset the
        // entrance; switching it off on the first disappear keeps it once per launch.
        .onDisappear { playEntrance = false }
    }

    private var continuePlanCard: some View {
        let total = group.plan.days.count
        let day = GroupRhythm.todayDay(planLength: total)
        return Button {
            router.plansChip = .mine
            router.tab = .plans
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.rectangle.stack")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(ValleyTheme.accent)
                    .frame(width: planThumbSize, height: planThumbSize)
                    .background(ValleyTheme.tileFill,
                                in: RoundedRectangle(cornerRadius: ValleyTheme.tileRadius, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(HomeStrings.t(.continuePlan, lang))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ValleyTheme.metaText)
                    Text(group.plan.title(for: lang))
                        .font(.headline)
                        .foregroundStyle(ValleyTheme.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(HomeStrings.t(.dayOfTotal, lang, day, total))
                        .font(.subheadline)
                        .foregroundStyle(ValleyTheme.metaText)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(ValleyTheme.margin)
            .frame(maxWidth: .infinity, alignment: .leading)
            .valleyCard()
            .contentShape(RoundedRectangle(cornerRadius: ValleyTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(.valleyPress)
    }

    /// Pull to refresh never spins past the deadline; GroupStatusBanner reports any failure.
    private func refreshGroup() async {
        let group = self.group
        _ = await withDeadline(VerseTiming.deadline) { () async -> Bool? in
            await group.refresh()
            return true
        }
    }
}

// MARK: - Segment bar

/// "Today | Community" in the YouVersion Home style: heavy selected label, bold secondary
/// unselected label, and a 3 pt accent underline that slides between them.
private struct HomeSegmentBar: View {
    @Binding var selection: HomeSegment
    let lang: AppLang

    @Namespace private var underline
    @ScaledMetric(relativeTo: .title2) private var selectedSize: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var unselectedSize: CGFloat = 17

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 24) {
            ForEach(HomeSegment.allCases, id: \.self) { segment in
                item(segment)
            }
            Spacer(minLength: 0)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func item(_ segment: HomeSegment) -> some View {
        let isSelected = selection == segment
        return Button {
            guard !isSelected else { return }
            withValleyAnimation(ValleyMotion.quick) { selection = segment }
        } label: {
            Text(title(for: segment))
                .font(.system(size: isSelected ? selectedSize : unselectedSize,
                              weight: isSelected ? .heavy : .bold))
                .foregroundStyle(isSelected ? ValleyTheme.ink : Color.secondary)
                .lineLimit(1)
                .padding(.top, 6)
                .padding(.bottom, 7)
                .overlay(alignment: .bottom) {
                    if isSelected {
                        Capsule()
                            .fill(ValleyTheme.accent)
                            .frame(height: 3)
                            .matchedGeometryEffect(id: "homeSegmentUnderline", in: underline)
                    }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func title(for segment: HomeSegment) -> String {
        switch segment {
        case .today: HomeStrings.t(.today, lang)
        case .community: HomeStrings.t(.community, lang)
        }
    }
}
