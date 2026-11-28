//
//  VerseActionSheet.swift
//  Valley
//
//  The sheet that opens when a verse is tapped in ReaderScreenView (PLAN W1-1, F1).
//  Small detent: the "Selected:" line, the highlight colour row and one sideways row of
//  action tiles. Panes (other language, Compare, Image, Note, Pray) push inside the
//  sheet's own NavigationStack at a taller detent, so the reader keeps its place.
//
//  Honesty: Copy and Share only ever carry the licensed text of the version being read
//  (VerseText), with its abbreviation. Machine translation lives only in the study-aid
//  pane behind the other-language tile. One-language readers see no language tile.
//

import SwiftUI
import UIKit
import YouVersionPlatform

/// Routes pushed inside the verse sheet.
private enum VerseSheetRoute: Hashable {
    case other, compare, image, note, pray
}

struct VerseActionSheet: View {
    let ref: PassageRef
    let onClose: () -> Void

    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    @Environment(AppRouter.self) private var router
    @Environment(LibraryStore.self) private var library

    @State private var path: [VerseSheetRoute] = []
    @State private var selectedDetent: PresentationDetent = .height(210)

    /// Localized reference label, kept with the ref it was loaded for.
    @State private var loadedLabel: Keyed<String>?
    /// Abbreviation of the version being read (`lang`).
    @State private var abbreviation: AbbreviationState = .loading
    /// Licensed text and share URL for Copy and Share, kept with the ref they were loaded for.
    @State private var payload: Keyed<SharePayload>?
    /// Title flip after Copy ("Copied" / "Copied reference") and the timer that resets it.
    @State private var copyNotice: CopyNotice?
    @State private var copyFlash = 0
    /// True while tiles sit off screen to the trailing side; drives the row's fade-out hint.
    @State private var tilesContinue = true

    init(ref: PassageRef, onClose: @escaping () -> Void) {
        self.ref = ref
        self.onClose = onClose
    }

    // MARK: Derived

    private static var smallDetent: PresentationDetent { .height(210) }
    /// Leading inset shared by the "Selected:" line, the highlight tray and the first tile.
    private static let textInset: CGFloat = 23

    private var profile: LanguageProfile { languages.profile }
    private var lang: AppLang { profile.primary }
    private var target: TranslateTarget { TranslateTarget.resolve(for: profile) }
    private var versionId: Int { BibleService.versionId(for: lang) }

    /// The action row is a strip; a pushed pane needs room. The current height stays in the set
    /// so the sheet has a valid height during a push or pop, before `.task(id: path)` moves it.
    private var detents: Set<PresentationDetent> {
        let base: Set<PresentationDetent> = path.isEmpty ? [Self.smallDetent] : [.medium, .large]
        return base.union([selectedDetent])
    }

    /// The height a pane opens at. The licensed pane stacks both versions plus two copyright
    /// lines, so it needs .large; the study-aid pane fits at .medium.
    private func detent(for route: VerseSheetRoute) -> PresentationDetent {
        if route == .other, case .studyAid = target { return .medium }
        return .large
    }

    /// "Romans 8:28": the loaded label for this ref, else the local book-name table.
    private var referenceLabel: String {
        if let loadedLabel, loadedLabel.ref == ref { return loadedLabel.value }
        return ref.label(in: lang)
    }

    /// Shown in the "Selected:" line: "—" while loading, then the loaded or known abbreviation.
    private var displayedAbbreviation: String {
        switch abbreviation {
        case .loading: "—"
        case .loaded(let abbr): abbr
        case .failed: Self.knownAbbreviation(versionId) ?? "—"
        }
    }

    /// The abbreviation licensed text is copied or shared with. nil means "do not attach text".
    private var attributionAbbreviation: String? {
        if case .loaded(let abbr) = abbreviation { return abbr }
        return Self.knownAbbreviation(versionId)
    }

    /// "Romans 8:28 · BSB".
    private var selectionLabel: String { "\(referenceLabel) · \(displayedAbbreviation)" }

    /// The current ref's payload, or nil while it is still loading.
    private var currentPayload: SharePayload? {
        guard let payload, payload.ref == ref else { return nil }
        return payload.value
    }

    private var isPayloadLoading: Bool { currentPayload == nil }

    private var isMember: Bool { group.member(languages.currentMemberId) != nil }

    // MARK: Body

