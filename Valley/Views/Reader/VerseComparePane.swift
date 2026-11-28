import SwiftUI
import YouVersionPlatform

// Compare (PLAN W1-3). Licensed Scripture only: every block comes from VerseText (a licensed
// version) and carries its abbreviation; copyright captions sit under the text. There is no
// machine translation anywhere in this file.
//
// - Bilingual reader with TranslateTarget.licensed(heart): the selection with two verses of
//   context each side, primary then heart for each verse, plus a Side by side button.
// - Everyone else: up to five licensed versions in the reader's language
//   (YouVersionAPI.Bible.permittedVersions), dropping any the key may not show. If one or none
//   remain, the selection in context in the reader's own version, with `compareOnlyOne` (only when
//   the reader's language has its own licensed version). If the version lookup fails or times out,
//   the same window with a failure line and Try again, so the pane is never a dead end.

struct VerseComparePane: View {
    private let ref: PassageRef

    init(ref: PassageRef) {
        self.ref = ref
    }

    @Environment(LanguageProfileStore.self) private var languages
    @Environment(AppRouter.self) private var router

    @State private var layout: CompareLayout = .resolving
    @State private var slow = false
    @State private var showParallel = false
    @State private var primaryAbbr: String?
    @State private var heartAbbr: String?
    @State private var primaryCopyright: String?
    @State private var heartCopyright: String?
    /// Bumped by Try again after a failed version lookup; part of `loadKey`.
    @State private var attempt = 0

    private var profile: LanguageProfile { languages.profile }
    private var primary: AppLang { profile.primary }
    private var target: TranslateTarget { TranslateTarget.resolve(for: profile) }
    private var licensedHeart: AppLang? {
        if case .licensed(let heart) = target { return heart }
        return nil
    }
    /// Everything that changes what the pane loads.
    private var loadKey: String {
        "\(ref.id)|\(primary.rawValue)|\(licensedHeart?.rawValue ?? "-")|\(attempt)"
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                Text(verbatim: ref.label(in: primary))
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)

