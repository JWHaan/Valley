import SwiftUI

// PLAN 2.11.5 (W1-11). Highlights, newest first: a 4 pt bar in the highlight colour, the licensed
// verse text and "label · ABBR". A tap opens the verse in the Bible tab; Delete removes the highlight.

struct HighlightsListView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(LibraryStore.self) private var library
    @Environment(AppRouter.self) private var router

    init() {}

    private var lang: AppLang { languages.profile.primary }

    private struct Item: Identifiable {
        let row: HighlightRow
        let ref: PassageRef
        var id: String { LibraryListsView.highlightKey(row) }
    }

    private var items: [Item] {
        library.highlights
            .sorted { $0.updatedAt > $1.updatedAt }
            .compactMap { row in row.passageRef.map { Item(row: row, ref: $0) } }
    }

    var body: some View {
        let items = self.items
        if items.isEmpty {
            LibraryListsView.EmptyState(symbol: "highlighter", text: LibraryStrings.t(.emptyHighlights, lang))
        } else {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(items) { item in
                    row(item)
                }
                LibraryListsView.CopyrightFooter(
                    versionIds: LibraryListsView.distinctVersions(items.map(\.row.versionId)))
            }
        }
    }

    private func row(_ item: Item) -> some View {
        let ref = item.ref
        let versionId = item.row.versionId
        return LibraryListsView.RowCard(
            lang: lang,
            isUnsynced: library.isUnsynced(item.id),
            onOpen: { router.openInBible(ref) },
            actions: [
                .init(title: ShellStrings.t(.openInBible, lang), symbol: "book") { router.openInBible(ref) },
                .init(title: LibraryStrings.t(.delete, lang), symbol: "trash", isDestructive: true) {
                    library.setHighlight(ref, versionId: versionId, color: nil)
                },
            ],
            onRetrySync: { Task { await library.retryUnsynced() } }
        ) {
            HStack(alignment: .top, spacing: 12) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Self.color(hex: item.row.color))
                    .frame(width: 4)
                    .frame(maxHeight: .infinity)
                    .accessibilityHidden(true)
                LibraryListsView.VerseBlock(ref: ref, versionId: versionId, chromeLang: lang)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The stored hex ("ffec5b") as a colour; anything unreadable falls back to yellow.
    private static func color(hex: String) -> Color {
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# ")).lowercased()
        let source = HighlightColor(rawValue: cleaned)?.rawValue ?? (cleaned.count == 6 ? cleaned : HighlightColor.yellow.rawValue)
        guard let value = UInt32(source, radix: 16) else { return Color(red: 1, green: 0xEC / 255, blue: 0x5B / 255) }
        return Color(red: Double((value >> 16) & 0xFF) / 255,
                     green: Double((value >> 8) & 0xFF) / 255,
                     blue: Double(value & 0xFF) / 255)
    }
}

#Preview {
    ScrollView {
        HighlightsListView()
            .padding(.horizontal, ValleyTheme.margin)
    }
    .environment(LanguageProfileStore())
    .environment(AppRouter())
    .environment(LibraryStore())
}
