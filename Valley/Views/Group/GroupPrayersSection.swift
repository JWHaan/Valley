import SwiftUI

// PLAN 2.11.5 (W1-11), F20. The latest shared prayers in the group, on Home > Community. It renders
// nothing for non-members. Private prayers never appear. A prayer written in another language shows
// its machine translation (labelled, with a toggle back to the original) only in a multilingual group.
// New and translated prayers arrive by realtime through LibraryStore; this view has no networking.

struct GroupPrayersSection: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    @Environment(LibraryStore.self) private var library
    @Environment(AppRouter.self) private var router

    @State private var composing = false
    /// Prayers the reader switched back to the original text.
    @State private var showingOriginal: Set<UUID> = []

    init() {}

    private static let limit = 5

    private var readerLang: AppLang { languages.profile.primary }
    private var isMember: Bool { group.member(languages.currentMemberId) != nil }

    private var prayers: [PrayerRow] {
        Array(library.groupPrayers
            .filter { $0.visibility == .group }
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(Self.limit))
    }

    var body: some View {
        if isMember {
            section
                .sheet(isPresented: $composing) {
                    NavigationStack {
                        PrayerComposerSheet(verseRef: nil) { composing = false }
                    }
                }
                .onChange(of: router.dismissTransientSheets) { _, _ in composing = false }
        } else {
            EmptyView()
        }
    }

    private var section: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            let prayers = self.prayers
            if prayers.isEmpty {
                Text(LibraryStrings.t(.groupPrayersEmpty, readerLang))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(ValleyTheme.tileFill, in: RoundedRectangle(cornerRadius: ValleyTheme.actionTileRadius,
                                                                           style: .continuous))
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(prayers) { prayer in
                        row(prayer)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(LibraryStrings.t(.groupPrayers, readerLang))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Button {
                composing = true
            } label: {
                Image(systemName: "plus")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ValleyTheme.accent)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(LibraryStrings.t(.addPrayer, readerLang))
        }
    }

    // MARK: Row

    /// What the reader sees for one prayer, following PLAN W1-11's text-language rule.
    private enum Display {
        case original
        case translated(String)
        case pending
    }

    private func display(for prayer: PrayerRow) -> Display {
        let isMine = prayer.memberId == languages.currentMemberId
        // Your own words are shown as you wrote them; a one-language group never sees translation lines.
        guard !isMine, prayer.lang != readerLang, group.isGroupMultilingual else { return .original }
        if let translated = prayer.translations[readerLang.rawValue],
           !translated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .translated(translated)
        }
        return library.isAwaitingTranslation(prayer, groupLanguages: group.groupLanguages) ? .pending : .original
    }

    private func row(_ prayer: PrayerRow) -> some View {
        let isMine = prayer.memberId == languages.currentMemberId
        let author = isMine ? PlanStrings.t(.you, readerLang) : (group.member(prayer.memberId)?.name ?? "—")
        let shown = display(for: prayer)
        let showsOriginal = showingOriginal.contains(prayer.id)
        let verse = prayer.verseRef.flatMap { PassageRef(verseRefString: $0) }

        let bodyText: String = {
            if case .translated(let text) = shown, !showsOriginal { return text }
            return prayer.text
        }()

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(author)
                    .font(.subheadline.weight(.semibold))
                Text(prayer.createdAt, format: .relative(presentation: .numeric))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer(minLength: 0)
                if prayer.answered {
                    HStack(spacing: 3) {
                        Image(systemName: "checkmark.circle.fill")
                            .accessibilityHidden(true)
                        Text(LibraryStrings.t(.answered, readerLang))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ValleyTheme.accentText)
                }
            }
            .accessibilityElement(children: .combine)

            Text(bodyText)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)

            if let verse {
                Button {
                    router.openInBible(verse)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "book")
                            .accessibilityHidden(true)
                        Text(verse.label(in: readerLang))
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(ShellStrings.t(.openInBible, readerLang))
            }

            translationLine(prayer, display: shown, showsOriginal: showsOriginal)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ValleyTheme.tileFill, in: RoundedRectangle(cornerRadius: ValleyTheme.actionTileRadius,
                                                               style: .continuous))
    }

    @ViewBuilder
    private func translationLine(_ prayer: PrayerRow, display: Display, showsOriginal: Bool) -> some View {
        switch display {
        case .original:
            EmptyView()
        case .translated:
            HStack(spacing: 8) {
                Text(LibraryStrings.t(.machineTranslated, readerLang, prayer.lang.displayName))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button {
                    if showsOriginal {
                        showingOriginal.remove(prayer.id)
                    } else {
                        showingOriginal.insert(prayer.id)
                    }
                } label: {
                    // The 44 pt minimum sits inside the label so the whole row height is tappable.
                    Text(LibraryStrings.t(showsOriginal ? .showTranslation : .showOriginal, readerLang))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ValleyTheme.accentText)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        case .pending:
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.mini)
                Text(LibraryStrings.t(.translationPending, readerLang))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
        }
    }
}

#Preview {
    ScrollView {
        GroupPrayersSection()
            .padding(.horizontal, ValleyTheme.margin)
    }
    .environment(LanguageProfileStore())
    .environment(GroupStore())
    .environment(AppRouter())
    .environment(LibraryStore())
}
