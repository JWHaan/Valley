//
//  PeekSheetView.swift
//  BridgeWord
//
//  Owner: Jiawei (W1-2 extracted PeekContent)
//
//  The same verse in the reader's other language, from a licensed version, without
//  touching the reader behind it.
//
//  - PeekContent (PLAN 2.9) is the reusable body. VerseTranslatePane embeds it below the
//    selected verse for a `.licensed` target; PeekSheetView wraps it in its own sheet.
//  - Header: localized reference + version abbreviation, e.g. "罗马书 8:28 · CSBS"
//  - Body: heart-language verse (large), primary-language verse (small, below), each with
//    its own VersePlaceholder (loading, "Still working…", failed + Try again, not permitted)
//  - Prev / Next (buttons or horizontal swipe), ±2 verses context, Copy both
//  - Copyright caption for the heart-language version
//
//  Only licensed text is shown or copied here. Machine translation never appears in Peek.
//

import SwiftUI
import UIKit
import YouVersionPlatform

// MARK: - PeekSheetView (thin wrapper, unchanged init)

struct PeekSheetView: View {
    /// The verse that was tapped in the reader.
    let ref: PassageRef

    @Environment(LanguageProfileStore.self) private var profileStore
    @Environment(\.dismiss) private var dismiss

    init(ref: PassageRef) {
        self.ref = ref
    }

