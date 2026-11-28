import SwiftUI
import YouVersionPlatform

// OWNER: Kynaston.
//
// The bar that slides up when you tap a verse, rebuilt to match the YouVersion SDK's own
// `BibleReaderDrawer` (the one the standard YouVersion reader shows): a grabber, then a
// horizontally scrolling row of rounded tiles — the six YouVersion highlight colours, Copy and
// Share — plus one extra tile in the same style: Peek (the verse in your heart language).
//
// Sizes, colours, the six highlight hexes and the checkmark image are taken from the SDK
// (YouVersionPlatformReader/Components/BibleReaderDrawer.swift and ReaderThemes.swift).

struct VerseActionDrawer: View {
    let selection: Set<BibleReference>
    let uiLang: AppLang
    /// Peek tile: "Peek in 简体中文", or nil to hide it.
    let peekTitle: String?
    let isPeekOpen: Bool
    let share: (url: URL, title: String)?
    let onPeek: () -> Void
    let onCopy: () -> Void
    let onAddColor: (String) -> Void
    let onRemoveColor: (String) -> Void
    /// Opens Valley's full verse sheet (Translate, Compare, Note, Save, Pray, Listen).
    var onMore: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme

    /// YouVersion's highlight palette, in its order.
    static let highlightHexes = ["ffec5b", "b4ffc1", "bbf4ff", "ffdca7", "ffcff8", "dfdcff"]
    private let buttonHeight: CGFloat = 55
    private let darkModeHighlightOpacity = 0.2

    private var isDark: Bool { colorScheme == .dark }
    // ReaderThemes.swift colours.
    private var canvas: Color { isDark ? Color(hex: "121212") : Color(hex: "ffffff") }
    private var surfaceTertiary: Color { isDark ? Color(hex: "353333") : Color(hex: "EDEBEB") }
    private var textPrimary: Color { isDark ? Color(hex: "ffffff") : Color(hex: "121212") }
    private var textMuted: Color { isDark ? Color(hex: "bfbdbd") : Color(hex: "636161") }

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            Rectangle()
                .frame(width: 30, height: 2)
                .padding(.top, 4)
                .padding(.bottom, 8)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    if let peekTitle {
                        tile(imageName: isPeekOpen ? "eye.slash" : "eye",
                             text: isPeekOpen ? InlinePeekStrings.t(.hide, uiLang) : peekTitle,
                             action: onPeek)
                    }
                    highlightColorButtons
                    tile(imageName: "square.on.square", text: InlinePeekStrings.t(.copy, uiLang), action: onCopy)
                    if let share {
                        ShareLink(item: share.url, message: Text(share.title)) {
                            tileLabel(imageName: "square.and.arrow.up", text: InlinePeekStrings.t(.share, uiLang))
                        }
                    }
                    if let onMore {
                        tile(imageName: "ellipsis.circle", text: InlinePeekStrings.t(.more, uiLang), action: onMore)
                    }
                }
                .padding(.horizontal, 24)
            }
            .padding(.bottom, 16)
        }
        .foregroundStyle(textMuted)
        .background(canvas)
    }

    // MARK: Highlight colours

    private var highlightColorButtons: some View {
        let used = ReaderHighlights.colors(on: selection)
        let toRemove = Self.highlightHexes.filter { used.contains($0) }
            + used.filter { !Self.highlightHexes.contains($0) }.sorted()
        let toAdd = Self.highlightHexes.filter { !ReaderHighlights.allHave(color: $0, selection) }
        return HStack {
            ForEach(toRemove, id: \.self) { hex in
                Button { onRemoveColor(hex) } label: {
                    circle(Color(hex: hex))
                        .overlay(
                            Image("highlight_checkmark", bundle: .YouVersionUIBundle)
                                .renderingMode(.template)
                                .foregroundStyle(isDark ? Color.white : Color(hex: "#121212"))
                        )
                }
                .accessibilityLabel(InlinePeekStrings.t(.removeHighlight, uiLang))
            }
            ForEach(toAdd, id: \.self) { hex in
                Button { onAddColor(hex) } label: { circle(Color(hex: hex)) }
                    .accessibilityLabel(InlinePeekStrings.t(.highlight, uiLang))
            }
        }
        .padding(.horizontal)
        .frame(height: buttonHeight)
        .background(RoundedRectangle(cornerRadius: 12).fill(surfaceTertiary))
        .foregroundStyle(textPrimary)
    }

    private func circle(_ color: Color) -> some View {
        Circle()
            .fill(color.opacity(isDark ? darkModeHighlightOpacity : 1))
            .overlay(
                Circle().strokeBorder(isDark ? Color.white.opacity(0.2) : Color(hex: "#121212").opacity(0.2), lineWidth: 1)
            )
            .frame(width: 36, height: 36)
    }

    // MARK: Tiles

    private func tile(imageName: String, text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { tileLabel(imageName: imageName, text: text) }
    }

    private func tileLabel(imageName: String, text: String) -> some View {
        VStack(spacing: 0) {
            Image(systemName: imageName)
                .padding(.bottom, 6)
            Text(text)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .frame(height: buttonHeight)
        .background(RoundedRectangle(cornerRadius: 12).fill(surfaceTertiary))
        .foregroundStyle(textPrimary)
        .font(YouVersionFonts.labelMedium)
    }
}

