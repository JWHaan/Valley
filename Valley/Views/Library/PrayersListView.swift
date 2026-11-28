import SwiftUI

// PLAN 2.11.5 (W1-11). The member's own prayers, newest first, always in the language they were
// written in. "New prayer" opens the composer (private by default). Each row has the verse label
// when one is attached, the Private / Shared tag and an answered toggle.

struct PrayersListView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(LibraryStore.self) private var library
    @Environment(AppRouter.self) private var router

    @State private var composing = false

    init() {}

    private var lang: AppLang { languages.profile.primary }

    private var prayers: [PrayerRow] {
        library.prayers.sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            newPrayerButton

            let prayers = self.prayers
            if prayers.isEmpty {
                LibraryListsView.EmptyState(symbol: "hands.sparkles", text: LibraryStrings.t(.emptyPrayers, lang))
            } else {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(prayers) { prayer in
                        row(prayer)
                    }
                }
            }
        }
        .sheet(isPresented: $composing) {
            NavigationStack {
                PrayerComposerSheet(verseRef: nil) { composing = false }
            }
        }
        .onChange(of: router.dismissTransientSheets) { _, _ in composing = false }
    }

    private var newPrayerButton: some View {
        Button {
            composing = true
        } label: {
            SwiftUI.Label(LibraryStrings.t(.newPrayer, lang), systemImage: "plus")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .tint(ValleyTheme.accent)
    }

    private func row(_ prayer: PrayerRow) -> some View {
        let ref = prayer.verseRef.flatMap { PassageRef(verseRefString: $0) }
        let id = prayer.id
        var actions: [LibraryListsView.RowAction] = []
        if let ref {
            actions.append(.init(title: ShellStrings.t(.openInBible, lang), symbol: "book") { router.openInBible(ref) })
        }
        actions.append(.init(title: LibraryStrings.t(prayer.answered ? .answered : .markAnswered, lang),
                             symbol: prayer.answered ? "checkmark.circle.fill" : "checkmark.circle") {
            library.setAnswered(id, !prayer.answered)
        })
        actions.append(.init(title: LibraryStrings.t(.delete, lang), symbol: "trash", isDestructive: true) {
            library.deletePrayer(id)
        })

        // A prayer with a verse opens it in the Bible tab; one without has nothing to open.
        var open: (() -> Void)?
        if let ref { open = { router.openInBible(ref) } }

        return LibraryListsView.RowCard(
            lang: lang,
            isUnsynced: library.isUnsynced(LibraryListsView.prayerKey(prayer)),
            onOpen: open,
            actions: actions,
            onRetrySync: { Task { await library.retryUnsynced() } }
        ) {
            VStack(alignment: .leading, spacing: 8) {
                Text(prayer.text)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let ref {
                    HStack(spacing: 4) {
                        Image(systemName: "book")
                            .accessibilityHidden(true)
                        Text(ref.label(in: lang))
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ValleyTheme.metaText)
                }

                HStack(spacing: 12) {
                    visibilityTag(prayer.visibility)
                    if prayer.answered {
                        Text(LibraryStrings.t(.answered, lang))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ValleyTheme.accentText)
                    }
                    Text(prayer.createdAt, format: .relative(presentation: .numeric))
                        .font(.caption)
                        .foregroundStyle(ValleyTheme.metaText)
                }
            }
            // Room for the answered toggle laid over the top-trailing corner.
            .padding(.trailing, 36)
        }
        .overlay(alignment: .topTrailing) {
            answeredToggle(prayer)
                .padding(4)
        }
    }

    private func visibilityTag(_ visibility: PrayerVisibility) -> some View {
        let isShared = visibility == .group
        return HStack(spacing: 4) {
            Image(systemName: isShared ? "person.2.fill" : "lock.fill")
                .accessibilityHidden(true)
            Text(LibraryStrings.t(isShared ? .sharedTag : .privateTag, lang))
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(ValleyTheme.metaText)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(ValleyTheme.chipFill, in: Capsule())
    }

    /// The answered toggle sits on top of the card so it stays its own 44 pt control.
    private func answeredToggle(_ prayer: PrayerRow) -> some View {
        let answered = prayer.answered
        return Button {
            library.setAnswered(prayer.id, !answered)
        } label: {
            Image(systemName: answered ? "checkmark.circle.fill" : "checkmark.circle")
                .font(.title3)
                .foregroundStyle(answered ? ValleyTheme.accent : Color.secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(LibraryStrings.t(answered ? .answered : .markAnswered, lang))
        .accessibilityAddTraits(answered ? .isSelected : [])
    }
}

#Preview {
    ScrollView {
        PrayersListView()
            .padding(.horizontal, ValleyTheme.margin)
    }
    .environment(LanguageProfileStore())
    .environment(GroupStore())
    .environment(AppRouter())
    .environment(LibraryStore())
}
