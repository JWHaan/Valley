import SwiftUI

/// One devotional segment (heading / paragraph / quote) in the primary language, optionally
/// paired with a secondary language: inline (translation under each paragraph) or parallel
/// (two columns). Paragraph-level pairing keeps both languages aligned without any
/// sentence-alignment data.
struct BilingualDevotionalCard: View {
    let segment: DevotionalSegment
    let primary: AppLang
    let secondary: AppLang?
    let mode: BilingualSettings.Mode

    @ScaledMetric(relativeTo: .body) private var lineSpacing: CGFloat = 7

    /// Only pair when the secondary text was actually written (not an English fallback).
    private var pairLang: AppLang? {
        guard let secondary, secondary != primary, segment.text.has(secondary) else { return nil }
        return secondary
    }

    var body: some View {
        switch (pairLang, mode) {
        case (let second?, .parallel):
            HStack(alignment: .top, spacing: 14) {
                block(primary, emphasis: true)
                Rectangle().fill(Color.secondary.opacity(0.2)).frame(width: 1)
                block(second, emphasis: true)
            }
        case (let second?, _):
            VStack(alignment: .leading, spacing: 10) {
                block(primary, emphasis: true)
                block(second, emphasis: false)
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) {
                        Capsule().fill(Color.accentColor.opacity(0.5)).frame(width: 3)
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        default:
            block(primary, emphasis: true)
        }
    }

    @ViewBuilder
    private func block(_ lang: AppLang, emphasis: Bool) -> some View {
        let text = segment.text.text(lang)
        switch segment.kind {
        case .heading:
            Text(text)
                .font(emphasis ? .title3.weight(.bold) : .headline)
                .foregroundStyle(emphasis ? .primary : .secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

        case .paragraph:
            Text(text)
                .font(emphasis ? .body : .callout)
                .lineSpacing(emphasis ? lineSpacing : lineSpacing * 0.7)
                .foregroundStyle(emphasis ? Color.primary.opacity(0.9) : .secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)

        case .quote:
            VStack(alignment: .leading, spacing: 8) {
                Text(text)
                    .font(.system(emphasis ? .title3 : .body, design: .serif).italic())
                    .lineSpacing(lineSpacing * 0.6)
                    .foregroundStyle(emphasis ? .primary : .secondary)
                if let ref = segment.reference {
                    Text(ref.label(lang))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color.accentColor.opacity(emphasis ? 0.08 : 0.04), in: .rect(cornerRadius: 14))
        }
    }
}

/// Discreet floating control: turn bilingual on/off, choose inline vs side-by-side, and
/// pick the second language. Defaults to the reader's heart language.
struct BilingualPill: View {
    let settings: BilingualSettings
    let profile: LanguageProfile
    let uiLang: AppLang

    var body: some View {
        let secondary = settings.secondary(for: profile)
        Menu {
            Picker(ReaderStrings.t(.bilingual, uiLang), selection: Binding(
                get: { settings.mode },
                set: { mode in withAnimation(.easeInOut(duration: 0.25)) { settings.mode = mode } }
            )) {
                Label(ReaderStrings.t(.off, uiLang), systemImage: "text.alignleft").tag(BilingualSettings.Mode.off)
                Label(ReaderStrings.t(.inline, uiLang), systemImage: "text.below.photo").tag(BilingualSettings.Mode.inline)
                Label(ReaderStrings.t(.parallel, uiLang), systemImage: "rectangle.split.2x1").tag(BilingualSettings.Mode.parallel)
            }
            Picker(ReaderStrings.t(.showIn, uiLang), selection: Binding(
                get: { secondary },
                set: { lang in
                    withAnimation(.easeInOut(duration: 0.25)) {
                        settings.secondaryOverride = lang
                        if settings.mode == .off { settings.mode = .inline }
                    }
                }
            )) {
                ForEach(AppLang.allCases.filter { $0 != profile.primary }) { lang in
                    Text(lang.displayName).tag(lang)
                }
            }
            .pickerStyle(.menu)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "character.bubble")
                Text(settings.mode == .off ? ReaderStrings.t(.bilingual, uiLang) : secondary.displayName)
                    .lineLimit(1)
            }
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundStyle(settings.mode == .off ? Color.primary : Color.white)
            .background {
                if settings.mode == .off {
                    Capsule().fill(.regularMaterial)
                } else {
                    Capsule().fill(Color.accentColor)
                }
            }
            .shadow(color: .black.opacity(0.1), radius: 8, y: 3)
        }
        .accessibilityLabel(ReaderStrings.t(.bilingual, uiLang))
    }
}
