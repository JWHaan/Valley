import SwiftUI
import YouVersionPlatform   // BibleVersionRepository, for copyright captions by version id

// PLAN 2.11.5 (W1-11). You > Saved (F18): capsule chips Highlights | Notes | Saved | Prayers, each
// with its count, then the selected list. YouView places this with no horizontal padding, so the
// margin is applied here. The building blocks the four lists share (verse block, row card,
// copyright footer, empty state, row keys) live in the extension below so each list stays small.

enum LibraryChip: String, CaseIterable, Identifiable {
    case highlights, notes, saved, prayers
    var id: String { rawValue }

    func title(_ lang: AppLang) -> String {
        switch self {
        case .highlights: LibraryStrings.t(.chipHighlights, lang)
        case .notes: LibraryStrings.t(.chipNotes, lang)
        case .saved: LibraryStrings.t(.chipSaved, lang)
        case .prayers: LibraryStrings.t(.chipPrayers, lang)
        }
    }
}

struct LibraryListsView: View {
    @Environment(LanguageProfileStore.self) private var languages
    @Environment(LibraryStore.self) private var library

    @State private var selection: LibraryChip = .highlights

    init() {}

    private var lang: AppLang { languages.profile.primary }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            chips
            syncNote

            if library.isLoaded {
                switch selection {
                case .highlights: HighlightsListView()
                case .notes: NotesListView()
                case .saved: SavedListView()
                case .prayers: PrayersListView()
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .accessibilityLabel(ShellStrings.t(.loading, lang))
            }
        }
        .padding(.horizontal, ValleyTheme.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Chips

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LibraryChip.allCases) { chip in
                    chipButton(chip)
                }
            }
        }
        .scrollClipDisabled()
    }

    private func chipButton(_ chip: LibraryChip) -> some View {
        let isSelected = selection == chip
        let title = chip.title(lang)
        let count = count(for: chip)
        return Button {
            selection = chip
        } label: {
            HStack(spacing: 6) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(count, format: .number)
                    .font(.subheadline)
                    .opacity(0.7)
            }
            .foregroundStyle(isSelected ? Color(.systemBackground) : Color.primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(isSelected ? ValleyTheme.chipSelectedFill : ValleyTheme.chipFill, in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "\(title), \(count)"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Counts match what each list shows (rows whose reference fails to parse are skipped there too).
    private func count(for chip: LibraryChip) -> Int {
        switch chip {
        case .highlights: library.highlights.filter { $0.passageRef != nil }.count
        case .notes: library.notes.filter { $0.passageRef != nil }.count
        case .saved: library.bookmarks.filter { $0.passageRef != nil }.count
        case .prayers: library.prayers.count
        }
    }

    // MARK: Sync state

    @ViewBuilder
    private var syncNote: some View {
        switch library.syncState {
        case .phoneOnly:
            note(symbol: "iphone", text: LibraryStrings.t(.phoneOnly, lang))
        case .offline:
            note(symbol: "wifi.slash", text: LibraryStrings.t(.offlineCached, lang))
        case .live:
            EmptyView()
        }
    }

    private func note(symbol: String, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .accessibilityHidden(true)
            Text(text)
        }
        .font(.footnote)
        .foregroundStyle(ValleyTheme.metaText)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Shared building blocks for the Library lists and Discover search

extension LibraryListsView {

    /// The display language for a stored version id (PLAN W1-10 shared rule).
    static func displayLang(forVersion versionId: Int) -> AppLang {
        AppLang.allCases.first { BibleService.versionId(for: $0) == versionId } ?? .en
    }

    /// Distinct version ids in first-seen order, for one copyright footer per version.
    static func distinctVersions(_ ids: [Int]) -> [Int] {
        var seen = Set<Int>()
        return ids.filter { seen.insert($0).inserted }
    }

    // Row keys for LibraryStore.isUnsynced (format documented by W1-9).
    static func highlightKey(_ row: HighlightRow) -> String { "h|\(row.versionId)|\(row.usfm)" }
    static func bookmarkKey(_ row: BookmarkRow) -> String { "b|\(row.versionId)|\(row.usfm)" }
    static func noteKey(_ row: NoteRow) -> String { "n|\(row.id.uuidString)" }
    static func prayerKey(_ row: PrayerRow) -> String { "p|\(row.id.uuidString)" }

    /// A context-menu item that is also a VoiceOver action.
    struct RowAction: Identifiable {
        let title: String
        let symbol: String
        var isDestructive = false
        let perform: () -> Void
        var id: String { title }
    }

    /// Licensed verse text (only VerseText `.text`) above "label · ABBR". With `showsText == false`
    /// it shows only the reference line. It never shows machine text.
    struct VerseBlock: View {
        let ref: PassageRef
        let versionId: Int
        var showsText = true
        let chromeLang: AppLang

        private enum Phase: Equatable { case loading, text(String), notPermitted, failed }
        @State private var phase: Phase = .loading
        @State private var abbreviation: String?
        @State private var attempt = 0

        private var versionLang: AppLang { LibraryListsView.displayLang(forVersion: versionId) }

        private var referenceLine: String {
            let label = ref.label(in: versionLang)
            guard let abbr = abbreviation ?? Self.knownAbbreviation(versionId), !abbr.isEmpty else { return label }
            return "\(label) · \(abbr)"
        }

        /// Abbreviations of the versions Valley reads (as in LicensedVerseLoader), used when the
        /// live lookup fails or times out so the reference line keeps its "· ABBR".
        private static func knownAbbreviation(_ versionId: Int) -> String? {
            switch versionId {
            case 3034: "BSB"
            case 43: "CSBS"
            case 1899: "IRVTam"
            default: nil
            }
        }

        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                if showsText {
                    verse
                        .task(id: "\(ref.id)|\(versionId)|\(attempt)") { await loadText() }
                }
                Text(referenceLine)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ValleyTheme.metaText)
                    .task(id: "\(versionId)|\(attempt)") { await loadAbbreviation() }
            }
        }

        @ViewBuilder
        private var verse: some View {
            switch phase {
            case .loading:
                VersePlaceholder(phase: .loading, versionLabel: abbreviation ?? referenceLine,
                                 lang: chromeLang, onRetry: retry)
            case .text(let text):
                Text(text)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            case .notPermitted:
                VersePlaceholder(phase: .notPermitted, versionLabel: abbreviation ?? referenceLine,
                                 lang: chromeLang, onRetry: retry)
            case .failed:
                HStack(spacing: 12) {
                    Text(ShellStrings.failure(chromeLang))
                        .font(.subheadline)
                        .foregroundStyle(ValleyTheme.metaText)
                    RetryButton(lang: chromeLang, action: retry)
                }
            }
        }

        private func retry() { attempt += 1 }

        private func loadText() async {
            if case .text = phase { return }
            phase = .loading
            // VerseText is already bounded by VerseTiming.deadline and caches successful text.
            let outcome = await VerseText.plain(ref, versionId: versionId)
            guard !Task.isCancelled else { return }
            switch outcome {
            case .text(let text): phase = .text(text)
            case .notPermitted: phase = .notPermitted
            case .unavailable, .timedOut: phase = .failed
            }
        }

        private func loadAbbreviation() async {
            guard abbreviation == nil else { return }
            let lang = versionLang
            guard BibleService.versionId(for: lang) == versionId else { return }
            let fetched = await withDeadline(VerseTiming.deadline) { await BibleService.abbreviation(for: lang) }
            guard !Task.isCancelled, let fetched else { return }
            abbreviation = fetched
        }
    }

    /// One copyright line per distinct version, at the end of a list. While a caption loads it
    /// says "Loading…" ("Still working…" from 4 s); if one has not arrived by the deadline it
    /// shows the failure line with Try again, so the list never silently drops its attribution.
    struct CopyrightFooter: View {
        let versionIds: [Int]
        @Environment(LanguageProfileStore.self) private var languages
        @State private var captions: [Int: String] = [:]
        @State private var failed: Set<Int> = []
        @State private var isSlow = false
        @State private var attempt = 0

        private var lang: AppLang { languages.profile.primary }
        private var hasPending: Bool {
            versionIds.contains { captions[$0] == nil && !failed.contains($0) }
        }

        var body: some View {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(versionIds, id: \.self) { id in
                    if let caption = captions[id] {
                        Text(verbatim: caption)
                            .font(.caption)
                            .foregroundStyle(ValleyTheme.metaText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if hasPending {
                    Text(ShellStrings.t(isSlow ? .stillWorking : .loading, lang))
                        .font(.caption)
                        .foregroundStyle(ValleyTheme.metaText)
                } else if !failed.isEmpty {
                    HStack(spacing: 12) {
                        Text(ShellStrings.failure(lang))
                            .font(.caption)
                            .foregroundStyle(ValleyTheme.metaText)
                        RetryButton(lang: lang) { attempt += 1 }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
            .task(id: "\(versionIds)|\(attempt)") { await load() }
        }

        private func load() async {
            let ids = versionIds.filter { captions[$0] == nil }
            guard !ids.isEmpty else { return }
            failed.subtract(ids)
            isSlow = false
            let slowTimer = Task { @MainActor in
                try? await Task.sleep(for: .seconds(VerseTiming.slowAfter))
                if !Task.isCancelled { isSlow = true }
            }
            defer { slowTimer.cancel() }

            // All versions load in parallel, each inside the deadline, so the footer settles by 10 s.
            let results = await withTaskGroup(of: (Int, String?).self) { group in
                for id in ids {
                    group.addTask {
                        (id, await withDeadline(VerseTiming.deadline) { await Self.caption(forVersion: id) })
                    }
                }
                var collected: [(Int, String?)] = []
                for await result in group { collected.append(result) }
                return collected
            }
            guard !Task.isCancelled else { return }
            for (id, caption) in results {
                if let caption, !caption.isEmpty {
                    captions[id] = caption
                } else {
                    failed.insert(id)
                }
            }
        }

        /// The first non-empty line of the version's copyright (the same rule as
        /// BibleService.copyrightCaption), looked up by version id so any stored version gets one.
        nonisolated private static func caption(forVersion id: Int) async -> String? {
            guard let version = try? await BibleVersionRepository.shared.version(withId: id),
                  let copyright = version.copyright else { return nil }
            return copyright
                .split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .first { !$0.isEmpty }
        }
    }

    /// The card every Library row sits in: tap to open, a context menu that mirrors the VoiceOver
    /// actions, and the "Not synced yet" line with its retry button.
    struct RowCard<Content: View>: View {
        let lang: AppLang
        let isUnsynced: Bool
        let onOpen: (() -> Void)?
        let actions: [RowAction]
        let onRetrySync: () -> Void
        private let content: Content

        init(lang: AppLang, isUnsynced: Bool, onOpen: (() -> Void)?, actions: [RowAction],
             onRetrySync: @escaping () -> Void, @ViewBuilder content: () -> Content) {
            self.lang = lang
            self.isUnsynced = isUnsynced
            self.onOpen = onOpen
            self.actions = actions
            self.onRetrySync = onRetrySync
            self.content = content()
        }

        private var allActions: [RowAction] {
            guard isUnsynced else { return actions }
            return actions + [RowAction(title: LibraryStrings.t(.retrySync, lang), symbol: "arrow.clockwise",
                                        perform: onRetrySync)]
        }

        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { onOpen?() }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(onOpen == nil ? [] : .isButton)
                    .accessibilityAction { onOpen?() }
                    .accessibilityActions {
                        ForEach(allActions) { action in
                            Button(action.title, action: action.perform)
                        }
                    }

                if isUnsynced {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.icloud")
                            .accessibilityHidden(true)
                        Text(LibraryStrings.t(.notSynced, lang))
                        Spacer(minLength: 0)
                        Button(action: onRetrySync) {
                            Image(systemName: "arrow.clockwise")
                                .font(.footnote.weight(.semibold))
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(ValleyTheme.accent)
                        .accessibilityLabel(LibraryStrings.t(.retrySync, lang))
                    }
                    .font(.footnote)
                    .foregroundStyle(ValleyTheme.metaText)
                    .frame(minHeight: 44)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .valleyCard()
            .contextMenu {
                ForEach(allActions) { action in
                    Button(role: action.isDestructive ? ButtonRole.destructive : nil, action: action.perform) {
                        SwiftUI.Label(action.title, systemImage: action.symbol)
                    }
                }
            }
        }
    }

    /// Empty-list card: a symbol and one line of guidance.
    struct EmptyState: View {
        let symbol: String
        let text: String

        var body: some View {
            VStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(ValleyTheme.metaText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
            .padding(.horizontal, 16)
            .valleyCard()
        }
    }
}

#Preview {
    ScrollView {
        LibraryListsView()
    }
    .background(ValleyTheme.canvas)
    .environment(LanguageProfileStore())
    .environment(GroupStore())
    .environment(AppRouter())
    .environment(LibraryStore())
}
