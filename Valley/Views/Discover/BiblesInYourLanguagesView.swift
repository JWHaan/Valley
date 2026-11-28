import SwiftUI
import YouVersionPlatform

// "Bibles in your languages" (PLAN W1-5). Pushed from the Discover Bibles tile (W1-4).
// Expects LanguageProfileStore in the environment.
//
// Every count and name here comes from the YouVersion API for Valley's app key: the count is
// `permittedVersions(forLanguageTag:)` and the names are `BibleVersionRepository` lookups.
// Nothing is invented: a language with no licensed version says so. Every wait goes through
// withDeadline (loading at 0 s, "Still working…" from VerseTiming.slowAfter, failed + Try again by
// VerseTiming.deadline). One-language readers see no language headings and no other-languages list.

struct BiblesInYourLanguagesView: View {
    @Environment(LanguageProfileStore.self) private var languages

    @State private var showsInlineTitle = false

    init() {}

    private var lang: AppLang { languages.profile.primary }
    private var title: String { BiblesStrings.t(.biblesTitle, lang) }

    /// Primary first, then the heart language when the reader has a different one.
    private var yourLanguages: [AppLang] {
        var result = [languages.profile.primary]
        if let heart = languages.profile.effectiveHeart, heart != result[0] {
            result.append(heart)
        }
        return result
    }

    private var otherLanguages: [AppLang] {
        AppLang.allCases.filter { !yourLanguages.contains($0) }
    }

    var body: some View {
        let multilingual = languages.profile.isMultilingual
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text(title)
                    .font(.largeTitle.bold())
                    .foregroundStyle(ValleyTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                ForEach(yourLanguages, id: \.self) { language in
                    LanguageBiblesSection(
                        language: language,
                        uiLang: lang,
                        showsHeading: multilingual,
                        isReadingLanguage: true
                    )
                    .id(language)
                }

                if multilingual, !otherLanguages.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(BiblesStrings.t(.otherSupported, lang))
                            .font(.title2.bold())
                            .foregroundStyle(ValleyTheme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.bottom, 4)
                        ForEach(otherLanguages, id: \.self) { language in
                            OtherLanguageRow(language: language, uiLang: lang)
                                .id(language)
                            if language != otherLanguages.last {
                                Divider()
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, ValleyTheme.margin)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > 48
        } action: { _, scrolledPastHeading in
            showsInlineTitle = scrolledPastHeading
        }
        .background(Color(.systemBackground))
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                    .opacity(showsInlineTitle ? 1 : 0)
                    .accessibilityHidden(!showsInlineTitle)
            }
        }
    }
}

// MARK: - Loading

/// What the API says about one language for Valley's key.
private struct LanguageBibles: Equatable, Sendable {
    /// Abbreviation of the version Valley reads for this language ("CSBS"); for Malay the fallback ("BSB").
    let readingAbbreviation: String?
    /// Exact `permittedVersions` count; nil when Valley has no native version (no call is made).
    let licensedCount: Int?
    /// Up to `BiblesLoader.maxNames` names, the version Valley reads first when it is licensed.
    let versions: [VersionName]
}

private struct VersionName: Equatable, Sendable, Identifiable {
    let id: Int
    let name: String
    let abbreviation: String?
}

private enum BiblesLoader {
    static let maxNames = 5

    /// Nil means the count call failed or ran past VerseTiming.deadline. Names that miss the
    /// remaining budget are left out rather than guessed.
    static func load(_ language: AppLang) async -> LanguageBibles? {
        let clock = ContinuousClock()
        let started = clock.now

        async let abbreviation: String? = withDeadline(VerseTiming.deadline) {
            await BibleService.abbreviation(for: language)
        }

        guard BibleService.hasNativeVersion(for: language) else {
            return LanguageBibles(readingAbbreviation: await abbreviation, licensedCount: nil, versions: [])
        }

        let tag = language.apiLanguageTag
        let permitted: [YouVersionAPI.Bible.BibleVersionMinimalInfo]? = await withDeadline(VerseTiming.deadline) {
            try? await YouVersionAPI.Bible.permittedVersions(forLanguageTag: tag)
        }
        let readingAbbreviation = await abbreviation
        guard let permitted, !Task.isCancelled else { return nil }

        var ids: [Int] = []
        for info in permitted where !ids.contains(info.id) {
            ids.append(info.id)
        }
        let readingId = BibleService.versionId(for: language)
        if let index = ids.firstIndex(of: readingId) {
            ids.remove(at: index)
            ids.insert(readingId, at: 0)
        }
        let chosen = Array(ids.prefix(maxNames))

        let elapsed = seconds(started.duration(to: clock.now))
        let budget = VerseTiming.deadline - elapsed
        let versions = budget > 0.25 ? await names(for: chosen, budget: budget) : []

        return LanguageBibles(readingAbbreviation: readingAbbreviation, licensedCount: ids.count, versions: versions)
    }