// MARK: - Highlights

/// Reads and writes verse highlights through the YouVersion SDK, so BibleTextView draws them.
///
/// - Signed in to YouVersion with the "highlights" permission: goes through the SDK's highlight
///   store, which saves them to the person's YouVersion account (like the standard reader).
/// - Otherwise: written straight into the SDK's on-screen highlight cache (no doomed server
///   retries) and remembered on this phone, so they survive restarting the app.
@MainActor
enum ReaderHighlights {
    private static let storeKey = "bridgeword.localHighlights.v1"

    private struct Stored: Codable, Hashable {
        let versionId: Int
        let bookId: String
        let chapter: Int
        let verse: Int
        let color: String
    }

    static var syncsToYouVersion: Bool {
        YouVersionAPI.isSignedIn && YouVersionAPI.hasPermission("highlights")
    }

    /// Lowercased hex colours (no "#") on any of the selected verses.
    static func colors(on selection: Set<BibleReference>) -> [String] {
        Array(Set(selection.flatMap { BibleHighlightsViewModel.shared.highlights(for: $0) }.map { normalize($0.color) }))
    }

    static func allHave(color hex: String, _ selection: Set<BibleReference>) -> Bool {
        !selection.isEmpty && selection.allSatisfy { ref in
            BibleHighlightsViewModel.shared.highlights(for: ref).contains { normalize($0.color) == normalize(hex) }
        }
    }

    static func add(_ hex: String, to selection: Set<BibleReference>) {
        let color = Color(hex: hex).hexString ?? hex
        let refs = Array(selection)
        if syncsToYouVersion {
            BibleHighlightsViewModel.shared.addHighlights(references: refs, color: color)
        } else {
            BibleHighlightsCache.shared.removeHighlights(refs)
            BibleHighlightsCache.shared.addHighlights(refs.map { BibleHighlight(single($0), color: color) })
            var stored = load().filter { s in !refs.contains { matches(s, $0) } }
            stored += refs.map { Stored(versionId: $0.versionId, bookId: $0.bookId, chapter: $0.chapter,
                                        verse: $0.verseStart ?? 1, color: color) }
            save(stored)
        }
    }

    /// Like the SDK: removes the highlight from each selected verse that has this colour.
    static func remove(_ hex: String, from selection: Set<BibleReference>) {
        let refs = selection.filter { ref in
            BibleHighlightsViewModel.shared.highlights(for: ref).contains { normalize($0.color) == normalize(hex) }
        }.map(single)
        guard !refs.isEmpty else { return }
        if syncsToYouVersion {
            BibleHighlightsViewModel.shared.removeHighlights(references: refs)
        } else {
            BibleHighlightsCache.shared.removeHighlights(refs)
            save(load().filter { s in !refs.contains { matches(s, $0) } })
        }
    }

    /// Call when a chapter opens: fetch account highlights, or restore this phone's saved ones.
    static func prepare(versionId: Int, bookId: String, chapter: Int) {
        let chapterRef = BibleReference(versionId: versionId, bookId: bookId, chapter: chapter)
        if syncsToYouVersion {
            BibleHighlightsViewModel.shared.ensureHighlightsForChapterLoaded(chapterRef)
            return
        }
        let mine = load().filter { $0.versionId == versionId && $0.bookId == bookId && $0.chapter == chapter }
        let missing = mine.filter { s in
            let ref = BibleReference(versionId: s.versionId, bookId: s.bookId, chapter: s.chapter, verse: s.verse)
            return BibleHighlightsCache.shared.highlights(overlapping: ref).isEmpty
        }
        guard !missing.isEmpty else { return }
        BibleHighlightsCache.shared.addHighlights(missing.map {
            BibleHighlight(BibleReference(versionId: $0.versionId, bookId: $0.bookId, chapter: $0.chapter, verse: $0.verse),
                           color: $0.color)
        })
    }

    // MARK: Helpers

    private static func single(_ ref: BibleReference) -> BibleReference {
        BibleReference(versionId: ref.versionId, bookId: ref.bookId, chapter: ref.chapter, verse: ref.verseStart ?? 1)
    }

    private static func matches(_ stored: Stored, _ ref: BibleReference) -> Bool {
        stored.versionId == ref.versionId && stored.bookId == ref.bookId
            && stored.chapter == ref.chapter && stored.verse == (ref.verseStart ?? 1)
    }

    private static func normalize(_ hex: String) -> String {
        hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted).lowercased()
    }

    private static func load() -> [Stored] {
        guard let data = UserDefaults.standard.data(forKey: storeKey) else { return [] }
        return (try? JSONDecoder().decode([Stored].self, from: data)) ?? []
    }

    private static func save(_ stored: [Stored]) {
        if let data = try? JSONEncoder().encode(stored) {
            UserDefaults.standard.set(data, forKey: storeKey)
        }
    }
}