                if !BibleService.hasNativeVersion(for: primary) {
                    // e.g. Malay: the reader's own version is BSB.
                    Label(VerseActionStrings.t(.noLicensed, primary, primary.displayName, primaryAbbr ?? "—"),
                          systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(ValleyTheme.metaText)
                }

                content
            }
            .padding(.horizontal, ValleyTheme.margin)
            .padding(.vertical, 12)
        }
        .background(ValleyTheme.canvas)
        .navigationTitle(VerseActionStrings.t(.compare, primary))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if case .bilingual = layout {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showParallel = true } label: {
                        Label(VerseActionStrings.t(.sideBySide, primary), systemImage: "rectangle.split.2x1")
                    }
                    .accessibilityLabel(VerseActionStrings.t(.sideBySide, primary))
                }
            }
        }
        .fullScreenCover(isPresented: $showParallel) {
            if let heart = licensedHeart {
                ParallelPassageView(center: ref, primary: primary, secondary: heart)
            }
        }
        .onChange(of: router.dismissTransientSheets) { _, _ in showParallel = false }
        .task(id: loadKey) { await load() }
        .task(id: loadKey) {
            // "Still working…" if the pane is still resolving after VerseTiming.slowAfter.
            slow = false
            try? await Task.sleep(for: .seconds(VerseTiming.slowAfter))
            guard !Task.isCancelled, layout == .resolving else { return }
            slow = true
        }
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        switch layout {
        case .resolving:
            HStack(spacing: 8) {
                ProgressView()
                Text(ShellStrings.t(slow ? .stillWorking : .loading, primary))
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .accessibilityElement(children: .combine)

        case .bilingual(let heart, let verses):
            ForEach(verses, id: \.self) { verse in
                verseGroup(verse) {
                    CompareVerseBlock(ref: single(verse), versionId: BibleService.versionId(for: primary),
                                      caption: languageCaption(primary, primaryAbbr),
                                      uiLang: primary)
                    CompareVerseBlock(ref: single(verse), versionId: BibleService.versionId(for: heart),
                                      caption: languageCaption(heart, heartAbbr),
                                      uiLang: primary)
                }
            }
            copyrightFooter([primaryCopyright, heartCopyright])
            Button { showParallel = true } label: {
                Label(VerseActionStrings.t(.sideBySide, primary), systemImage: "rectangle.split.2x1")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
            .buttonStyle(.bordered)

        case .versions(let rows):
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: row.abbreviation ?? "—")
                            .font(.subheadline.weight(.bold))
                        if let title = row.title {
                            Text(verbatim: title)
                                .font(.caption)
                                .foregroundStyle(ValleyTheme.metaText)
                                .lineLimit(2)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    CompareVerseBlock(ref: ref, versionId: row.id, caption: nil, uiLang: primary,
                                      initial: row.outcome)
                    if let copyright = row.copyright {
                        Text(verbatim: copyright)
                            .font(.caption2)
                            .foregroundStyle(ValleyTheme.metaText)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(ValleyTheme.card, in: .rect(cornerRadius: ValleyTheme.cardRadius))
            }

        case .single(let verses, let lookupFailed):
            ForEach(verses, id: \.self) { verse in
                verseGroup(verse) {
                    CompareVerseBlock(ref: single(verse), versionId: BibleService.versionId(for: primary),
                                      caption: primaryAbbr ?? "—", uiLang: primary)
                }
            }
            copyrightFooter([primaryCopyright])
            if lookupFailed {
                // The version list did not load: say so and offer a retry, never "only one version".
                HStack(spacing: 12) {
                    Text(ShellStrings.failure(primary))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    RetryButton(lang: primary) { attempt += 1 }
                }
            } else if BibleService.hasNativeVersion(for: primary) {
                // Only true when the lookup succeeded and the reader's language has its own version
                // (Malay reads BSB English and already shows `noLicensed` above).
                Label(VerseActionStrings.t(.compareOnlyOne, primary, primary.displayName), systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(ValleyTheme.metaText)
            }
        }
    }

    /// One verse of the context window: verse number, then its blocks. The selected verse
    /// carries a 3 pt accent bar.
    private func verseGroup<Blocks: View>(_ verse: Int, @ViewBuilder blocks: () -> Blocks) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Rectangle()
                .fill(isSelected(verse) ? ValleyTheme.accent : Color.clear)
                .frame(width: 3)
                .accessibilityHidden(true)
            Text(verbatim: "\(verse)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(ValleyTheme.metaText)
                .accessibilityLabel(ReaderStrings.t(.verseNumber, primary, verse))
            VStack(alignment: .leading, spacing: 10) {
                blocks()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func copyrightFooter(_ lines: [String?]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(lines.compactMap { $0 }.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line)
                    .font(.caption2)
                    .foregroundStyle(ValleyTheme.metaText)
            }
        }
        .padding(.top, 4)
    }

    /// Bilingual captions name the language of the text actually shown (ms reads BSB, English).
    private func languageCaption(_ lang: AppLang, _ abbr: String?) -> String {
        "\(sourceLanguage(forReading: lang).displayName) · \(abbr ?? "—")"
    }

    private func single(_ verse: Int) -> PassageRef {
        PassageRef(bookId: ref.bookId, chapter: ref.chapter, verse: verse)
    }

    private func isSelected(_ verse: Int) -> Bool {
        let start = ref.verseStart ?? 1
        return (start...(ref.verseEnd ?? start)).contains(verse)
    }

    // MARK: Loading (every network wait bounded by withDeadline)

    private func load() async {
        let startRef = ref, startKey = loadKey
        let p = primary, heart = licensedHeart
        let book = ref.bookId, chapter = ref.chapter
        layout = .resolving

        async let count = withDeadline(VerseTiming.deadline) { () async -> Int? in
            await BibleService.verseCount(bookId: book, chapter: chapter, lang: p)
        }
        async let pAbbr = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.abbreviation(for: p)
        }
        async let pCopy = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.copyrightCaption(for: p)
        }

        if let heart {
            async let hAbbr = withDeadline(VerseTiming.deadline) { () async -> String? in
                await BibleService.abbreviation(for: heart)
            }
            async let hCopy = withDeadline(VerseTiming.deadline) { () async -> String? in
                await BibleService.copyrightCaption(for: heart)
            }
            let (c, pa, pc, ha, hc) = await (count, pAbbr, pCopy, hAbbr, hCopy)
            guard !Task.isCancelled, startRef == ref, startKey == loadKey else { return }
            primaryAbbr = pa; primaryCopyright = pc
            heartAbbr = ha; heartCopyright = hc
            layout = .bilingual(heart: heart, verses: Self.window(around: startRef, radius: 2, count: c))
            return
        }

        async let rows = Self.versionRows(for: startRef, primary: p)
        let (c, pa, pc, r) = await (count, pAbbr, pCopy, rows)
        guard !Task.isCancelled, startRef == ref, startKey == loadKey else { return }
        primaryAbbr = pa; primaryCopyright = pc
        if let r, r.count > 1 {
            layout = .versions(r)
        } else {
            layout = .single(verses: Self.window(around: startRef, radius: 2, count: c), lookupFailed: r == nil)
        }
    }

    /// Verses `start-radius ... end+radius`, clamped to `1...count`. With no count, only the selection.
    static func window(around ref: PassageRef, radius: Int, count: Int?) -> [Int] {
        let start = ref.verseStart ?? 1
        let end = max(start, ref.verseEnd ?? start)
        guard let count, count >= 1 else { return Array(start...end) }
        let lower = max(1, start - radius)
        let upper = max(lower, min(count, end + radius))
        return Array(lower...upper)
    }

    /// Up to five licensed versions in the reader's language, the reader's own version first,
    /// with their names and the selection's text. Rows the key may not show are dropped.
    /// The whole lookup (ids, then names and text) shares one VerseTiming.deadline.
    /// nil means the lookup failed or timed out; [] means it succeeded with no versions.
    private static func versionRows(for ref: PassageRef, primary: AppLang) async -> [CompareRow]? {
        let tag = primary.apiLanguageTag
        let readerVersion = BibleService.versionId(for: primary)
        let loaded = await withDeadline(VerseTiming.deadline) { () async -> [CompareRow]? in
            guard let ids = (try? await YouVersionAPI.Bible.permittedVersions(forLanguageTag: tag))?.map(\.id)
            else { return nil }
            guard !ids.isEmpty else { return [] }
            var ordered = [readerVersion]
            for id in ids where !ordered.contains(id) { ordered.append(id) }
            let chosen = Array(ordered.prefix(5))

            return await withTaskGroup(of: CompareRow.self) { group in
                for (index, id) in chosen.enumerated() {
                    group.addTask {
                        async let version = try? BibleVersionRepository.shared.version(withId: id)
                        async let outcome = VerseText.plain(ref, versionId: id)
                        let (v, o) = await (version, outcome)
                        return CompareRow(order: index, id: id,
                                          abbreviation: v?.localizedAbbreviation ?? v?.abbreviation,
                                          title: v?.localizedTitle ?? v?.title,
                                          copyright: Self.firstLine(v?.copyright),
                                          outcome: o)
                    }
                }
                var rows: [CompareRow] = []
                for await row in group { rows.append(row) }
                return rows
            }
        }
        guard let loaded else { return nil }
        return loaded
            .filter { $0.outcome != .notPermitted }
            .sorted { $0.order < $1.order }
    }

    private nonisolated static func firstLine(_ text: String?) -> String? {
        text?.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty }
    }
}