    private static func names(for ids: [Int], budget: Double) async -> [VersionName] {
        await withTaskGroup(of: (Int, VersionName?).self) { group in
            for (index, id) in ids.enumerated() {
                group.addTask {
                    let version: BibleVersion? = await withDeadline(budget) {
                        try? await BibleVersionRepository.shared.version(withId: id)
                    }
                    guard let version else { return (index, nil) }
                    let abbreviation = version.localizedAbbreviation ?? version.abbreviation
                    let name = version.localizedTitle ?? version.title ?? abbreviation
                    guard let name, !name.isEmpty else { return (index, nil) }
                    return (index, VersionName(id: id, name: name, abbreviation: abbreviation))
                }
            }
            var found: [(Int, VersionName)] = []
            for await (index, name) in group {
                if let name { found.append((index, name)) }
            }
            return found.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }

    private static func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}

// MARK: - Section

private struct LanguageBiblesSection: View {
    let language: AppLang
    let uiLang: AppLang
    let showsHeading: Bool
    /// True for the reader's own languages: shows "You read" and marks that version.
    let isReadingLanguage: Bool

    private enum Phase: Equatable {
        case loading
        case loaded(LanguageBibles)
        case failed
    }

    @State private var phase: Phase = .loading
    @State private var isSlow = false
    @State private var attempt = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showsHeading {
                VStack(alignment: .leading, spacing: 0) {
                    Text(language.displayName)
                        .font(.title3.bold())
                        .foregroundStyle(ValleyTheme.ink)
                    if language.englishName != language.displayName {
                        Text(language.englishName)
                            .font(.footnote)
                            .foregroundStyle(ValleyTheme.metaText)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: attempt) {
            phase = .loading
            isSlow = false
            let result = await BiblesLoader.load(language)
            guard !Task.isCancelled else { return }
            phase = result.map(Phase.loaded) ?? .failed
        }
        .task(id: attempt) {
            try? await Task.sleep(for: .seconds(VerseTiming.slowAfter))
            guard !Task.isCancelled, phase == .loading else { return }
            isSlow = true
        }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            HStack(spacing: 8) {
                ProgressView()
                Text(ShellStrings.t(isSlow ? .stillWorking : .loading, uiLang))
            }
            .font(.subheadline)
            .foregroundStyle(ValleyTheme.metaText)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .accessibilityElement(children: .combine)

        case .failed:
            VStack(alignment: .leading, spacing: 8) {
                Text(ShellStrings.failure(uiLang))
                    .font(.subheadline)
                    .foregroundStyle(ValleyTheme.metaText)
                    .fixedSize(horizontal: false, vertical: true)
                RetryButton(lang: uiLang) {
                    attempt += 1
                }
            }

        case .loaded(let bibles):
            loaded(bibles)
        }
    }

    @ViewBuilder
    private func loaded(_ bibles: LanguageBibles) -> some View {
        if let count = bibles.licensedCount {
            if isReadingLanguage {
                youReadLine(bibles.readingAbbreviation)
            }
            if count == 0 {
                noneLine
            } else {
                Text(BiblesStrings.t(.licensedCount, uiLang, "\(count)"))
                    .font(.headline)
                    .foregroundStyle(ValleyTheme.ink)
                if !bibles.versions.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(bibles.versions) { version in
                            VersionRow(
                                version: version,
                                isReading: isReadingLanguage && version.id == BibleService.versionId(for: language),
                                readingLabel: BiblesStrings.t(.readingThis, uiLang)
                            )
                            if version.id != bibles.versions.last?.id {
                                Divider()
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .valleyCard()
                }
            }
        } else {
            // No native version (Malay): say so plainly, and for a language the reader reads,
            // name the version Valley falls back to.
            noneLine
            if isReadingLanguage, let abbreviation = bibles.readingAbbreviation {
                Text(VerseActionStrings.t(.noLicensed, uiLang, language.displayName, abbreviation))
                    .font(.subheadline)
                    .foregroundStyle(ValleyTheme.metaText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func youReadLine(_ abbreviation: String?) -> some View {
        Label {
            Text(BiblesStrings.t(.youRead, uiLang, abbreviation ?? "—"))
        } icon: {
            Image(systemName: "book")
        }
        .font(.subheadline)
        .foregroundStyle(ValleyTheme.metaText)
    }

    private var noneLine: some View {
        Text(BiblesStrings.t(.noneLicensed, uiLang))
            .font(.headline)
            .foregroundStyle(ValleyTheme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct VersionRow: View {
    let version: VersionName
    let isReading: Bool
    let readingLabel: String

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(version.name)
                    .font(.body)
                    .foregroundStyle(ValleyTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let abbreviation = version.abbreviation, abbreviation != version.name {
                    Text(abbreviation)
                        .font(.footnote)
                        .foregroundStyle(ValleyTheme.metaText)
                }
            }
            Spacer(minLength: 8)
            if isReading {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 10)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isReading ? readingLabel : "")
    }
}

// MARK: - Other languages

/// A language Valley supports that the reader does not read. Collapsed by default; the API is
/// only asked once the reader opens it.
private struct OtherLanguageRow: View {
    let language: AppLang
    let uiLang: AppLang

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(language.displayName)
                            .font(.body)
                            .foregroundStyle(ValleyTheme.ink)
                        if language.englishName != language.displayName {
                            Text(language.englishName)
                                .font(.footnote)
                                .foregroundStyle(ValleyTheme.metaText)
                        }
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(BiblesStrings.t(isExpanded ? .hideVersions : .showVersions, uiLang))
            .accessibilityAddTraits(.isButton)

            if isExpanded {
                LanguageBiblesSection(
                    language: language,
                    uiLang: uiLang,
                    showsHeading: false,
                    isReadingLanguage: false
                )
                .padding(.bottom, 8)
                .transition(.opacity)
            }
        }
    }
}