    var body: some View {
        NavigationStack(path: $path) {
            actionsRoot
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: VerseSheetRoute.self) { route in
                    destination(for: route)
                }
        }
        .presentationDetents(detents, selection: $selectedDetent)
        .presentationBackgroundInteraction(.enabled(upThrough: Self.smallDetent))
        .presentationCornerRadius(ValleyTheme.sheetCornerRadius)
        .presentationDragIndicator(.visible)
        .task(id: path) {
            // A height change made while the push or pop is animating is dropped (Compare stayed
            // at the strip's 210 pt), so the new height is applied once the transition is over.
            let next = path.last.map(detent(for:)) ?? Self.smallDetent
            guard next != selectedDetent else { return }
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            selectedDetent = next
        }
        .onChange(of: ref) { _, _ in
            // A new verse always shows its action row.
            path = []
            selectedDetent = Self.smallDetent
            copyNotice = nil
        }
        .task(id: lang) { await loadAbbreviation() }
        .task(id: ref.id) { await loadLabel() }
        .task(id: ref.id) { await loadPayload() }
        .task(id: copyFlash) {
            guard copyNotice != nil else { return }
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { copyNotice = nil }
        }
    }

    // MARK: Small-detent content

    private var actionsRoot: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 10) {
                selectedLine
                HighlightColorTray(ref: ref, versionId: versionId)
                    .padding(.horizontal, Self.textInset)
                tileRow
            }
            .padding(.top, 18)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var selectedLine: some View {
        HStack(spacing: 8) {
            Text(VerseActionStrings.t(.selected, lang, selectionLabel))
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ShellStrings.t(.close, lang))
        }
        .padding(.leading, Self.textInset)
        .padding(.trailing, 12)
    }

    private var tileRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                otherLanguageTile
                highlightTile
                copyTile
                shareTile
                VerseActionTile(symbol: "photo", title: VerseActionStrings.t(.image, lang)) {
                    push(.image)
                }
                VerseActionTile(symbol: "note.text", title: VerseActionStrings.t(.note, lang)) {
                    push(.note)
                }
                saveTile
                VerseActionTile(symbol: "rectangle.split.2x1", title: VerseActionStrings.t(.compare, lang)) {
                    push(.compare)
                }
                VerseActionTile(symbol: "hands.sparkles", title: VerseActionStrings.t(.pray, lang)) {
                    push(.pray)
                }
                if isMember {
                    VerseActionTile(symbol: "text.bubble",
                                    title: VerseActionStrings.t(.reflect, lang),
                                    hint: VerseActionStrings.t(.reflectHint, lang)) {
                        let reflected = ref
                        onClose()
                        router.startReflection(on: reflected)
                    }
                }
            }
            .scrollTargetLayout()
        }
        // The first tile lines up with the "Selected:" line, and a swipe settles tile by tile.
        .contentMargins(.horizontal, Self.textInset, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.visibleRect.maxX < geometry.contentSize.width - 1
        } action: { _, hasMore in
            tilesContinue = hasMore
        }
        // The last visible tile fades out while more tiles wait off screen, so the row reads as scrollable.
        .mask {
            LinearGradient(stops: [.init(color: .black, location: 0),
                                   .init(color: .black, location: 0.88),
                                   .init(color: tilesContinue ? .clear : .black, location: 1)],
                           startPoint: .leading, endPoint: .trailing)
                .valleyAnimation(ValleyMotion.quick, value: tilesContinue)
        }
    }

    // MARK: Tiles

    /// Only for bilingual readers with something different to show; one-language readers get nothing.
    @ViewBuilder private var otherLanguageTile: some View {
        switch target {
        case .none:
            EmptyView()
        case .licensed(let other):
            VerseActionTile(symbol: "book.closed",
                            title: other.displayName,
                            hint: VerseActionStrings.t(.readIn, lang, other.displayName)) {
                push(.other)
            }
        case .studyAid:
            VerseActionTile(symbol: "translate",
                            title: VerseActionStrings.t(.translate, lang),
                            hint: VerseActionStrings.t(.studyAidLabel, lang)) {
                push(.other)
            }
        }
    }

    private var highlightTile: some View {
        let current = library.highlightColor(for: ref, versionId: versionId)
        return VerseActionTile(symbol: "highlighter",
                               title: VerseActionStrings.t(current == nil ? .highlight : .removeHighlight, lang)) {
            library.setHighlight(ref, versionId: versionId, color: current == nil ? .yellow : nil)
        }
    }

    private var copyTile: some View {
        let title: String = switch copyNotice {
        case .copied: VerseActionStrings.t(.copied, lang)
        case .copiedReference: VerseActionStrings.t(.copiedReference, lang)
        case nil: VerseActionStrings.t(.copy, lang)
        }
        return VerseActionTile(symbol: "doc.on.doc",
                               title: title,
                               isLoading: isPayloadLoading,
                               loadingValue: ShellStrings.t(.loading, lang)) {
            copyVerse()
        }
    }

    @ViewBuilder private var shareTile: some View {
        let title = VerseActionStrings.t(.share, lang)
        if let payload = currentPayload {
            ShareLink(item: shareString(for: payload)) {
                VerseActionTileLabel(symbol: "square.and.arrow.up", title: title, isLoading: false)
            }
            .buttonStyle(.valleyPress)
            .accessibilityLabel(title)
        } else {
            VerseActionTile(symbol: "square.and.arrow.up",
                            title: title,
                            isLoading: true,
                            loadingValue: ShellStrings.t(.loading, lang)) {}
        }
    }

    private var saveTile: some View {
        let saved = library.isSaved(ref, versionId: versionId)
        return VerseActionTile(symbol: saved ? "bookmark.fill" : "bookmark",
                               title: VerseActionStrings.t(saved ? .saved : .save, lang),
                               isSelected: saved) {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            library.toggleSaved(ref, versionId: versionId)
        }
    }

    // MARK: Navigation

    private func push(_ route: VerseSheetRoute) {
        // The height follows in `.onChange(of: path)`.
        path.append(route)
    }

    private func popRoute() {
        if !path.isEmpty { path.removeLast() }
    }

    @ViewBuilder private func destination(for route: VerseSheetRoute) -> some View {
        switch route {
        case .other:
            VerseTranslatePane(ref: ref, target: target)
        case .compare:
            VerseComparePane(ref: ref)
        case .image:
            VerseImageSheet(ref: ref, lang: lang, onDone: popRoute)
        case .note:
            NoteEditorSheet(ref: ref,
                            versionId: versionId,
                            noteId: library.note(for: ref, versionId: versionId)?.id,
                            onDone: popRoute)
        case .pray:
            PrayerComposerSheet(verseRef: ref, onDone: popRoute)
        }
    }

    // MARK: Copy and Share

    private func copyVerse() {
        guard let payload = currentPayload else { return }
        // Without licensed text (unavailable, timed out or not permitted) this copies the reference only.
        let hasText = payload.text != nil && attributionAbbreviation != nil
        UIPasteboard.general.string = shareString(for: payload, includesLink: false)
        copyNotice = hasText ? .copied : .copiedReference
        let announcement = VerseActionStrings.t(hasText ? .copied : .copiedReference, lang)
        if hasText { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        copyFlash += 1
        UIAccessibility.post(notification: .announcement, argument: announcement)
    }

    /// Licensed text with attribution (and link for Share); the reference and link when there is no text.
    private func shareString(for payload: SharePayload, includesLink: Bool = true) -> String {
        VerseShareText.string(text: payload.text, reference: referenceLabel,
                              abbreviation: attributionAbbreviation, url: payload.url,
                              includesLink: includesLink)
    }

    // MARK: Loading (every await is bounded; every write checks cancellation and the ref)

    private func loadAbbreviation() async {
        let startLang = lang
        abbreviation = .loading
        let loaded: String? = await withDeadline(VerseTiming.deadline) {
            await BibleService.abbreviation(for: startLang)
        }
        guard !Task.isCancelled, startLang == lang else { return }
        if let loaded, !loaded.isEmpty {
            abbreviation = .loaded(loaded)
        } else {
            abbreviation = .failed
        }
    }

    private func loadLabel() async {
        let startRef = ref
        let startLang = lang
        // Malay reads BSB, whose server label is English; the local table keeps the UI language.
        guard BibleService.hasNativeVersion(for: startLang) else { return }
        let loaded: String? = await withDeadline(VerseTiming.deadline) {
            await BibleService.localizedLabel(for: startRef, lang: startLang)
        }
        guard !Task.isCancelled, startRef == ref, startLang == lang else { return }
        // localizedLabel falls back to "ROM 8:28" when offline; the local table reads better.
        if let loaded, !loaded.isEmpty, loaded != startRef.usfmLabel {
            loadedLabel = Keyed(ref: startRef, value: loaded)
        }
    }

    private func loadPayload() async {
        let startRef = ref
        let startLang = lang
        let bref = BibleService.bibleReference(startRef, lang: startLang)
        async let outcome = VerseText.plain(startRef, lang: startLang)
        async let url: URL? = withDeadline(VerseTiming.deadline) {
            await BibleService.version(for: startLang)?.shareUrl(reference: bref)
        }
        let text: String?
        if case .text(let value) = await outcome { text = value } else { text = nil }
        let shareURL = await url
        guard !Task.isCancelled, startRef == ref, startLang == lang else { return }
        payload = Keyed(ref: startRef, value: SharePayload(text: text, url: shareURL))
    }

    /// Real abbreviations of the versions BibleService maps to (verified 28 Nov 2026, see
    /// BibleService header). Used only when the live lookup fails, so attribution never drops.
    private static func knownAbbreviation(_ versionId: Int) -> String? {
        switch versionId {
        case 3034: "BSB"
        case 43: "CSBS"
        case 1899: "IRVTam"
        default: nil
        }
    }
}

