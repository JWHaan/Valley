import SwiftUI

// One art treatment for every plan, wherever a plan appears (Discover cards, Plans tab, the
// groups list in You > Profile): a tinted gradient with a soft highlight and the plan's SF Symbol,
// set large and faint behind a crisp copy. Our own art only; no photos.

/// A plan's symbol and tint. Fixed for the plans we ship, so a plan looks the same everywhere.
struct DiscoverPlanArt {
    let symbol: String
    let tint: Color

    static func art(for planId: String) -> DiscoverPlanArt {
        switch planId {
        case SeedPlanData.canonicalPlanId:
            return DiscoverPlanArt(symbol: "sparkles", tint: ValleyTheme.accent)
        case MeetJesusPlanData.canonicalPlanId:
            return DiscoverPlanArt(symbol: "figure.walk", tint: .indigo)
        default:
            // Stable per id (not hashValue, which changes between launches).
            let pool = [DiscoverPlanArt(symbol: "leaf", tint: .teal),
                        DiscoverPlanArt(symbol: "heart", tint: .orange)]
            let sum = planId.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            return pool[sum % pool.count]
        }
    }
}

/// Decorative plan art; it fills whatever frame it is given and is hidden from VoiceOver (the
/// card or row around it says what the plan is). Put white text on it only over a dark scrim.
struct DiscoverPlanArtwork: View {
    enum Style {
        /// A small square: the symbol centred.
        case thumbnail
        /// A square card: the symbol at the top trailing corner, with a large faint echo.
        case card
        /// A wide banner: as `card`.
        case banner
    }

    private let art: DiscoverPlanArt
    private let style: Style

    init(planId: String, style: Style = .card) {
        self.art = DiscoverPlanArt.art(for: planId)
        self.style = style
    }

    init(symbol: String, tint: Color, style: Style = .card) {
        self.art = DiscoverPlanArt(symbol: symbol, tint: tint)
        self.style = style
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let side = min(width, height)

            ZStack {
                LinearGradient(colors: [art.tint, art.tint.mix(with: .black, by: 0.28)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)

                RadialGradient(colors: [.white.opacity(0.22), .clear],
                               center: .topLeading, startRadius: 0,
                               endRadius: max(width, height) * 0.9)

                if style != .thumbnail {
                    Image(systemName: art.symbol)
                        .font(.system(size: side * 1.1, weight: .bold))
                        .foregroundStyle(.white.opacity(0.12))
                        .rotationEffect(.degrees(-12))
                        .offset(x: side * 0.18, y: side * 0.18)
                        .frame(width: width, height: height, alignment: .bottomTrailing)
                }

                Image(systemName: art.symbol)
                    .font(.system(size: side * (style == .thumbnail ? 0.42 : 0.26), weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(style == .thumbnail ? 0 : side * 0.1)
                    .frame(width: width, height: height,
                           alignment: style == .thumbnail ? .center : .topTrailing)
            }
            .frame(width: width, height: height)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}
