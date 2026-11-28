import SwiftUI

/// Plan overview / hero page: banner, title, publisher, day progress, Start / Read Today,
/// about text and the full day list. Pushes `DailyReaderView` for a day.
struct PlanDetailView: View {
    let plan: ReadingPlan

    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    @Environment(\.openURL) private var openURL

    @State private var openDay: ReadingPlanDay?

    private var lang: AppLang { languages.profile.primary }
    private var me: UUID { languages.currentMemberId }
    /// Group progress only exists for the plan the group is currently reading.
    private var isActive: Bool { group.plan.id == plan.canonicalPlanId }

    private func isDone(_ day: Int) -> Bool { isActive && group.isComplete(memberId: me, day: day) }
    private var completedCount: Int { plan.days.filter { isDone($0.day) }.count }
    private var nextDay: ReadingPlanDay { plan.days.first { !isDone($0.day) } ?? plan.days[plan.days.count - 1] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PlanHeroBanner(title: plan.title.text(lang))

                VStack(alignment: .leading, spacing: 24) {
                    titleBlock
                    progressTracker
                    primaryButton
                    aboutBlock
                    dayList
                    attribution
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 40)
            }
        }
        .background(Color(.systemBackground))
        .navigationTitle(plan.title.text(lang))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $openDay) { day in
            DailyReaderView(plan: plan, day: day)
        }
    }

    // MARK: Sections

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(plan.title.text(lang))
                .font(.largeTitle.weight(.bold))
            HStack(spacing: 6) {
                Text(plan.publisher.role.text(lang))
                    .foregroundStyle(.secondary)
                Text(plan.publisher.name)
                    .fontWeight(.semibold)
                Text("·").foregroundStyle(.tertiary)
                Text(ReaderStrings.t(.daysCount, lang, plan.totalDays))
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)
        }
    }

    private var progressTracker: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(ReaderStrings.t(.completedDays, lang, completedCount, plan.totalDays))
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(Int((Double(completedCount) / Double(max(plan.totalDays, 1)) * 100).rounded()))%")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: Double(completedCount), total: Double(plan.totalDays))
                .tint(.accentColor)

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(plan.days) { day in
                            DayDot(number: day.day, isDone: isDone(day.day),
                                   isNext: isActive && day.day == nextDay.day)
                                .id(day.day)
                                .onTapGesture { open(day) }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .onAppear { proxy.scrollTo(nextDay.day, anchor: .center) }
            }
        }
    }

    private var primaryButton: some View {
        Button {
            if !isActive {
                // Only group plans can become the group's plan. A plan someone shared with you
                // (not in PlanCatalog) just opens; PlanCatalog.plan(id:) would otherwise fall back
                // to "I Have a New Name" and silently switch the whole group.
                if PlanCatalog.all.contains(where: { $0.id == plan.canonicalPlanId }) {
                    withAnimation { group.selectPlan(PlanCatalog.plan(id: plan.canonicalPlanId)) }
                }
                open(plan.days[0])
            } else {
                open(nextDay)
            }
        } label: {
            Text(buttonTitle)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .tint(ValleyTheme.accent)
        .controlSize(.large)
        .buttonBorderShape(.capsule)
    }

    private var buttonTitle: String {
        guard isActive else { return ReaderStrings.t(.startPlan, lang) }
        if completedCount == plan.totalDays { return ReaderStrings.t(.planComplete, lang) }
        return completedCount == 0 ? ReaderStrings.t(.startPlan, lang) : ReaderStrings.t(.readToday, lang)
    }

    private var aboutBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(ReaderStrings.t(.about, lang))
                .font(.title3.weight(.bold))
            Text(plan.about.text(lang))
                .font(.body)
                .lineSpacing(5)
                .foregroundStyle(Color.primary.opacity(0.85))
        }
    }

    private var dayList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(ReaderStrings.t(.days, lang))
                .font(.title3.weight(.bold))
            VStack(spacing: 0) {
                ForEach(plan.days) { day in
                    Button { open(day) } label: {
                        DayRow(day: day, lang: lang, isDone: isDone(day.day))
                    }
                    .buttonStyle(.plain)
                    if day.day != plan.totalDays { Divider().padding(.leading, 56) }
                }
            }
        }
    }

    @ViewBuilder private var attribution: some View {
        if let credit = plan.publisher.attribution {
            VStack(alignment: .leading, spacing: 6) {
                Text(credit.text(lang))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let url = plan.publisher.sourcePlanURL {
                    Button(ReaderStrings.t(.viewOriginal, lang)) { openURL(url) }
                        .font(.footnote.weight(.semibold))
                }
            }
        }
    }

    private func open(_ day: ReadingPlanDay) {
        if isActive { group.currentDay = day.day }
        openDay = day
    }
}

// MARK: - Pieces

/// Our own banner art (no publisher artwork): dark gradient, soft light, serif title.
struct PlanHeroBanner: View {
    let title: String

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.05), Color(white: 0.22)],
                           startPoint: .bottomLeading, endPoint: .topTrailing)
            RadialGradient(colors: [Color.white.opacity(0.18), .clear],
                           center: .topTrailing, startRadius: 10, endRadius: 320)
            Text(title)
                .font(.system(size: 46, weight: .regular, design: .serif))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, 24)
                .shadow(color: .black.opacity(0.4), radius: 12)
        }
        .aspectRatio(16 / 9, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private struct DayDot: View {
    let number: Int
    let isDone: Bool
    let isNext: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(isDone ? ValleyTheme.ink : Color.secondary.opacity(0.12))
            if isDone {
                // Not .white: the ink fill is white in dark mode.
                Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(Color(.systemBackground))
            } else {
                Text("\(number)").font(.footnote.weight(.semibold))
            }
        }
        .frame(width: 34, height: 34)
        .overlay {
            if isNext && !isDone { Circle().strokeBorder(Color.accentColor, lineWidth: 2) }
        }
        .contentShape(.circle)
        .accessibilityLabel("Day \(number)\(isDone ? ", complete" : "")")
    }
}

private struct DayRow: View {
    let day: ReadingPlanDay
    let lang: AppLang
    let isDone: Bool

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(isDone ? ValleyTheme.ink : Color.secondary.opacity(0.12))
                if isDone {
                    Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(Color(.systemBackground))
                } else {
                    Text("\(day.day)").font(.subheadline.weight(.semibold))
                }
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text(day.title.text(lang))
                    .font(.body.weight(.semibold))
                    .multilineTextAlignment(.leading)
                Text(day.scripture.map { $0.label(lang) }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 10)
        .contentShape(.rect)
    }
}
