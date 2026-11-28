import SwiftUI
import YouVersionPlatform

// Plan-reader honesty (PLAN W1-3).
// - A `.quote` with a reference is rendered from the licensed Bible (abbreviation + copyright).
//   If that cannot be shown, the plan's own text appears with the `unofficialQuote` label.
//   A `.quote` without a reference always carries the `unofficialQuote` label.
// - A `.paragraph` that quotes Scripture in running prose (contains “ or 「) carries the
//   `paraphraseNote` caption, since that text is the plan writer's rendering.
//   Known affected content (content is labelled here, never edited):
//   - Data/SeedPlanData.swift, Day 3 (ISA 43:1-3), paragraph `d3-p1` in en, zh-Hans, ms and ta
//     (each opens with “). It has no reference, so it gets the note but no Read button.
//   - PlanReader/meet-jesus-days-1-3.json: no `.paragraph` in days 1-3 contains “ or 「
//     (checked by grep); its Scripture is in `.quote` segments with references.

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

    /// The second language to pair with, if any.
    /// - A referenced quote comes from the licensed Bible, so it pairs whenever the second
    ///   language reads a different version (ms and en both read BSB, so they do not pair).
    /// - Everything else pairs only when the secondary text was actually written
    ///   (not an English fallback).
    private var pairLang: AppLang? {
        guard let secondary, secondary != primary else { return nil }
        if segment.kind == .quote, segment.reference != nil {
            return BibleService.versionId(for: secondary) != BibleService.versionId(for: primary) ? secondary : nil
        }
        return segment.text.has(secondary) ? secondary : nil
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
            VStack(alignment: .leading, spacing: 8) {
                Text(text)
                    .font(emphasis ? .body : .callout)
                    .lineSpacing(emphasis ? lineSpacing : lineSpacing * 0.7)
                    .foregroundStyle(emphasis ? Color.primary.opacity(0.9) : .secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                if Self.quotesScripture(text) {
                    Label(VerseActionStrings.t(.paraphraseNote, lang), systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                // One Read button per segment, on the primary block, in the reader's UI language.
                if lang == primary, let reference = segment.reference {
                    NavigationLink {
                        ReaderScreenView(initialRef: reference.passageRef)
                    } label: {
                        Label(VerseActionStrings.t(.readPassage, primary, reference.label(primary)), systemImage: "book")
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                }
            }

        case .quote:
            if let reference = segment.reference {
                LicensedQuoteBlock(reference: reference, lang: lang, planText: text,
                                   emphasis: emphasis, lineSpacing: lineSpacing)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text(text)
                        .font(.system(emphasis ? .title3 : .body, design: .serif).italic())
                        .lineSpacing(lineSpacing * 0.6)
                        .foregroundStyle(emphasis ? .primary : .secondary)
                    UnofficialQuoteLabel(lang: lang)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(Color.accentColor.opacity(emphasis ? 0.08 : 0.04), in: .rect(cornerRadius: 14))
            }
        }
    }

    /// True when prose contains an opening curly double quote or a CJK corner bracket,
    /// which is how the plans mark Scripture quoted inside a paragraph.
    private static func quotesScripture(_ text: String) -> Bool {
        text.contains("\u{201C}") || text.contains("\u{300C}")
    }
}

// MARK: - Quotes

/// A referenced quote, shown from the licensed Bible in `lang` with its abbreviation and copyright.
/// A deadline-bounded probe (`VerseText.plain`) decides whether the licensed text can be shown,
/// because the SDK placeholder does not report its phase to the parent. If it cannot (not
/// permitted, failed or timed out), the plan's own text appears with the `unofficialQuote`
/// label and a Try again button. The plan's text is never styled as the licensed text.
/// The licensed text is shown only with both its abbreviation (from version metadata, or
/// `LicensedVerseLoader.knownAbbreviation`) and its copyright line. If the copyright cannot be
/// loaded, the block falls back to the unofficial rendering, and Try again reloads the metadata too.
private struct LicensedQuoteBlock: View {
    let reference: ScriptureReference
    let lang: AppLang
    let planText: String
    let emphasis: Bool
    let lineSpacing: CGFloat

    private enum Source: Equatable { case checking, licensed, unofficial }

    @State private var source: Source = .checking
    @State private var abbr: String?
    @State private var copyright: String?
    /// The version `abbr` and `copyright` belong to, so a language change never keeps another version's lines.
    @State private var metaVersionId: Int?
    @State private var reloadToken = 0
    @ScaledMetric(relativeTo: .body) private var scriptureSize: CGFloat = 17

    private var abbrLabel: String {
        abbr ?? LicensedVerseLoader.knownAbbreviation(BibleService.versionId(for: lang)) ?? "—"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch source {
            case .checking, .licensed:
                licensed
            case .unofficial:
                unofficial
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.accentColor.opacity(emphasis ? 0.08 : 0.04), in: .rect(cornerRadius: 14))
        .task(id: "\(lang.rawValue)|\(reloadToken)") { await probe() }
    }

    @ViewBuilder private var licensed: some View {
        if !BibleService.hasNativeVersion(for: lang) {
            // e.g. Malay: no licensed Malay Bible yet, so the passage below is BSB.
            Label(VerseActionStrings.t(.noLicensed, lang, lang.displayName, abbrLabel), systemImage: "info.circle")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        let bref = BibleService.bibleReference(reference.passageRef, lang: lang)
        let opts = BibleTextOptions(fontSize: scriptureSize, renderHeadlines: false, renderVerseNumbers: false)
        let abbr = abbrLabel
        BibleTextView(bref,
                      textOptions: opts,
                      selectedVerses: .constant([]),
                      placeholder: { phase in
                          AnyView(VersePlaceholder(phase: phase, versionLabel: abbr, lang: lang,
                                                   onRetry: { reloadToken += 1 }))
                      })
            .id("\(bref)|\(reloadToken)|\(scriptureSize)")
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: "\(reference.label(lang)) · \(abbrLabel)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            if let copyright {
                Text(verbatim: copyright)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var unofficial: some View {
        Text(planText)
            .font(.system(emphasis ? .title3 : .body, design: .serif).italic())
            .lineSpacing(lineSpacing * 0.6)
            .foregroundStyle(.primary)
        Text(verbatim: reference.label(lang))
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
        UnofficialQuoteLabel(lang: lang)
        RetryButton(lang: lang) {
            source = .checking
            reloadToken += 1
        }
    }

    /// Probes the passage text and loads the version metadata in parallel. The licensed source is
    /// chosen only when the text is available and the abbreviation and copyright are both known.
    private func probe() async {
        let l = lang, token = reloadToken
        let versionId = BibleService.versionId(for: l)
        let ref = reference.passageRef
        async let outcome = VerseText.plain(ref, lang: l)
        async let a = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.abbreviation(for: l)
        }
        async let c = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.copyrightCaption(for: l)
        }
        let (text, loadedAbbr, loadedCopyright) = await (outcome, a, c)
        guard !Task.isCancelled, l == lang, token == reloadToken else { return }
        if metaVersionId != versionId {
            abbr = nil
            copyright = nil
            metaVersionId = versionId
        }
        if let loadedAbbr, !loadedAbbr.isEmpty { abbr = loadedAbbr }
        if let loadedCopyright, !loadedCopyright.isEmpty { copyright = loadedCopyright }
        let hasAbbr = abbr != nil || LicensedVerseLoader.knownAbbreviation(versionId) != nil
        switch text {
        case .text where hasAbbr && copyright != nil: source = .licensed
        case .text, .notPermitted, .unavailable, .timedOut: source = .unofficial
        }
    }
}

/// "Unofficial rendering · not from a licensed Bible", under any plan-supplied Scripture text.
private struct UnofficialQuoteLabel: View {
    let lang: AppLang

    var body: some View {
        Label(VerseActionStrings.t(.unofficialQuote, lang), systemImage: "info.circle")
            .font(.caption)
            .foregroundStyle(.secondary)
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
