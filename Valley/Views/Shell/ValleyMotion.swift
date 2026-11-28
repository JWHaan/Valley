import SwiftUI
import UIKit

// Valley motion + tokens. Critically damped by default, bounce only for celebration, never scale
// from 0, exits quicker and quieter than entrances, transform/opacity only, Scripture never moves.
// Haptics (.sensoryFeedback on the same state change as the visual): .selection for segments and
// chips; .impact(.light) for peek, drawer, send; .success for day complete, copy, check-in;
// none for highlight colours, verse selection, scrolling, typing.
//
// Reduce Motion: every helper below (withValleyAnimation, .valleyAnimation, .valleyEntrance,
// .valleyReveal, .valleyRise, .valleyPress) falls back to a plain 0.2 s fade or no movement.
// Requires iOS 18 (MeshGradient, Color.mix); the app targets 18.2.

enum ValleyMotion {
    /// Default UI change. Interruptible, no bounce.
    static let standard  = Animation.spring(response: 0.35, dampingFraction: 1.0)
    /// Small, quick changes: segment underline, tray, chips.
    static let quick     = Animation.spring(response: 0.25, dampingFraction: 1.0)
    /// Sheets and the peek panel.
    static let sheet     = Animation.spring(response: 0.32, dampingFraction: 0.9)   // matches PeekSheetView
    /// One-time entrances (pair with `stagger(_:)`).
    static let gentle    = Animation.spring(response: 0.45, dampingFraction: 1.0)
    /// The only bounce in the app: day complete, someone checks in.
    static let celebrate = Animation.spring(response: 0.5, dampingFraction: 0.75)  // day complete only
    /// Exits: quicker and quieter than the entrance.
    static let exit      = Animation.easeOut(duration: Timing.exit)
    /// What every token becomes under Reduce Motion.
    static let fade      = Animation.easeOut(duration: 0.2)
    enum Timing { static let press = 0.12, exit = 0.15, stagger = 0.05, staggerCap = 6 }

    /// Reduce Motion turns any movement into a 0.2 s crossfade.
    static func resolved(_ animation: Animation, reduceMotion: Bool) -> Animation { reduceMotion ? fade : animation }
    /// 50 ms per item, capped at 6 items.
    static func stagger(_ index: Int) -> Double { Double(min(max(index, 0), Timing.staggerCap)) * Timing.stagger }
}

/// `withAnimation` that respects Reduce Motion. Use in button actions and onChange handlers.
@MainActor @discardableResult
func withValleyAnimation<Result>(_ animation: Animation = ValleyMotion.standard,
                                 _ body: () throws -> Result) rethrows -> Result {
    try withAnimation(ValleyMotion.resolved(animation, reduceMotion: UIAccessibility.isReduceMotionEnabled), body)
}

// MARK: - Modifiers

private struct ValleyAnimationModifier<Value: Equatable>: ViewModifier {
    let animation: Animation
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content.animation(ValleyMotion.resolved(animation, reduceMotion: reduceMotion), value: value)
    }
}

private struct ValleyEntranceModifier: ViewModifier {
    let index: Int
    let isActive: Bool
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        let hidden = isActive && !shown
        content
            .opacity(hidden ? 0 : 1)
            .offset(y: hidden && !reduceMotion ? 8 : 0)
            .onAppear {
                guard isActive, !shown else { return }
                withAnimation(ValleyMotion.resolved(ValleyMotion.gentle, reduceMotion: reduceMotion)
                    .delay(ValleyMotion.stagger(index))) { shown = true }
            }
    }
}

/// Lets the Home entrance play once per launch, not on every tab switch.
@MainActor enum HomeEntrance { static var hasPlayed = false }