// MARK: - Model

private enum CompareLayout: Equatable {
    case resolving
    case bilingual(heart: AppLang, verses: [Int])
    case versions([CompareRow])
    case single(verses: [Int], lookupFailed: Bool)
}

private struct CompareRow: Identifiable, Equatable, Sendable {
    let order: Int
    let id: Int
    let abbreviation: String?
    let title: String?
    let copyright: String?
    let outcome: VerseTextOutcome
}

// MARK: - Block

/// One licensed text block with its own states: inline progress, "Still working…" after
/// VerseTiming.slowAfter, failure + Try again on `.unavailable` / `.timedOut` (VerseText gives up
/// by VerseTiming.deadline), and nothing at all on `.notPermitted`.
private struct CompareVerseBlock: View {
    let ref: PassageRef
    let versionId: Int
    let caption: String?
    let uiLang: AppLang
    /// An outcome already fetched by the caller; used for the first attempt only.
    var initial: VerseTextOutcome? = nil

    private enum Phase: Equatable { case loading, slow, text(String), failed, hidden }

    @State private var phase: Phase = .loading
    @State private var attempt = 0

    private var key: String { "\(ref.id)|\(versionId)|\(attempt)" }

    var body: some View {
        if phase != .hidden {
            VStack(alignment: .leading, spacing: 4) {
                if let caption {
                    Text(verbatim: caption)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ValleyTheme.metaText)
                }
                state
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .task(id: key) { await load() }
            .task(id: key) {
                try? await Task.sleep(for: .seconds(VerseTiming.slowAfter))
                guard !Task.isCancelled, phase == .loading else { return }
                phase = .slow
            }
        }
    }

    @ViewBuilder private var state: some View {
        switch phase {
        case .loading, .slow:
            HStack(spacing: 8) {
                ProgressView()
                if phase == .slow {
                    Text(ShellStrings.t(.stillWorking, uiLang))
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(minHeight: 44)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(ShellStrings.t(phase == .slow ? .stillWorking : .loading, uiLang))
        case .text(let text):
            Text(verbatim: text)
                .font(.system(.body, design: .serif))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        case .failed:
            HStack(spacing: 12) {
                Text(ShellStrings.failure(uiLang))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                RetryButton(lang: uiLang) { attempt += 1 }
            }
        case .hidden:
            EmptyView()
        }
    }

    private func load() async {
        let startKey = key
        let outcome: VerseTextOutcome
        if attempt == 0, let initial {
            outcome = initial
        } else {
            phase = .loading
            outcome = await VerseText.plain(ref, versionId: versionId)
        }
        guard !Task.isCancelled, startKey == key else { return }
        switch outcome {
        case .text(let text): phase = .text(text)
        case .notPermitted: phase = .hidden
        case .unavailable, .timedOut: phase = .failed
        }
    }
}
