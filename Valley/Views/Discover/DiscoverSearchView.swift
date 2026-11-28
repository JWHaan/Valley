import SwiftUI
import YouVersionPlatform

// PLAN 2.11.5 (W1-11), F22. Verse search in the reader's own Bible. isSearching is true while the
// trimmed query is non-empty (DiscoverView hides its tiles then). The query is debounced 400 ms,
// trimmed and capped at 100 characters, and the SDK call runs inside withDeadline. Only verse results
// are shown, each with "label · ABBR" and its licensed text; the list ends with the copyright caption
// of the version searched. There are no language affordances.

struct DiscoverSearchView: View {
    private let isSearching: Binding<Bool>

    @Environment(LanguageProfileStore.self) private var languages
    @Environment(AppRouter.self) private var router

    private enum Phase: Equatable {
        case idle
        case loading
        case slow
        case results([PassageRef])
        case empty
        case failed
    }

    /// Restarts the search task when the text changes or the reader taps Try again.
    private struct SearchKey: Equatable {
        let query: String
        let attempt: Int
        let lang: AppLang
    }

    @State private var query = ""
    @State private var phase: Phase = .idle
    @State private var searchedQuery = ""
    @State private var attempt = 0
    @State private var abbreviation: String?
    @FocusState private var fieldFocused: Bool

    init(isSearching: Binding<Bool>) {
        self.isSearching = isSearching
    }

    private static let maxQueryLength = 100
    private static let maxResults = 20

    private var lang: AppLang { languages.profile.primary }
    /// The language of the Bible actually searched (ms searches BSB, which is English).
    private var textLang: AppLang { sourceLanguage(forReading: lang) }
    private var versionId: Int { BibleService.versionId(for: lang) }

    private static func normalized(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxQueryLength))
    }

    private var trimmedQuery: String { Self.normalized(query) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            field

            if !trimmedQuery.isEmpty {
                searchScope
                resultsArea
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { isSearching.wrappedValue = !trimmedQuery.isEmpty }
        .onChange(of: trimmedQuery.isEmpty) { _, isEmpty in isSearching.wrappedValue = !isEmpty }
        .task(id: SearchKey(query: trimmedQuery, attempt: attempt, lang: lang)) { await search() }
        .task(id: lang) { await loadAbbreviation() }
    }

    // MARK: Field

    private var field: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            TextField(LibraryStrings.t(.searchPlaceholder, lang), text: $query)
                .focused($fieldFocused)
                .submitLabel(.search)
                .onSubmit { fieldFocused = false }
                .autocorrectionDisabled()
                .font(.body)
                .frame(minHeight: 44)

            if !query.isEmpty {
                Button {
                    clear()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(LibraryStrings.t(.searchClear, lang))
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, query.isEmpty ? 14 : 0)
        .background(ValleyTheme.chipFill, in: Capsule())
    }

    /// Which Bible is searched, plus the Malay notice that the search runs on an English Bible.
    @ViewBuilder
    private var searchScope: some View {
        if let abbreviation {
            VStack(alignment: .leading, spacing: 4) {
                Text(LibraryStrings.t(.searchIn, lang, abbreviation))
                if !BibleService.hasNativeVersion(for: lang) {
                    Text(VerseActionStrings.t(.noLicensed, lang, lang.displayName, abbreviation))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .font(.footnote)
            .foregroundStyle(ValleyTheme.metaText)
        }
    }

    // MARK: Results

    @ViewBuilder
    private var resultsArea: some View {
        switch phase {
        case .idle, .loading:
            waitRow(ShellStrings.t(.loading, lang))
        case .slow:
            waitRow(ShellStrings.t(.stillWorking, lang))
        case .failed:
            HStack(spacing: 12) {
                Text(ShellStrings.failure(lang))
                    .font(.subheadline)
                    .foregroundStyle(ValleyTheme.metaText)
                RetryButton(lang: lang) { attempt += 1 }
            }
        case .empty:
            Text(LibraryStrings.t(.searchNoResults, lang, searchedQuery))
                .font(.subheadline)
                .foregroundStyle(ValleyTheme.metaText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 8)
        case .results(let refs):
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(refs) { ref in
                    resultRow(ref)
                }
                LibraryListsView.CopyrightFooter(versionIds: [versionId])
            }
        }
    }

    private func waitRow(_ text: String) -> some View {
        HStack(spacing: 8) {
            ProgressView()
            Text(text)
        }
        .font(.subheadline)
        .foregroundStyle(ValleyTheme.metaText)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func resultRow(_ ref: PassageRef) -> some View {
        LibraryListsView.VerseBlock(ref: ref, versionId: versionId, chromeLang: lang)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .valleyCard()
            .contentShape(Rectangle())
            .onTapGesture { open(ref) }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open(ref) }
    }

    // MARK: Actions

    private func open(_ ref: PassageRef) {
        router.openInBible(ref)
        clear()
    }

    private func clear() {
        query = ""
        fieldFocused = false
    }

    private func loadAbbreviation() async {
        let lang = lang
        abbreviation = nil
        let fetched = await withDeadline(VerseTiming.deadline) { await BibleService.abbreviation(for: lang) }
        guard !Task.isCancelled else { return }
        abbreviation = fetched
    }

    private func search() async {
        let q = trimmedQuery
        guard !q.isEmpty else {
            phase = .idle
            return
        }

        // Debounce: a newer keystroke cancels this task before the request goes out.
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }

        phase = .loading

        let slowTimer = Task { @MainActor in
            try? await Task.sleep(for: .seconds(VerseTiming.slowAfter))
            guard !Task.isCancelled, phase == .loading else { return }
            phase = .slow
        }
        defer { slowTimer.cancel() }

        let bibleID = versionId
        let ranges = [textLang.apiLanguageTag]
        let response = await withDeadline(VerseTiming.deadline) {
            try? await YouVersionAPI.Search.unified(matching: q, bibleID: bibleID, languageRanges: ranges)
        }

        // Write results only if this is still the query on screen.
        guard !Task.isCancelled, trimmedQuery == q else { return }
        slowTimer.cancel()
        searchedQuery = q

        guard let response else {
            phase = .failed
            return
        }

        var seen = Set<String>()
        let refs = response.references
            .filter { $0.verseStart != nil }
            .map { PassageRef($0) }
            .filter { seen.insert($0.id).inserted }
            .prefix(Self.maxResults)

        phase = refs.isEmpty ? .empty : .results(Array(refs))
    }
}

#Preview {
    @Previewable @State var isSearching = false
    ScrollView {
        DiscoverSearchView(isSearching: $isSearching)
            .padding(.horizontal, ValleyTheme.margin)
    }
    .environment(LanguageProfileStore())
    .environment(AppRouter())
    .environment(LibraryStore())
}