extension View {
    /// `.animation(_:value:)` that becomes a 0.2 s fade under Reduce Motion.
    func valleyAnimation<V: Equatable>(_ animation: Animation = ValleyMotion.standard, value: V) -> some View {
        modifier(ValleyAnimationModifier(animation: animation, value: value))
    }
    /// One-time staggered rise (8 pt + fade). Pass `isActive: false` once it has played.
    func valleyEntrance(index: Int, isActive: Bool) -> some View {
        modifier(ValleyEntranceModifier(index: index, isActive: isActive))
    }
}

// MARK: - Transitions

/// One element arriving (peek card, tray, overlay): fade, 0.97 -> 1, 6 pt rise, 3 pt blur clears.
/// Exit: fade + 0.99. Not for list rows (no blur in lists).
struct ValleyReveal: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View { content.modifier(ValleyRevealEffect(phase: phase)) }
}

private struct ValleyRevealEffect: ViewModifier {
    let phase: TransitionPhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var moving: Bool { if case .willAppear = phase { !reduceMotion } else { false } }
    func body(content: Content) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .scaleEffect(moving ? 0.97 : (phase.isIdentity || reduceMotion ? 1 : 0.99))
            .offset(y: moving ? 6 : 0)
            .blur(radius: moving ? 3 : 0)
    }
}

/// Bottom-anchored arrivals (drawer, composer chip, new reflection): fade + 12 pt rise. Exit: fade.
struct ValleyRise: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View { content.modifier(ValleyRiseEffect(phase: phase)) }
}

private struct ValleyRiseEffect: ViewModifier {
    let phase: TransitionPhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var moving: Bool { if case .willAppear = phase { !reduceMotion } else { false } }
    func body(content: Content) -> some View {
        content.opacity(phase.isIdentity ? 1 : 0).offset(y: moving ? 12 : 0)
    }
}

extension Transition where Self == ValleyReveal { static var valleyReveal: ValleyReveal { .init() } }
extension Transition where Self == ValleyRise { static var valleyRise: ValleyRise { .init() } }

// MARK: - Press

/// Touch-down feedback for custom tiles and cards. Not for system bordered or glass buttons.
struct ValleyPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: ValleyMotion.Timing.press), value: configuration.isPressed)
    }
}
extension ButtonStyle where Self == ValleyPressStyle { static var valleyPress: ValleyPressStyle { .init() } }

// MARK: - Depth

/// A quiet warm wash for one hero card (Home > Today). Static and decorative. Never behind Scripture.
struct ValleyGlow: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let base = scheme == .dark ? Color(white: 0.11) : Color(red: 0.985, green: 0.975, blue: 0.97)
        let rose = base.mix(with: ValleyTheme.accent, by: 0.08)
        let amber = base.mix(with: .orange, by: 0.06)
        MeshGradient(width: 3, height: 3,
                     points: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.6, 0.4], [1, 0.5], [0, 1], [0.5, 1], [1, 1]],
                     colors: [rose, base, amber, base, base, base, base, base, rose])
            .accessibilityHidden(true)
    }
}

// MARK: - Tokens

extension ValleyTheme {
    /// Small secondary text (captions, copyright, meta). Light #636161: 5.8:1 on canvas, 6.2:1 on white.
    static let metaText = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .secondaryLabel : UIColor(red: 0x63/255, green: 0x61/255, blue: 0x61/255, alpha: 1) })
    /// Accent wash behind accent text. Keep at 8%: accentText falls under 4.5:1 at 12%.
    static let accentSoft = accent.opacity(0.08)
    /// System separator colour for thin dividers.
    static let hairline = Color(uiColor: .separator)
    /// Dark-mode card edge (the shadow vanishes there). Clear in light mode.
    static let cardStroke = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : .clear })
    /// Spacing scale in points (xxs 4 ... xl 32). `ValleyTheme.margin` (16) stays the screen margin.
    enum Space { static let xxs: CGFloat = 4, xs: CGFloat = 8, s: CGFloat = 12, m: CGFloat = 16, l: CGFloat = 24, xl: CGFloat = 32 }
}
