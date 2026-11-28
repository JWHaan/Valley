import SwiftUI
import YouVersionPlatform

// Side by side (PLAN W1-3). Full-screen cover from Compare for a bilingual reader with a
// licensed heart-language version. Shows the selected verse with five verses of context each
// side, in both licensed versions, one verse per block (never the whole chapter). Two columns
// at widths of 600 pt or more; stacked pairs otherwise (iPhone). No machine translation.

struct ParallelPassageView: View {
    private let center: PassageRef
    private let primary: AppLang
    private let secondary: AppLang

    init(center: PassageRef, primary: AppLang, secondary: AppLang) {
        self.center = center
        self.primary = primary
        self.secondary = secondary
    }

    @Environment(\.dismiss) private var dismiss

    @State private var verses: [Int]?
    @State private var slow = false
    @State private var width: CGFloat = 0
    @State private var primaryAbbr: String?
    @State private var secondaryAbbr: String?
    @State private var primaryCopyright: String?
    @State private var secondaryCopyright: String?

    private static let radius = 5
    private static let twoColumnWidth: CGFloat = 600

    private var loadKey: String { "\(center.id)|\(primary.rawValue)|\(secondary.rawValue)" }
    private var isWide: Bool { width >= Self.twoColumnWidth }
    private var primaryVersion: Int { BibleService.versionId(for: primary) }
    private var secondaryVersion: Int { BibleService.versionId(for: secondary) }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if let verses {
                        if isWide { columnHeaders }
                        ForEach(verses, id: \.self) { verse in
                            row(verse)
                        }
                        footer
                    } else {
                        resolving
                    }
                }
                .padding(.horizontal, ValleyTheme.margin)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .background(ValleyTheme.canvas)
            .navigationTitle(Text(verbatim: center.label(in: primary)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                    }
                    .accessibilityLabel(ShellStrings.t(.close, primary))
                }
            }
        }
        .task(id: loadKey) { await load() }
        .task(id: loadKey) {
            slow = false
            try? await Task.sleep(for: .seconds(VerseTiming.slowAfter))
            guard !Task.isCancelled, verses == nil else { return }
            slow = true
        }
    }

    // MARK: Layout

    private var resolving: some View {
        HStack(spacing: 8) {
            ProgressView()
            Text(ShellStrings.t(slow ? .stillWorking : .loading, primary))
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var columnHeaders: some View {
        HStack(alignment: .top, spacing: 16) {
            Color.clear.frame(width: 3 + 10 + numberWidth)
                .accessibilityHidden(true)
            Text(verbatim: header(primary, primaryAbbr))
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: header(secondary, secondaryAbbr))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(ValleyTheme.metaText)
        .accessibilityAddTraits(.isHeader)
    }

    @ScaledMetric(relativeTo: .caption) private var numberWidth: CGFloat = 22

    private func row(_ verse: Int) -> some View {
        let ref = PassageRef(bookId: center.bookId, chapter: center.chapter, verse: verse)
        return HStack(alignment: .top, spacing: 10) {
            Rectangle()
                .fill(isSelected(verse) ? ValleyTheme.accent : Color.clear)
                .frame(width: 3)
                .accessibilityHidden(true)
            Text(verbatim: "\(verse)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(ValleyTheme.metaText)
                .frame(minWidth: numberWidth, alignment: .leading)
                .accessibilityLabel(ReaderStrings.t(.verseNumber, primary, verse))
            if isWide {
                HStack(alignment: .top, spacing: 16) {
                    ParallelVerseBlock(ref: ref, versionId: primaryVersion, caption: nil, uiLang: primary)
                    ParallelVerseBlock(ref: ref, versionId: secondaryVersion, caption: nil, uiLang: primary)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ParallelVerseBlock(ref: ref, versionId: primaryVersion,
                                       caption: header(primary, primaryAbbr), uiLang: primary)
                    ParallelVerseBlock(ref: ref, versionId: secondaryVersion,
                                       caption: header(secondary, secondaryAbbr), uiLang: primary)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array([primaryCopyright, secondaryCopyright].compactMap { $0 }.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line)
                    .font(.caption2)
                    .foregroundStyle(ValleyTheme.metaText)
            }
        }
        .padding(.top, 8)
    }

    /// "English · BSB", naming the language of the text actually shown (ms reads BSB).
    private func header(_ lang: AppLang, _ abbr: String?) -> String {
        "\(sourceLanguage(forReading: lang).displayName) · \(abbr ?? "—")"
    }

    private func isSelected(_ verse: Int) -> Bool {
        let start = center.verseStart ?? 1
        return (start...max(start, center.verseEnd ?? start)).contains(verse)
    }

    // MARK: Loading (every network wait bounded by withDeadline)

    private func load() async {
        let startKey = loadKey, startCenter = center
        let p = primary, s = secondary, book = center.bookId, chapter = center.chapter
        verses = nil

        async let pCount = withDeadline(VerseTiming.deadline) { () async -> Int? in
            await BibleService.verseCount(bookId: book, chapter: chapter, lang: p)
        }
        async let sCount = withDeadline(VerseTiming.deadline) { () async -> Int? in
            await BibleService.verseCount(bookId: book, chapter: chapter, lang: s)
        }
        async let pAbbr = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.abbreviation(for: p)
        }
        async let sAbbr = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.abbreviation(for: s)
        }
        async let pCopy = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.copyrightCaption(for: p)
        }
        async let sCopy = withDeadline(VerseTiming.deadline) { () async -> String? in
            await BibleService.copyrightCaption(for: s)
        }
        let (pc, sc, pa, sa, pcr, scr) = await (pCount, sCount, pAbbr, sAbbr, pCopy, sCopy)
        guard !Task.isCancelled, startKey == loadKey, startCenter == center else { return }

        primaryAbbr = pa
        secondaryAbbr = sa
        primaryCopyright = pcr
        secondaryCopyright = scr
        // The shorter chapter wins when both versions report a count.
        let count: Int? = switch (pc, sc) {
        case let (a?, b?): min(a, b)
        case let (a?, nil): a
        case let (nil, b?): b
        case (nil, nil): nil
        }
        verses = Self.window(around: startCenter, radius: Self.radius, count: count)
    }

    /// `max(1, v-5)...min(count, v+5)` around the selection. With no count the upper end is the
    /// selection itself, so no block asks for a verse past the end of the chapter.
    static func window(around ref: PassageRef, radius: Int, count: Int?) -> [Int] {
        let start = ref.verseStart ?? 1
        let end = max(start, ref.verseEnd ?? start)
        let lower = max(1, start - radius)
        let upper: Int
        if let count, count >= 1 {
            upper = max(lower, min(count, end + radius))
        } else {
            upper = end
        }
        return Array(lower...upper)
    }
}

// MARK: - Block

/// One verse of one licensed version, with its own states: inline progress, "Still working…"
/// after VerseTiming.slowAfter, failure + Try again on `.unavailable` / `.timedOut` (VerseText
/// gives up by VerseTiming.deadline), and nothing at all on `.notPermitted`.
private struct ParallelVerseBlock: View {
    let ref: PassageRef
    let versionId: Int
    let caption: String?
    let uiLang: AppLang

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
        phase = .loading
        let outcome = await VerseText.plain(ref, versionId: versionId)
        guard !Task.isCancelled, startKey == key else { return }
        switch outcome {
        case .text(let text): phase = .text(text)
        case .notPermitted: phase = .hidden
        case .unavailable, .timedOut: phase = .failed
        }
    }
}
