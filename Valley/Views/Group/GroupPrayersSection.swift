import SwiftUI

// PLAN 2.11.5 (W1-11), F20. The latest shared prayers in the group, on Home > Community. It renders
// nothing for non-members. Private prayers never appear. A prayer written in another language shows
// its translation (labelled, with a toggle back to the original) to every reader whose first
// language it isn't in. Same rule as Group Talk, written once on TranslationService.incoming.
// New and translated prayers arrive by realtime through LibraryStore; this view has no networking.

struct GroupPrayersSection: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(GroupStore.self) private var group
    @Environment(LibraryStore.self) private var library
    @Environment(AppRouter.self) private var router
    @Environment(ContentTranslator.self) private var translator

    @State private var composing = false
    /// Prayers the reader switched back to the original text.
    @State private var showingOriginal: Set<UUID> = []
    /// On-phone translations, by `deviceKey` (prayer id and reader language). Keyed by language too
    /// because this section stays on screen across a persona switch.
    @State private var deviceTranslations: [String: String] = [:]
    @State private var translatingOnDevice: Set<String> = []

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
                // Translate on the phone whatever the server hasn't (e.g. the translator is down).
                .task(id: prayers.map(\.id.uuidString).joined() + readerLang.rawValue) {
                    await translateMissing()
                }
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
                    .foregroundStyle(ValleyTheme.metaText)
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

    /// Its real language, whether it needs translating, and the saved server translation.
    private func incoming(_ prayer: PrayerRow) -> TranslationService.IncomingText {
        TranslationService.incoming(text: prayer.text, tagged: prayer.lang, translations: prayer.translations,
                                    isMine: prayer.memberId == languages.currentMemberId, reader: readerLang)
    }

    private func display(for prayer: PrayerRow) -> Display {
        let info = incoming(prayer)
        // Your own words are shown as you wrote them.
        guard info.needsTranslation else { return .original }
        // A phone translation already on screen wins, so the text never swaps under the reader.
        let key = deviceKey(prayer.id, readerLang)
        if let text = deviceTranslations[key] ?? info.stored { return .translated(text) }
        if translatingOnDevice.contains(key) { return .pending }
        return library.isAwaitingTranslation(prayer, groupLanguages: group.groupLanguages) ? .pending : .original
    }

    private func deviceKey(_ id: UUID, _ lang: AppLang) -> String {
        "\(id.uuidString)|\(lang.rawValue)"
    }

    private func translateMissing() async {
        let lang = readerLang
        for prayer in prayers {
            let start = incoming(prayer)
            let key = deviceKey(prayer.id, lang)
            guard start.needsTranslation, start.stored == nil, deviceTranslations[key] == nil else { continue }
            translatingOnDevice.insert(key)
            let out = await translator.translate([prayer.text], from: start.source.translationLanguage, to: lang)
            translatingOnDevice.remove(key)
            // The reader language or the prayer list changed meanwhile: a newer task takes over.
            guard !Task.isCancelled else { return }
            // The server translation landed meanwhile: show that one, not a second version.
            guard let current = prayers.first(where: { $0.id == prayer.id }), incoming(current).stored == nil
            else { continue }
            if let text = out.first ?? nil, !text.isEmpty { deviceTranslations[key] = text }
        }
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
                    .foregroundStyle(ValleyTheme.metaText)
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
                    .foregroundStyle(ValleyTheme.metaText)
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(ShellStrings.t(.openInBible, readerLang))
                // Keeps the 44 pt target without opening a gap between the verse and the footer.
                .padding(.vertical, -8)
            }

            translationLine(prayer, display: shown, showsOriginal: showsOriginal)
        }
        .padding(14)
        .padding(.leading, 3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ValleyTheme.tileFill, in: RoundedRectangle(cornerRadius: ValleyTheme.actionTileRadius,
                                                               style: .continuous))
        // PC-11: a quiet accent bar so prayers read differently from reflections. Static.
        .overlay(alignment: .leading) {
            Capsule()
                .fill(ValleyTheme.accent.opacity(0.35))
                .frame(width: 3)
                .padding(.vertical, 12)
                .padding(.leading, 6)
                .accessibilityHidden(true)
        }
        // A translation landing (or the reader toggling the original) settles calmly.
        .valleyAnimation(ValleyMotion.gentle, value: bodyText)
    }

    @ViewBuilder
    private func translationLine(_ prayer: PrayerRow, display: Display, showsOriginal: Bool) -> some View {
        switch display {
        case .original:
            EmptyView()
        case .translated:
            HStack(spacing: 8) {
                Text(PlanStrings.t(.translatedFrom, readerLang, incoming(prayer).source.displayName))
                    .font(.caption)
                    .foregroundStyle(ValleyTheme.metaText)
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
                    Text(PlanStrings.t(showsOriginal ? .showTranslation : .viewOriginal, readerLang))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ValleyTheme.accentText)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // A 44 pt target without making every translated prayer 28 pt taller.
                .padding(.vertical, -10)
            }
        case .pending:
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.mini)
                Text(CommunityStrings.t(.translationPending, readerLang))
            }
            .font(.caption)
            .foregroundStyle(ValleyTheme.metaText)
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
    .environment(ContentTranslator())
}
