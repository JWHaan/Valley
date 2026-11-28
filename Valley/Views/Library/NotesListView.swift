import SwiftUI

// PLAN 2.11.5 (W1-11). Notes, newest updatedAt first: the note body (3 lines), "label · ABBR" and
// a relative date. A tap opens the note editor in a sheet; the context menu also opens the verse in
// the Bible tab or deletes the note.

struct NotesListView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(LibraryStore.self) private var library
    @Environment(AppRouter.self) private var router

    /// The note being edited (drives the sheet).
    private struct EditTarget: Identifiable {
        let id: UUID
        let ref: PassageRef
        let versionId: Int
    }

    @State private var editing: EditTarget?

    init() {}

    private var lang: AppLang { languages.profile.primary }

    private struct Item: Identifiable {
        let row: NoteRow
        let ref: PassageRef
        var id: UUID { row.id }
    }

    private var items: [Item] {
        library.notes
            .sorted { $0.updatedAt > $1.updatedAt }
            .compactMap { row in row.passageRef.map { Item(row: row, ref: $0) } }
    }

    var body: some View {
        content
            .sheet(item: $editing) { target in
                NavigationStack {
                    NoteEditorSheet(ref: target.ref, versionId: target.versionId, noteId: target.id) {
                        editing = nil
                    }
                }
            }
            .onChange(of: router.dismissTransientSheets) { _, _ in editing = nil }
    }

    @ViewBuilder
    private var content: some View {
        let items = self.items
        if items.isEmpty {
            LibraryListsView.EmptyState(symbol: "note.text", text: LibraryStrings.t(.emptyNotes, lang))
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
        let note = item.row
        let edit = { editing = EditTarget(id: note.id, ref: ref, versionId: note.versionId) }
        return LibraryListsView.RowCard(
            lang: lang,
            isUnsynced: library.isUnsynced(LibraryListsView.noteKey(note)),
            onOpen: edit,
            actions: [
                .init(title: ShellStrings.t(.openInBible, lang), symbol: "book") { router.openInBible(ref) },
                .init(title: LibraryStrings.t(.delete, lang), symbol: "trash", isDestructive: true) {
                    library.deleteNote(note.id)
                },
            ],
            onRetrySync: { Task { await library.retryUnsynced() } }
        ) {
            VStack(alignment: .leading, spacing: 6) {
                Text(note.body)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(3)
                LibraryListsView.VerseBlock(ref: ref, versionId: note.versionId, showsText: false, chromeLang: lang)
                Text(note.updatedAt, format: .relative(presentation: .numeric))
                    .font(.caption)
                    .foregroundStyle(ValleyTheme.metaText)
            }
        }
    }
}

#Preview {
    ScrollView {
        NotesListView()
            .padding(.horizontal, ValleyTheme.margin)
    }
    .environment(LanguageProfileStore())
    .environment(GroupStore())
    .environment(AppRouter())
    .environment(LibraryStore())
}