// MARK: - Copy / Share text

/// The one Copy / Share format for a verse, used by this sheet and the inline reader's drawer.
/// With licensed text: "text\n— Romans 8:28 · BSB" (plus the link when `includesLink`).
/// Without text: "Romans 8:28 · BSB" (or "—" for an unknown abbreviation) plus the link.
enum VerseShareText {
    static func string(text: String?, reference: String, abbreviation: String?,
                       url: URL?, includesLink: Bool) -> String {
        var lines: [String]
        if let text, let abbreviation {
            lines = [text, "— \(reference) · \(abbreviation)"]
            if includesLink, let url { lines.append(url.absoluteString) }
        } else {
            lines = ["\(reference) · \(abbreviation ?? "—")"]
            if let url { lines.append(url.absoluteString) }
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Private helpers

/// A value remembered together with the ref it belongs to, so a late write never shows on another verse.
private struct Keyed<Value> {
    let ref: PassageRef
    let value: Value
}

private enum AbbreviationState: Equatable {
    case loading, loaded(String), failed
}

/// What Copy and Share carry. `text` is nil when the licensed text is unavailable,
/// timed out or not permitted; `url` is nil when the version could not be loaded.
private struct SharePayload {
    let text: String?
    let url: URL?
}

private enum CopyNotice {
    case copied, copiedReference
}

/// One tile in the action row: icon over a short title on a rounded grey fill.
private struct VerseActionTile: View {
    let symbol: String
    let title: String
    var hint: String?
    var isLoading = false
    var loadingValue: String?
    var isSelected = false
    let action: () -> Void

    init(symbol: String,
         title: String,
         hint: String? = nil,
         isLoading: Bool = false,
         loadingValue: String? = nil,
         isSelected: Bool = false,
         action: @escaping () -> Void) {
        self.symbol = symbol
        self.title = title
        self.hint = hint
        self.isLoading = isLoading
        self.loadingValue = loadingValue
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            VerseActionTileLabel(symbol: symbol, title: title, isLoading: isLoading)
        }
        .buttonStyle(.valleyPress)
        .disabled(isLoading)
        .accessibilityLabel(title)
        .accessibilityHint(hint ?? "")
        .accessibilityValue(isLoading ? (loadingValue ?? "") : "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct VerseActionTileLabel: View {
    let symbol: String
    let title: String
    let isLoading: Bool

    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 18

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                // The icon keeps its place while loading, so the tile does not change size.
                // A fixed icon box keeps every tile's icon and label on the same baselines.
                Image(systemName: symbol)
                    .font(.system(size: iconSize))
                    .frame(width: iconSize * 1.3, height: iconSize * 1.3)
                    .opacity(isLoading ? 0 : 1)
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            Text(title)
                .font(.footnote.weight(.medium))
                .lineLimit(1)
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(minWidth: 64, minHeight: ValleyTheme.actionTileHeight)
        .background(
            RoundedRectangle(cornerRadius: ValleyTheme.actionTileRadius, style: .continuous)
                .fill(ValleyTheme.actionTileFill)
        )
        .contentShape(RoundedRectangle(cornerRadius: ValleyTheme.actionTileRadius, style: .continuous))
        .opacity(isLoading ? 0.7 : 1)
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            VerseActionSheet(ref: .demoPassage, onClose: {})
        }
        .environment(LanguageProfileStore())
        .environment(GroupStore())
        .environment(AppRouter())
        .environment(LibraryStore())
}
