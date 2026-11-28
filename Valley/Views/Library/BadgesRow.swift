import SwiftUI

// PLAN 2.11.5 (W1-11), F23. Badges card: "Badges", "n of m" and a chevron that opens the all-badges
// sheet, then a row of 47 pt medallions in BadgeKind.allCases order. Badges are private: nothing here
// is shared or posted. Every state comes from `summary`.

struct BadgesRow: View {
    private let summary: ActivitySummary

    @Environment(LanguageProfileStore.self) private var languages
    @Environment(AppRouter.self) private var router

    @State private var showsAll = false

    init(summary: ActivitySummary) {
        self.summary = summary
    }

    private var lang: AppLang { languages.profile.primary }

    /// Every kind in allCases order; a kind missing from the summary counts as locked.
    private var badges: [Badge] {
        BadgeKind.allCases.map { kind in
            summary.badges.first { $0.kind == kind } ?? Badge(kind: kind, earned: false)
        }
    }

    var body: some View {
        let badges = self.badges
        let countText = LibraryStrings.t(.badgesCount, lang, badges.filter(\.earned).count, badges.count)

        VStack(alignment: .leading, spacing: 12) {
            Button {
                showsAll = true
            } label: {
                HStack(spacing: 8) {
                    Text(LibraryStrings.t(.badgesTitle, lang))
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Spacer(minLength: 8)
                    Text(countText)
                        .font(.subheadline)
                        .foregroundStyle(ValleyTheme.metaText)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: "\(LibraryStrings.t(.badgesTitle, lang)), \(countText)"))
            .accessibilityHint(LibraryStrings.t(.allBadges, lang))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(badges) { badge in
                        BadgeMedallion(badge: badge)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(
                                "\(LibraryStrings.name(badge.kind, lang)), "
                                + LibraryStrings.t(badge.earned ? .earned : .locked, lang))
                            .accessibilityHint(LibraryStrings.rule(badge.kind, lang))
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollClipDisabled()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .valleyCard()
        .sheet(isPresented: $showsAll) {
            AllBadgesSheet(badges: badges, lang: lang) { showsAll = false }
        }
        .onChange(of: router.dismissTransientSheets) { _, _ in showsAll = false }
    }
}

// MARK: - Medallion

/// 47 pt circle at the default text size, scaled with Dynamic Type. Earned: accent fill, white symbol.
/// Locked: secondary stroke, secondary symbol, small lock.
private struct BadgeMedallion: View {
    let badge: Badge
    @ScaledMetric(relativeTo: .title3) private var size: CGFloat = 47
    @ScaledMetric(relativeTo: .title3) private var symbolSize: CGFloat = 19
    @ScaledMetric(relativeTo: .caption2) private var lockSize: CGFloat = 9

    var body: some View {
        ZStack {
            if badge.earned {
                Circle().fill(ValleyTheme.accent)
            } else {
                Circle().strokeBorder(Color.secondary, lineWidth: 1.5)
            }
            Image(systemName: badge.kind.symbol)
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(badge.earned ? Color.white : Color.secondary)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            if !badge.earned {
                Image(systemName: "lock.fill")
                    .font(.system(size: lockSize, weight: .bold))
                    .foregroundStyle(.secondary)
                    .padding(3)
                    .background(ValleyTheme.card, in: Circle())
                    .offset(x: 2, y: 2)
            }
        }
    }
}

// MARK: - All badges sheet

private struct AllBadgesSheet: View {
    let badges: [Badge]
    let lang: AppLang
    let onDone: () -> Void
    /// Medallion (47) plus row spacing (14), scaled with the medallion so the divider stays on the text column.
    @ScaledMetric(relativeTo: .title3) private var dividerInset: CGFloat = 61

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(badges) { badge in
                        HStack(spacing: 14) {
                            BadgeMedallion(badge: badge)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(LibraryStrings.name(badge.kind, lang))
                                    .font(.headline)
                                Text(badge.earned
                                     ? LibraryStrings.t(.earned, lang)
                                     : LibraryStrings.rule(badge.kind, lang))
                                    .font(.subheadline)
                                    .foregroundStyle(badge.earned ? ValleyTheme.accentText : ValleyTheme.metaText)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 10)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(
                            "\(LibraryStrings.name(badge.kind, lang)), "
                            + LibraryStrings.t(badge.earned ? .earned : .locked, lang))
                        .accessibilityHint(badge.earned ? "" : LibraryStrings.rule(badge.kind, lang))

                        if badge.id != badges.last?.id {
                            Divider().padding(.leading, dividerInset)
                        }
                    }
                }
                .padding(.horizontal, ValleyTheme.margin)
                .padding(.vertical, 8)
            }
            .navigationTitle(LibraryStrings.t(.allBadges, lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(ShellStrings.t(.done, lang), action: onDone)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview {
    BadgesRow(summary: .empty)
        .padding()
        .background(ValleyTheme.canvas)
        .environment(LanguageProfileStore())
        .environment(AppRouter())
}