    var body: some View {
        let profile = profileStore.profile
        let primary = profile.primary
        NavigationStack {
            ScrollView {
                PeekContent(ref: ref, primary: primary, heart: profile.effectiveHeart ?? primary)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(.secondary)
                            .font(.title3)
                    }
                    .accessibilityLabel(ShellStrings.t(.close, primary))
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
}

// MARK: - PeekContent

struct PeekContent: View {
    let ref: PassageRef
    let primary: AppLang
    let heart: AppLang

    /// Current single verse (moves with Prev / Next, independent of the reader).
    @State private var current: PassageRef
    @State private var showsContext = false
    @State private var stepDirection: Edge = .trailing
    @State private var meta: PeekMeta?
    @State private var header: PeekHeader?
    @State private var copyState: PeekCopyState = .idle
    @State private var heartReload = 0
    @State private var primaryReload = 0
    @ScaledMetric(relativeTo: .body) private var headingScriptureSize: CGFloat = 21
    @ScaledMetric(relativeTo: .body) private var compactScriptureSize: CGFloat = 15

    private static let contextVerses = 2

    init(ref: PassageRef, primary: AppLang, heart: AppLang) {
        self.ref = ref
        self.primary = primary
        self.heart = heart
        _current = State(initialValue: Self.singleVerse(of: ref))
    }

    /// UI language (ground rule 6).
    private var lang: AppLang { primary }

    /// Metadata for the version pair and chapter currently shown (nil until loaded, or stale).
    private var metaKey: String { "\(heart.rawValue)|\(primary.rawValue)|\(ref.bookId).\(ref.chapter)" }
    private var currentMeta: PeekMeta? { meta?.key == metaKey ? meta : nil }

    private var heartAbbr: String { currentMeta?.heartAbbr ?? "—" }
    private var primaryAbbr: String { currentMeta?.primaryAbbr ?? "—" }
    private var verseCount: Int? { currentMeta?.verseCount }

    /// What we actually render: the current verse, or ±2 verses around it.
    private var displayedRef: PassageRef {
        showsContext ? current.expanded(by: Self.contextVerses, maxVerse: verseCount) : current
    }

    private var headerKey: String { "\(displayedRef.id)|\(heart.rawValue)" }

    /// Localized label for exactly the passage on screen; never a previous verse's label.
    private var headerLabel: String {
        if let header, header.ref == displayedRef, header.lang == heart { return header.text }
        return displayedRef.label(in: heart)
    }

    private var canGoBack: Bool { (current.verseStart ?? 1) > 1 }
    private var canGoForward: Bool {
        guard let verseCount, let verse = current.verseStart else { return true }
        return verse < verseCount
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(verbatim: "\(headerLabel) · \(heartAbbr)")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 20) {
                heartText
                Divider()
                primaryText
            }
            .id(displayedRef) // drives the slide transition between verses
            .transition(.asymmetric(
                insertion: .move(edge: stepDirection).combined(with: .opacity),
                removal: .opacity
            ))

            if let caption = currentMeta?.copyright {
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            controls
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .simultaneousGesture(swipeGesture)
        .onChange(of: ref) { _, newRef in
            // A new tapped verse always starts on that verse, without context.
            showsContext = false
            current = Self.singleVerse(of: newRef)
        }
        .task(id: metaKey) { await loadMeta() }
        .task(id: headerKey) { await loadHeader() }
    }

    // MARK: Text

    private var heartText: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(heart.displayName, systemImage: "heart.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .labelStyle(.titleAndIcon)

            let bref = BibleService.bibleReference(displayedRef, lang: heart)
            let abbr = heartAbbr
            BibleTextView(bref,
                          // Note: SDK lineSpacing is a multiplier of fontSize (default 0.4), not points.
                          textOptions: BibleTextOptions(fontSize: headingScriptureSize, lineSpacing: 0.5, renderHeadlines: false),
                          selectedVerses: .constant([]),
                          placeholder: { phase in
                              AnyView(VersePlaceholder(phase: phase, versionLabel: abbr, lang: lang,
                                                       onRetry: { heartReload += 1 }))
                          },
                          // With context on, dim the surrounding verses so the tapped one stands out.
                          focusedReference: showsContext ? BibleService.bibleReference(current, lang: heart) : nil)
                .id("\(bref)|\(heartReload)|\(headingScriptureSize)")
        }
    }

    private var primaryText: some View {
        VStack(alignment: .leading, spacing: 8) {
            // The language of the text actually shown (Malay readers see BSB, which is English).
            Text(verbatim: "\(sourceLanguage(forReading: primary).displayName) · \(primaryAbbr)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            let bref = BibleService.bibleReference(displayedRef, lang: primary)
            let abbr = primaryAbbr
            BibleTextView(bref,
                          textOptions: BibleTextOptions(fontSize: compactScriptureSize, textColor: .secondary, renderHeadlines: false),
                          selectedVerses: .constant([]),
                          placeholder: { phase in
                              AnyView(VersePlaceholder(phase: phase, versionLabel: abbr, lang: lang,
                                                       onRetry: { primaryReload += 1 }))
                          },
                          focusedReference: showsContext ? BibleService.bibleReference(current, lang: primary) : nil)
                .id("\(bref)|\(primaryReload)|\(compactScriptureSize)")
        }
    }

    // MARK: Controls

    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                previousButton
                contextButton
                Spacer(minLength: 0)
                copyButton
                nextButton
            }
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    previousButton
                    contextButton
                    Spacer(minLength: 0)
                    nextButton
                }
                copyButton
            }
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
    }

    private var previousButton: some View {
        Button {
            step(-1)
        } label: {
            Image(systemName: "chevron.left")
                .frame(minWidth: 22, minHeight: 22)
        }
        .disabled(!canGoBack)
        .accessibilityLabel(VerseActionStrings.t(.previousVerse, lang))
    }

    private var nextButton: some View {
        Button {
            step(1)
        } label: {
            Image(systemName: "chevron.right")
                .frame(minWidth: 22, minHeight: 22)
        }
        .disabled(!canGoForward)
        .accessibilityLabel(VerseActionStrings.t(.nextVerse, lang))
    }

    private var contextButton: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                showsContext.toggle()
            }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            Label {
                Text(verbatim: "±\(Self.contextVerses)")
            } icon: {
                Image(systemName: "text.alignleft")
            }
            .font(.subheadline.weight(.medium))
            .fixedSize()
        }
        .accessibilityLabel(showsContext
                            ? PeekStrings.t(.hideContext, lang)
                            : PeekStrings.t(.showContext, lang, Self.contextVerses))
        .accessibilityAddTraits(showsContext ? .isSelected : [])
        .tint(showsContext ? .accentColor : .secondary)
    }

    private var copyButton: some View {
        Button {
            Task { await copyBoth() }
        } label: {
            HStack(spacing: 6) {
                switch copyState {
                case .copying:
                    ProgressView()
                        .controlSize(.small)
                    Text(VerseActionStrings.t(.copyBoth, lang))
                case .idle:
                    Image(systemName: "doc.on.doc")
                    Text(VerseActionStrings.t(.copyBoth, lang))
                case .copied:
                    Image(systemName: "checkmark")
                    Text(VerseActionStrings.t(.copied, lang))
                case .failed:
                    Image(systemName: "exclamationmark.triangle")
                    Text(ShellStrings.failure(lang))
                }
            }
            .font(.subheadline.weight(.medium))
            .contentTransition(.symbolEffect(.replace))
        }
        .disabled(copyState == .copying)
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let dx = value.translation.width
                // Only react to clearly horizontal swipes so vertical scrolls and sheet drags still work.
                guard abs(dx) > 60, abs(dx) > abs(value.translation.height) * 1.5 else { return }
                if dx < 0, canGoForward { step(1) }
                if dx > 0, canGoBack { step(-1) }
            }
    }

    private func step(_ offset: Int) {
        stepDirection = offset > 0 ? .trailing : .leading
        withAnimation(.spring(response: 0.32, dampingFraction: 0.9)) {
            current = current.stepped(by: offset, maxVerse: verseCount)
        }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    // MARK: Loading (every await bounded by withDeadline; fallbacks per ground rule 9)

    private func loadMeta() async {
        let key = metaKey
        let h = heart, p = primary, book = ref.bookId, chapter = ref.chapter
        async let heartAbbr = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.abbreviation(for: h)
        }
        async let primaryAbbr = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.abbreviation(for: p)
        }
        async let copyright = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.copyrightCaption(for: h)
        }
        async let count = withDeadline(VerseTiming.deadline) { () async -> Int? in
            await BibleService.verseCount(bookId: book, chapter: chapter, lang: h)
        }
        let loaded = PeekMeta(key: key,
                              heartAbbr: await heartAbbr,
                              primaryAbbr: await primaryAbbr,
                              copyright: await copyright,
                              verseCount: await count)
        guard !Task.isCancelled, key == metaKey else { return }
        meta = loaded
    }

    private func loadHeader() async {
        let shown = displayedRef
        let h = heart
        let label = await withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.localizedLabel(for: shown, lang: h)
        }
        guard !Task.isCancelled, shown == displayedRef, h == heart else { return }
        // localizedLabel falls back to the USFM label ("ROM 8:28") on failure; prefer our own names then.
        let text: String
        if let label, !label.isEmpty, label != shown.usfmLabel {
            text = label
        } else {
            text = shown.label(in: h)
        }
        header = PeekHeader(ref: shown, lang: h, text: text)
    }

    // MARK: Copy both (licensed text only)

    /// Copies e.g.
    ///   罗马书 8:28 (CSBS)
    ///   我们也知道……
    ///
    ///   Romans 8:28 (BSB)
    ///   And we know that……
    private func copyBoth() async {
        guard copyState != .copying else { return }
        let shown = displayedRef
        let h = heart, p = primary
        let knownHeartAbbr = currentMeta?.heartAbbr
        let knownPrimaryAbbr = currentMeta?.primaryAbbr
        withAnimation { copyState = .copying }

        let text = await withDeadline(VerseTiming.deadline) { () async -> String? in
            async let heartPassage = try? BibleService.passageText(shown, lang: h)
            async let primaryPassage = try? BibleService.passageText(shown, lang: p)
            async let heartAbbr = BibleService.abbreviation(for: h)
            async let primaryAbbr = BibleService.abbreviation(for: p)
            let (hp, pp, ha, pa) = await (heartPassage, primaryPassage, heartAbbr, primaryAbbr)
            // "Copy both" copies both or nothing.
            guard let hp, let pp else { return nil }
            return [peekCopyBlock(hp, abbreviation: ha ?? knownHeartAbbr),
                    peekCopyBlock(pp, abbreviation: pa ?? knownPrimaryAbbr)]
                .joined(separator: "\n\n")
        }

        guard let text, !text.isEmpty else {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            withAnimation { copyState = .failed }
            try? await Task.sleep(for: .seconds(2))
            if copyState == .failed { withAnimation { copyState = .idle } }
            return
        }

        UIPasteboard.general.string = text
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation { copyState = .copied }
        try? await Task.sleep(for: .seconds(1.5))
        if copyState == .copied { withAnimation { copyState = .idle } }
    }

    private static func singleVerse(of ref: PassageRef) -> PassageRef {
        // Peek always works on one verse at a time.
        PassageRef(bookId: ref.bookId, chapter: ref.chapter, verse: ref.verseStart ?? 1)
    }
}

