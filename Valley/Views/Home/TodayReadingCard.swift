import SwiftUI

// Home > Today hero card (PLAN W1-4). Expects AppRouter, LanguageProfileStore and GroupStore
// in the environment. The day always comes from GroupRhythm.todayDay, the same function
// HomeView and CommunityView use to set group.currentDay, so Today and Community agree.

struct TodayReadingCard: View {
    @Environment(AppRouter.self) private var router
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group

    /// Localized passage label from the Bible service, keyed by passage + language so a
    /// stale label never shows after the reader's language or the day changes.
    @State private var upgradedLabel: String?
    @State private var upgradedKey: String?

    @ScaledMetric(relativeTo: .caption) private var avatarSize: CGFloat = 28

    private static let groupTimeZone = TimeZone(identifier: "Asia/Singapore") ?? .current

    private var lang: AppLang { languages.profile.primary }
    private var dayNumber: Int { GroupRhythm.todayDay(planLength: group.plan.days.count) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let day = group.plan.day(dayNumber) ?? group.plan.days.first {
                content(for: day)
            } else {
                ContentUnavailableView(HomeStrings.t(.noReading, lang), systemImage: "book.closed")
            }
        }
        .padding(ValleyTheme.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Static warm wash for the one hero card; drawn above the card fill, never animated.
        .background {
            ValleyGlow()
                .clipShape(RoundedRectangle(cornerRadius: ValleyTheme.cardRadius, style: .continuous))
        }
        .valleyCard()
    }

    // MARK: Content

    private func content(for day: PlanDay) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(HomeStrings.t(.todayDay, lang, dayNumber))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ValleyTheme.accentText)
                if !GroupRhythm.hasStarted() {
                    Text(HomeStrings.t(.startsOn, lang, startDateText))
                        .font(.footnote)
                        .foregroundStyle(ValleyTheme.metaText)
                }
                Text(day.variant(for: lang).title)
                    .font(.title2.bold())
                    .foregroundStyle(ValleyTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "book.closed")
                        .accessibilityHidden(true)
                    Text(passageLabel(day.passage))
                        .contentTransition(.opacity)
                }
                .font(.subheadline)
                .foregroundStyle(ValleyTheme.metaText)
            }
            .accessibilityElement(children: .combine)

            if !group.members.isEmpty {
                presenceRow(day: day.day)
                    .transition(.opacity)
            }

            Button {
                router.openInBible(day.passage)
            } label: {
                Text(HomeStrings.t(.readToday, lang))
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .modifier(TodayPrimaryButtonStyle())
        }
        // The presence row arrives once the group loads: fade it in and ease the button down
        // instead of jumping (a plain fade under Reduce Motion). No Scripture text moves here.
        .valleyAnimation(value: group.members.isEmpty)
        .task(id: labelKey(day.passage)) { await upgradeLabel(day.passage) }
    }

    // MARK: Presence

    /// Presence, never absence (DESIGN_RATIONALE): only people who have read today appear.
    private func presenceRow(day: Int) -> some View {
        let readers = group.members.filter { group.isComplete(memberId: $0.id, day: day) }
        return HStack(spacing: 10) {
            if !readers.isEmpty {
                HStack(spacing: -6) {
                    ForEach(Array(readers.prefix(5))) { member in
                        avatar(member)
                            .transition(.opacity.combined(with: .scale(scale: 0.6)))
                    }
                }
                .accessibilityHidden(true)
            }

            Text(readers.isEmpty
                 ? HomeStrings.t(.presenceNone, lang)
                 : HomeStrings.t(.presence, lang, readers.count))
                .font(.footnote)
                .foregroundStyle(ValleyTheme.metaText)
                .contentTransition(.numericText())
                .fixedSize(horizontal: false, vertical: true)
        }
        .valleyAnimation(value: readers.count)
    }

    private func avatar(_ member: GroupMember) -> some View {
        Circle()
            .fill(ValleyTheme.accentSoft)
            .frame(width: avatarSize, height: avatarSize)
            .overlay {
                Text(member.initials)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(2)
                    .foregroundStyle(ValleyTheme.accentText)
            }
            .overlay(Circle().stroke(ValleyTheme.card, lineWidth: 2))
    }

    // MARK: Labels

    private var startDateText: String {
        var style = Date.FormatStyle.dateTime.day().month().locale(lang.locale)
        style.timeZone = Self.groupTimeZone
        return GroupRhythm.groupStartDate.formatted(style)
    }

    private func labelKey(_ ref: PassageRef) -> String { "\(ref.usfmLabel)|\(lang.rawValue)" }

    private func passageLabel(_ ref: PassageRef) -> String {
        if upgradedKey == labelKey(ref), let upgradedLabel { return upgradedLabel }
        return ref.label(in: lang)
    }

    /// The local label shows at once; the Bible service's localized label replaces it if it
    /// arrives within the deadline. On timeout or failure the local label simply stays.
    private func upgradeLabel(_ ref: PassageRef) async {
        let key = labelKey(ref)
        let lang = self.lang
        let result = await withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.localizedLabel(for: ref, lang: lang)
        }
        guard !Task.isCancelled, let result, !result.isEmpty, result != ref.usfmLabel else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            upgradedLabel = result
            upgradedKey = key
        }
    }
}

// MARK: - Button style

/// Prominent capsule in the Valley accent; Liquid Glass on iOS 26 and later.
private struct TodayPrimaryButtonStyle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .tint(ValleyTheme.accent)
        } else {
            content
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .tint(ValleyTheme.accent)
        }
    }
}
