import SwiftUI

// Home > Today: the reader's own rhythm through the open group's plan. Seven plan days around
// today (days 1 to 7 while the plan is new): a check on each day the reader has finished, today
// ringed, every other day plain. Nothing marks a missed day. Weekdays follow the group's calendar
// (GroupRhythm, Asia/Singapore). Not tappable: Continue plan, just below, opens the plan.
// Expects LanguageProfileStore and GroupStore in the environment.

struct HomePlanRhythmCard: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group

    @ScaledMetric(relativeTo: .body) private var dotMetric: CGFloat = 32

    /// GroupRhythm keeps its calendar private; this matches it so weekdays line up with day numbers.
    private static let timeZone = TimeZone(identifier: "Asia/Singapore") ?? TimeZone(secondsFromGMT: 8 * 3600) ?? .current
    private static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal
    }()

    private var lang: AppLang { languages.profile.primary }

    var body: some View {
        let total = group.plan.days.count
        if total > 0 {
            content(total: total)
        }
    }

    private func content(total: Int) -> some View {
        let today = GroupRhythm.todayDay(planLength: total)
        let me = languages.currentMemberId
        let done = Set((1...total).filter { group.isComplete(memberId: me, day: $0) })
        let length = min(7, total)
        let first = max(1, min(today - 3, total - length + 1))
        let window = Array(first..<(first + length))

        return VStack(alignment: .leading, spacing: ValleyTheme.Space.s) {
            header(read: done.count, total: total)

            // One row when it fits; at the largest text sizes the days wrap instead of shrinking.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: ValleyTheme.Space.xxs) {
                    ForEach(window, id: \.self) { day in
                        dayCell(day, isToday: day == today, isDone: done.contains(day))
                            .frame(maxWidth: .infinity)
                    }
                }
                HomeFlowLayout(spacing: 10, lineSpacing: 10) {
                    ForEach(window, id: \.self) { day in
                        dayCell(day, isToday: day == today, isDone: done.contains(day))
                    }
                }
            }
            .valleyAnimation(value: done)
        }
        .padding(ValleyTheme.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
        .valleyCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(read: done.count, total: total, today: today,
                                              isTodayDone: done.contains(today)))
        .accessibilityIdentifier("home.planRhythm")
    }

    // MARK: Parts

    private func header(read: Int, total: Int) -> some View {
        let title = Text(HomeStrings.t(.thisWeek, lang))
            .font(.headline)
            .foregroundStyle(ValleyTheme.ink)
        let count = Text(HomeStrings.t(.daysRead, lang, read, total))
            .font(.subheadline)
            .foregroundStyle(ValleyTheme.metaText)
            .contentTransition(.numericText())
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: ValleyTheme.Space.xs) {
                title
                Spacer(minLength: ValleyTheme.Space.xs)
                count
            }
            VStack(alignment: .leading, spacing: 2) {
                title
                    .fixedSize(horizontal: false, vertical: true)
                count
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .valleyAnimation(value: read)
    }

    private func dayCell(_ day: Int, isToday: Bool, isDone: Bool) -> some View {
        let size = min(dotMetric, 48)
        return VStack(spacing: 6) {
            Text(weekday(of: day))
                .font(.caption2.weight(isToday ? .semibold : .regular))
                .foregroundStyle(isToday ? ValleyTheme.accentText : ValleyTheme.metaText)
                .lineLimit(1)
                .fixedSize()
            ZStack {
                Circle()
                    .fill(isDone ? ValleyTheme.accent : (isToday ? ValleyTheme.accentSoft : ValleyTheme.tileFill))
                if isDone {
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.4, weight: .bold))
                        .foregroundStyle(.white)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                } else {
                    Text(verbatim: String(day))
                        .font(.footnote.weight(isToday ? .bold : .medium))
                        .monospacedDigit()
                        .foregroundStyle(isToday ? ValleyTheme.accentText : ValleyTheme.metaText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(2)
                        .transition(.opacity)
                }
            }
            .frame(width: size, height: size)
            .overlay {
                // Today's ring sits just outside a filled (finished) circle, on the edge otherwise.
                if isToday {
                    Circle()
                        .strokeBorder(ValleyTheme.accent, lineWidth: 2)
                        .padding(isDone ? -4 : 0)
                }
            }
        }
    }

    /// The weekday plan day `day` falls on, in the reader's language ("Sun", "周日").
    private func weekday(of day: Int) -> String {
        let date = Self.calendar.date(byAdding: .day, value: day - 1, to: GroupRhythm.groupStartDate)
            ?? GroupRhythm.groupStartDate
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).locale(lang.locale)
        style.timeZone = Self.timeZone
        return date.formatted(style)
    }

    // MARK: Accessibility

    /// "This week. 1 of 30 days read. Today is Day 1. Today's reading done."
    private func accessibilityText(read: Int, total: Int, today: Int, isTodayDone: Bool) -> String {
        var parts = [HomeStrings.t(.thisWeek, lang),
                     HomeStrings.t(.daysRead, lang, read, total),
                     HomeStrings.t(.todayIs, lang, today)]
        if isTodayDone { parts.append(HomeStrings.t(.todayDone, lang)) }
        return parts.joined(separator: ". ")
    }
}
