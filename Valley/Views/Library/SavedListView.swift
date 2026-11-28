import SwiftUI

// PLAN 2.11.5 (W1-11). Saved verses, newest first, with the licensed verse text and
// "label · ABBR". A tap opens the verse in the Bible tab; Remove takes it out of Saved.

struct SavedListView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(LibraryStore.self) private var library
    @Environment(AppRouter.self) private var router

    init() {}

    private var lang: AppLang { languages.profile.primary }

    private struct Item: Identifiable {
        let row: BookmarkRow
        let ref: PassageRef
        var id: String { LibraryListsView.bookmarkKey(row) }
    }

    private var items: [Item] {
        library.bookmarks
            .sorted { $0.createdAt > $1.createdAt }
            .compactMap { row in row.passageRef.map { Item(row: row, ref: $0) } }
    }

    var body: some View {
        let items = self.items
        if items.isEmpty {
            LibraryListsView.EmptyState(symbol: "bookmark", text: LibraryStrings.t(.emptySaved, lang))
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
                .init(title: LibraryStrings.t(.removeSaved, lang), symbol: "bookmark.slash", isDestructive: true) {
                    library.toggleSaved(ref, versionId: versionId)
                },
            ],
            onRetrySync: { Task { await library.retryUnsynced() } }
        ) {
            LibraryListsView.VerseBlock(ref: ref, versionId: versionId, chromeLang: lang)
        }
    }
}

#Preview {
    ScrollView {
        SavedListView()
            .padding(.horizontal, ValleyTheme.margin)
    }
    .environment(LanguageProfileStore())
    .environment(AppRouter())
    .environment(LibraryStore())
}
