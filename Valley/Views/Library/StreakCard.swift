import SwiftUI

// PLAN 2.11.5 (W1-11), F23. "App streak" card: the title, the current streak as a large number with
// "days", and the best streak. Every number comes from `summary`. One combined VoiceOver element.

struct StreakCard: View {
    private let summary: ActivitySummary

    @Environment(LanguageProfileStore.self) private var languages

    init(summary: ActivitySummary) {
        self.summary = summary
    }

    private var lang: AppLang { languages.profile.primary }

    private var daysText: String {
        let days = summary.currentStreak
        return LibraryStrings.t(days == 1 ? .streakDay : .streakDays, lang, days)
    }
    private var bestText: String { LibraryStrings.t(.streakBest, lang, summary.bestStreak) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(ValleyTheme.accent)
                Text(LibraryStrings.t(.streakTitle, lang))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(ValleyTheme.metaText)

            Text(styledDays)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText(value: Double(summary.currentStreak)))
                .valleyAnimation(value: summary.currentStreak)

            if summary.currentStreak == 0 {
                Text(LibraryStrings.t(.streakZero, lang))
                    .font(.footnote)
                    .foregroundStyle(ValleyTheme.metaText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(bestText)
                .font(.footnote.weight(.medium))
                .foregroundStyle(ValleyTheme.metaText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .valleyCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    /// The localized "%d day(s)" with the number set large and heavy, so word order follows the language.
    private var styledDays: AttributedString {
        var styled = AttributedString(daysText)
        styled.font = Font.title3.weight(.semibold)
        if let range = styled.range(of: String(summary.currentStreak)) {
            // Tabular digits so the line doesn't shift width when the number rolls.
            styled[range].font = Font.system(.largeTitle, design: .rounded).weight(.heavy).monospacedDigit()
        }
        return styled
    }

    private var accessibilityText: String {
        var parts = [LibraryStrings.t(.streakTitle, lang), daysText, bestText]
        if summary.currentStreak == 0 { parts.append(LibraryStrings.t(.streakZero, lang)) }
        return parts.joined(separator: ", ")
    }
}

#Preview {
    VStack(spacing: 12) {
        StreakCard(summary: .empty)
        StreakCard(summary: ActivitySummary(currentStreak: 3, bestStreak: 5, activeDaysThisYear: 9,
                                            badges: ActivitySummary.empty.badges))
    }
    .padding()
    .background(ValleyTheme.canvas)
    .environment(LanguageProfileStore())
}
