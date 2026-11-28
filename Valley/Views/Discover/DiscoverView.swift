import SwiftUI

// Discover tab root (PLAN W1-4): search, a 2×2 grid of shortcut tiles, and "Plans for you".
// Expects AppRouter and LanguageProfileStore in the environment (GroupStore and ContentTranslator
// too, for the pushed TranslatedPlanView) and sits inside the Discover tab's NavigationStack. Every tile leads somewhere real; there is no verse of the day
// and no languages tile. DiscoverSearchView (W1-11) owns the only search field and its results.

struct DiscoverView: View {
    @Environment(AppRouter.self) private var router
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var isSearching = false
    @State private var showBibles = false
    @State private var openPlanId: String?

    private var lang: AppLang { languages.profile.primary }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    /// One column at accessibility sizes so long ta/ms titles are not truncated mid-word.
    private var gridColumns: [GridItem] {
        dynamicTypeSize.isAccessibilitySize ? [GridItem(.flexible())] : columns
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                DiscoverSearchView(isSearching: $isSearching)
                    .padding(.horizontal, ValleyTheme.margin)

                if !isSearching {
                    tileGrid
                        .padding(.horizontal, ValleyTheme.margin)
                        .transition(.opacity)
                    plansSection
                        .transition(.opacity)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 24)
            .valleyAnimation(ValleyMotion.quick, value: isSearching)
        }
        .background(ValleyTheme.canvas.ignoresSafeArea())
        .navigationTitle(DiscoverStrings.t(.discoverTitle, lang))
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(isPresented: $showBibles) {
            BiblesInYourLanguagesView()
        }
        .navigationDestination(item: $openPlanId) { id in
            if let plan = ReadingPlanLibrary.readingPlan(for: id) {
                TranslatedPlanView(plan: plan)
            }
        }
    }

    // MARK: Tiles

    private var tileGrid: some View {
        LazyVGrid(columns: gridColumns, spacing: 12) {
            DiscoverTile(symbol: "checkmark.rectangle.stack", title: DiscoverStrings.t(.tilePlans, lang)) {
                router.plansChip = .find
                router.tab = .plans
            }
            DiscoverTile(symbol: "book.closed", title: DiscoverStrings.t(.tileBibles, lang)) {
                showBibles = true
            }
            DiscoverTile(symbol: "person.3", title: DiscoverStrings.t(.tileGroup, lang)) {
                router.homeSegment = .community
                router.tab = .home
            }
            DiscoverTile(symbol: "sun.max", title: DiscoverStrings.t(.tileToday, lang)) {
                router.homeSegment = .today
                router.tab = .home
            }
        }
    }

    // MARK: Plans for you

    private var plansSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(DiscoverStrings.t(.plansForYou, lang))
                .font(.title2.bold())
                .foregroundStyle(ValleyTheme.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, ValleyTheme.margin)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(Array(ReadingPlanLibrary.all.enumerated()), id: \.element.id) { index, plan in
                        Button {
                            openPlanId = plan.id
                        } label: {
                            DiscoverPlanCard(
                                title: plan.title.text(lang),
                                days: DiscoverStrings.t(.daysCount, lang, plan.totalDays),
                                symbol: Self.cardSymbols[index % Self.cardSymbols.count],
                                tint: Self.cardTints[index % Self.cardTints.count]
                            )
                        }
                        .buttonStyle(.valleyPress)
                    }
                }
            }
            .contentMargins(.horizontal, ValleyTheme.margin, for: .scrollContent)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
    }

    /// Plain SF Symbols and colour fields stand in for plan art (no YouVersion artwork).
    private static let cardSymbols = ["sparkles", "figure.walk", "leaf", "heart"]
    private static let cardTints: [Color] = [ValleyTheme.accent, .indigo, .teal, .orange]
}

// MARK: - Tile

/// Grey shortcut tile in the YouVersion Discover style: 20 pt icon, bold 18 pt title,
/// 48 pt minimum height that grows with Dynamic Type.
private struct DiscoverTile: View {
    let symbol: String
    let title: String
    let action: () -> Void

    @ScaledMetric(relativeTo: .headline) private var iconSize: CGFloat = 20
    @ScaledMetric(relativeTo: .headline) private var titleSize: CGFloat = 18
    @ScaledMetric(relativeTo: .headline) private var minHeight: CGFloat = 48

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: iconSize, weight: .semibold))
                    .foregroundStyle(ValleyTheme.ink)
                    .frame(minWidth: iconSize + 4)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: titleSize, weight: .bold))
                    .foregroundStyle(ValleyTheme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .background(ValleyTheme.tileFill,
                        in: RoundedRectangle(cornerRadius: ValleyTheme.tileRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: ValleyTheme.tileRadius, style: .continuous))
        }
        .buttonStyle(.valleyPress)
    }
}

// MARK: - Plan card

/// 152 × 152 card (radius 10) that scales with Dynamic Type: colour field, SF Symbol, title, day count.
private struct DiscoverPlanCard: View {
    let title: String
    let days: String
    let symbol: String
    let tint: Color

    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 152

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [tint, tint.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing)

            Image(systemName: symbol)
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(14)
                .accessibilityHidden(true)

            LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: .center, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)
                Text(days)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .padding(12)
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
