import SwiftUI

// Shared contract (PLAN 2.2). W0 owns this file.

enum ValleyTheme {
    // Colours (light values from the layout specs; dark mode uses system equivalents)
    static let accent = Color(red: 0xDB/255, green: 0x3C/255, blue: 0x48/255)      // #DB3C48 Home underline / active marks
    /// Use for accent-coloured text. `accent` is about 4.49:1 on the light card and 3.8:1 on the
    /// dark card, under WCAG 4.5:1 for small text; this adaptive variant is about 5.6:1 light and
    /// 6.2:1 dark. Keep `accent` for fills, underlines, tints and icons.
    static let accentText = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 1, green: 0.42, blue: 0.46, alpha: 1) : UIColor(red: 0xC4/255, green: 0x2B/255, blue: 0x38/255, alpha: 1) })
    static let ink = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .label : UIColor(red: 0x12/255, green: 0x12/255, blue: 0x12/255, alpha: 1) }) // #121212 You underline
    static let canvas = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .systemBackground : UIColor(red: 0xF8/255, green: 0xF8/255, blue: 0xF8/255, alpha: 1) })
    static let card = Color(uiColor: .secondarySystemGroupedBackground)                // white in light
    static let chipFill = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .tertiarySystemFill : UIColor(red: 0xEA/255, green: 0xE7/255, blue: 0xE8/255, alpha: 1) })
    static let chipSelectedFill = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .label : UIColor(red: 0x13/255, green: 0x13/255, blue: 0x13/255, alpha: 1) })
    static let tileFill = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .secondarySystemFill : UIColor(red: 0xF4/255, green: 0xF1/255, blue: 0xF2/255, alpha: 1) })
    static let actionTileFill = Color(uiColor: .systemGray5)
    static let studyAidStroke = Color.orange

    // Spacing and radii
    static let margin: CGFloat = 16
    static let cardRadius: CGFloat = 16
    static let tileRadius: CGFloat = 8
    static let actionTileRadius: CGFloat = 12
    static let actionTileHeight: CGFloat = 54
    static let sheetCornerRadius: CGFloat = 38
    static let thumbSize: CGFloat = 56
}

extension View {
    /// White card, radius 16, shadow 0.06 / r8 / y2. In dark mode, where the shadow vanishes,
    /// a 1 pt white-8% edge keeps the card off the canvas (clear in light mode).
    func valleyCard() -> some View {
        self.background(ValleyTheme.card, in: RoundedRectangle(cornerRadius: ValleyTheme.cardRadius, style: .continuous))
            .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
            .overlay(RoundedRectangle(cornerRadius: ValleyTheme.cardRadius, style: .continuous)
                .strokeBorder(ValleyTheme.cardStroke, lineWidth: 1))
    }
}