// MARK: - Private helpers

private struct PeekMeta: Equatable {
    let key: String
    let heartAbbr: String?
    let primaryAbbr: String?
    let copyright: String?
    let verseCount: Int?
}

private struct PeekHeader: Equatable {
    let ref: PassageRef
    let lang: AppLang
    let text: String
}

private enum PeekCopyState: Equatable {
    case idle, copying, copied, failed
}

/// "Romans 8:28 (BSB)\nAnd we know that…". The abbreviation is omitted only if it never loaded.
private func peekCopyBlock(_ passage: BibleService.PassageText, abbreviation: String?) -> String {
    let version = abbreviation.map { " (\($0))" } ?? ""
    return "\(passage.reference)\(version)\n\(passage.content.trimmingCharacters(in: .whitespacesAndNewlines))"
}

// ms/ta: UNREVIEWED machine-drafted, needs a native reader
/// Peek-only accessibility strings that VerseActionStrings does not carry.
private enum PeekStrings {
    enum Key { case showContext, hideContext }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .showContext:
            [.en: "Show %d verses either side", .zhHans: "显示前后各 %d 节", .ms: "Tunjuk %d ayat di setiap sisi", .ta: "இருபுறமும் %d வசனங்களைக் காட்டு"]
        case .hideContext:
            [.en: "Hide surrounding verses", .zhHans: "隐藏前后经文", .ms: "Sembunyikan ayat sekeliling", .ta: "சுற்றியுள்ள வசனங்களை மறை"]
        }
    }
}
