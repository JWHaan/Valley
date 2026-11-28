import SwiftUI
import UIKit
import YouVersionPlatform

// OWNER: Kynaston. Inline Peek for multilingual readers (the Bible tab picks it in ReaderScreenView).
//
// A chapter reader drawn verse by verse with the SDK's BibleTextView, so a second-language
// verse can drop in right underneath the one you tapped:
//   tap a verse → bottom bar → "Peek in 简体中文" → that verse appears below, in the heart language.
// Several peeks can be open at once; the peek language can be changed any time and open peeks
// update in place, keeping your place in the chapter.
//
// Why not BibleReaderView: it draws the whole chapter in one text view and takes every tap,
// so nothing can be placed between its verses (see the notes in ReaderScreenView).
// The SDK caches a chapter per version, so drawing it verse by verse loads it once.
//
// Only used for multilingual readers (ReaderScreenView decides). One-language readers keep
// the standard YouVersion reader, unchanged.

struct InlinePeekReaderView: View {
    /// Verse whose full action sheet (VerseActionSheet) is open, from the drawer's More tile.
    @State private var moreRef: PassageRef?
    @Environment(LanguageProfileStore.self) private var profileStore

    @State private var bookId: String
    @State private var chapter: Int
    @State private var peekLang: AppLang
    /// The Bible version shown in peeks (any licensed translation, not only Valley's default).
    @State private var peekVersionId: Int
    /// Licensed translations per language, for the Change menu. Loaded once.
    @State private var versionsByLang: [AppLang: [PeekVersion]] = [:]

    @State private var verseCount: Int?
    @State private var chapterCount: Int?
    @State private var bookTitle: String?
    @State private var abbreviations: [AppLang: String] = [:]
    @State private var loadFailed = false
    @State private var reloadToken = 0

    /// Tapped verses, exactly as the SDK reported them (drives YouVersion's own selection look).
    @State private var selectedRefs: Set<BibleReference> = []
    /// The reading Bible version (for Copy / Share links and titles, like the standard reader).
    @State private var primaryVersion: BibleVersion?
    @State private var openPeeks: Set<Int> = []
    /// Verse to bring into view once the chapter has rendered (the passage you opened).
    @State private var scrollTarget: Int?
    @State private var peekTrigger = 0
    @State private var copiedTrigger = 0
    /// Peek verse text by "lang.book.chapter.verse", loaded once.
    @State private var peekTexts: [String: String] = [:]
    /// First line of each peek Bible's copyright, by version id (required credit for the text).
    @State private var copyrights: [Int: String] = [:]

    init(initialRef: PassageRef, peekLanguage: AppLang) {
        _bookId = State(initialValue: initialRef.bookId)
        _chapter = State(initialValue: initialRef.chapter)
        _peekLang = State(initialValue: peekLanguage)
        _peekVersionId = State(initialValue: BibleService.versionId(for: peekLanguage))
        _scrollTarget = State(initialValue: initialRef.verseStart)
    }

    private var primary: AppLang { profileStore.profile.primary }
    private var selectedVerseNumbers: [Int] { selectedRefs.compactMap(\.verseStart).sorted() }

    /// Languages we can actually peek into: a licensed Bible that differs from the reading one.
    private var peekChoices: [AppLang] {
        AppLang.allCases.filter {
            $0 != primary && BibleService.hasNativeVersion(for: $0)
                && BibleService.versionId(for: $0) != BibleService.versionId(for: primary)
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    chapterHeader
                    content
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 140)
            }
            .task(id: "\(bookId).\(chapter).\(primary.rawValue).\(reloadToken)") { await loadChapter() }
            .task(id: primary) { await loadVersions() }
            // BibleTextView tags each paragraph with its first verse number; jump to the one
            // holding the passage we opened, once, after the chapter first renders.
            .onPreferenceChange(ChapterScrollAnchorsKey.self) { anchors in
                guard let target = scrollTarget, let anchors,
                      let blockId = anchors.blockFirstVerse(forTargetVerse: target) else { return }
                scrollTarget = nil
                DispatchQueue.main.async { proxy.scrollTo(blockId, anchor: .top) }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !selectedRefs.isEmpty {
                VerseActionDrawer(
                    selection: selectedRefs,
                    uiLang: primary,
                    peekTitle: peekChoices.isEmpty ? nil : InlinePeekStrings.t(.peekIn, primary, peekLang.displayName),
                    isPeekOpen: !selectedVerseNumbers.isEmpty && selectedVerseNumbers.allSatisfy(openPeeks.contains),
                    share: shareLink,
                    onPeek: togglePeekForSelection,
                    onCopy: { Task { await copySelection() } },
                    onAddColor: { hex in
                        ReaderHighlights.add(hex, to: selectedRefs)
                        selectedRefs = []
                    },
                    onRemoveColor: { hex in
                        ReaderHighlights.remove(hex, from: selectedRefs)
                        selectedRefs = []
                    },
                    onMore: {
                        if let first = selectedRefs.min(by: { ($0.verseStart ?? 0) < ($1.verseStart ?? 0) }) {
                            moreRef = PassageRef(first)
                        }
                    }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(item: $moreRef) { ref in
            VerseActionSheet(ref: ref, onClose: { moreRef = nil })
        }
        .animation(.snappy, value: selectedRefs)
        .animation(.snappy, value: openPeeks)
        .navigationTitle(bookTitle.map { "\($0) \(chapter)" } ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .sensoryFeedback(.impact(weight: .light), trigger: peekTrigger)
        .sensoryFeedback(.success, trigger: copiedTrigger)
        .onChange(of: primary) {
            if !peekChoices.contains(peekLang), let first = peekChoices.first {
                peekLang = first
                peekVersionId = BibleService.versionId(for: first)
            }
        }
    }

    // MARK: Content

    private var chapterHeader: some View {
        VStack(spacing: 2) {
            if let bookTitle {
                Text(bookTitle.uppercased())
                    .font(.footnote.weight(.semibold))
                    .tracking(2)
                    .foregroundStyle(.secondary)
            }
            Text("\(chapter)")
                .font(.system(size: 52, design: .serif))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var content: some View {
        if let verseCount, verseCount > 0 {
            ForEach(segments(verseCount: verseCount), id: \.id) { segment in
                textSegment(segment.range)
                if let peek = segment.peekAfter {
                    peekCard(peek)
                        .padding(.top, 4)
                        .padding(.bottom, 10)
                        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity),
                                                removal: .opacity))
                }
            }
        } else if loadFailed {
            ContentUnavailableView {
                Label(InlinePeekStrings.t(.loadFailed, primary), systemImage: "wifi.exclamationmark")
            } actions: {
                Button(PlanStrings.t(.retry, primary)) { reloadToken += 1 }
            }
            .padding(.top, 60)
        } else {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.top, 80)
        }
    }

    /// One run of the chapter in the reading language, drawn exactly like the standard reader.
    /// `nil` range = the whole chapter (no peeks open), which keeps headings and layout default.
    private func textSegment(_ range: ClosedRange<Int>?) -> some View {
        BibleTextView(
            segmentReference(range),
            textOptions: BibleTextOptions(fontFamily: "STIX Two Text", fontSize: 19),
            selectedVerses: $selectedRefs,
            onVerseTap: { reference, _, _, _ in tap(reference) }
        )
        .id("\(bookId).\(chapter).\(primary.rawValue).\(range.map { "\($0.lowerBound)-\($0.upperBound)" } ?? "all")")
        .accessibilityHint(InlinePeekStrings.t(.verseHint, primary))
    }

    /// Splits the chapter after each verse with an open peek: [1...a] peek(a) [a+1...b] peek(b) [b+1...end].
    private func segments(verseCount: Int) -> [(id: String, range: ClosedRange<Int>?, peekAfter: Int?)] {
        let peeks = openPeeks.filter { $0 >= 1 && $0 <= verseCount }.sorted()
        guard !peeks.isEmpty else { return [("all", nil, nil)] }
        var result: [(id: String, range: ClosedRange<Int>?, peekAfter: Int?)] = []
        var start = 1
        for peek in peeks {
            result.append(("\(start)-\(peek)", start...peek, peek))
            start = peek + 1
        }
        if start <= verseCount {
            result.append(("\(start)-\(verseCount)", start...verseCount, nil))
        }
        return result
    }

    private func segmentReference(_ range: ClosedRange<Int>?) -> BibleReference {
        let versionId = BibleService.versionId(for: primary)
        guard let range else { return BibleReference(versionId: versionId, bookId: bookId, chapter: chapter) }
        if range.lowerBound == range.upperBound {
            return BibleReference(versionId: versionId, bookId: bookId, chapter: chapter, verse: range.lowerBound)
        }
        return BibleReference(versionId: versionId, bookId: bookId, chapter: chapter,
                              verseStart: range.lowerBound, verseEnd: range.upperBound)
    }

    private func peekCard(_ n: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Text(peekHeader(n))
                    .font(.caption2.weight(.bold))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                peekLanguageMenu {
                    HStack(spacing: 3) {
                        Text(InlinePeekStrings.t(.change, primary))
                        Image(systemName: "chevron.up.chevron.down").imageScale(.small)
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.accentColor.opacity(0.12), in: .capsule)
                    .contentShape(.capsule)
                }
                .accessibilityLabel(InlinePeekStrings.t(.changeTranslation, primary))
                // Big target: closing the peek shouldn't need a second tap on the verse.
                Button {
                    withAnimation(.snappy) { _ = openPeeks.remove(n) }
                    peekTrigger += 1
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                        .frame(width: 36, height: 36)
                        .contentShape(.rect)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(InlinePeekStrings.t(.closePeek, primary))
            }
            // Plain text of the one verse, not the chapter layout engine: the chapter layout
            // splits some verses (e.g. CSBS Romans 8:1) into separate paragraph blocks, which left
            // a broken line and big empty gaps inside this small card.
            let key = peekKey(n)
            if let text = peekTexts[key] {
                Text(text)
                    .font(.system(size: 17, design: .serif))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .transition(.opacity)
            } else {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .task(id: key) { await loadPeekText(n) }
            }
            if let copyright = copyrights[peekVersionId] {
                Text(copyright)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .padding(.top, 4)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .overlay(alignment: .leading) { Rectangle().fill(Color.accentColor).frame(width: 3) }
        .clipShape(.rect(cornerRadius: 12))
        .animation(.easeOut(duration: 0.2), value: peekTexts[peekKey(n)])
    }

    private func peekKey(_ n: Int) -> String {
        "\(peekVersionId).\(bookId).\(chapter).\(n)"
    }

    private func loadPeekText(_ n: Int) async {
        await loadCopyright(peekVersionId)
        let key = peekKey(n)
        let ref = PassageRef(bookId: bookId, chapter: chapter, verse: n)
        // Plain text of one verse in the chosen version (Evan's VerseText, shared cache).
        if case .text(let text) = await VerseText.plain(ref, versionId: peekVersionId) {
            peekTexts[key] = text
        } else if peekVersionId == BibleService.versionId(for: peekLang),
                  let passage = try? await BibleService.passageText(ref, lang: peekLang) {
            peekTexts[key] = passage.content.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            peekTexts[key] = InlinePeekStrings.t(.verseUnavailable, primary)
        }
    }

    /// "CSBS · © …": the version's copyright notice line, loaded once per version.
    private func loadCopyright(_ versionId: Int) async {
        guard copyrights[versionId] == nil,
              let version = try? await BibleVersionRepository.shared.version(withId: versionId),
              let lines = version.copyright?
                .split(whereSeparator: \.isNewline)
                .map({ $0.trimmingCharacters(in: .whitespaces) })
                .filter({ !$0.isEmpty }),
              // Prefer the line that carries the notice ("©" / "Copyright"), else the first line.
              let line = lines.first(where: { $0.contains("©") || $0.localizedCaseInsensitiveContains("copyright") })
                ?? lines.first else { return }
        let abbr = version.localizedAbbreviation ?? version.abbreviation
        copyrights[versionId] = [abbr, line].compactMap { $0 }.joined(separator: " · ")
    }

    private var currentPeekVersion: PeekVersion? {
        versionsByLang.values.lazy.flatMap { $0 }.first { $0.id == peekVersionId }
    }

    /// Short name of the peek Bible, e.g. "CSBS", "KJV".
    private var peekAbbreviation: String? {
        currentPeekVersion?.abbreviation ?? abbreviations[peekLang]
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            // Read the chapter aloud (Evan's Listen), for the chapter shown here.
            ListenButton(chapter: PassageRef(bookId: bookId, chapter: chapter, verse: 1).chapterOnly, lang: primary)

            Button {
                go(to: chapter - 1)
            } label: {
                Image(systemName: "chevron.left")
            }
            .disabled(chapter <= 1)
            .accessibilityLabel(InlinePeekStrings.t(.previousChapter, primary))

            Button {
                go(to: chapter + 1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(chapterCount.map { chapter >= $0 } ?? true)
            .accessibilityLabel(InlinePeekStrings.t(.nextChapter, primary))

            peekLanguageMenu {
                Label(peekAbbreviation ?? peekLang.displayName, systemImage: "eye")
                    .labelStyle(.titleAndIcon)
                    .font(.footnote.weight(.bold))
            }
            .accessibilityLabel(InlinePeekStrings.t(.peekLanguage, primary))
        }
    }

    /// Languages in the Change menu: heart languages first, then other versions of the reading
    /// language (e.g. KJV next to BSB).
    private var menuLanguages: [AppLang] {
        peekChoices + [primary]
    }

    /// Versions listed for a language: the licensed ones once loaded, else Valley's default.
    private func versions(for lang: AppLang) -> [PeekVersion] {
        let readingId = BibleService.versionId(for: primary)
        let list = versionsByLang[lang] ?? (lang == primary ? [] : [
            PeekVersion(id: BibleService.versionId(for: lang), lang: lang,
                        abbreviation: abbreviations[lang] ?? lang.displayName, title: lang.displayName)
        ])
        return list.filter { $0.id != readingId }
    }

    private func peekLanguageMenu<L: View>(@ViewBuilder label: () -> L) -> some View {
        Menu {
            ForEach(menuLanguages) { lang in
                let list = versions(for: lang)
                if !list.isEmpty {
                    Section(lang.displayName) {
                        ForEach(list) { version in
                            Button {
                                withAnimation(.snappy) {
                                    peekLang = lang
                                    peekVersionId = version.id
                                }
                            } label: {
                                if version.id == peekVersionId {
                                    Label("\(version.abbreviation) · \(version.title)", systemImage: "checkmark")
                                } else {
                                    Text("\(version.abbreviation) · \(version.title)")
                                }
                            }
                        }
                    }
                }
            }
        } label: {
            label()
        }
        .menuActionDismissBehavior(.automatic)
    }

    // MARK: Actions

    /// Like the standard reader: tapping toggles a verse in the selection (several allowed).
    private func tap(_ reference: BibleReference) {
        if let existing = selectedRefs.first(where: { $0.verseStart == reference.verseStart }) {
            selectedRefs.remove(existing)
        } else {
            selectedRefs.insert(reference)
        }
    }

    /// Opens a peek under every selected verse, or closes them if they're all open already.
    private func togglePeekForSelection() {
        let verses = selectedVerseNumbers
        if !verses.isEmpty, verses.allSatisfy(openPeeks.contains) {
            openPeeks.subtract(verses)
        } else {
            openPeeks.formUnion(verses)
            peekTrigger += 1
        }
        selectedRefs = []
    }

    /// The selection merged into ranges, e.g. 28, 29, 30 → 28-30 (as the SDK does).
    private var mergedSelection: [BibleReference] {
        BibleReference.referencesByMerging(references: Array(selectedRefs).sorted())
    }

    /// bible.com link + "Romans 8:28 BSB", built by the SDK exactly as the standard reader does.
    private var shareLink: (url: URL, title: String)? {
        guard let version = primaryVersion, let first = mergedSelection.first,
              let url = version.shareUrl(reference: first) else { return nil }
        let title = mergedSelection
            .map { version.displayTitle(for: $0, includesVersionAbbreviation: true) }
            .joined(separator: ", ")
        return (url, title)
    }

    /// Same format as the standard reader's Copy: verse text, then the reference, then the link.
    private func copySelection() async {
        let refs = mergedSelection
        let link = shareLink
        var texts: [String] = []
        for ref in refs {
            let passage = PassageRef(bookId: ref.bookId, chapter: ref.chapter,
                                     verseStart: ref.verseStart, verseEnd: ref.verseEnd ?? ref.verseStart)
            if let text = try? await BibleService.passageText(passage, lang: primary) {
                texts.append(text.content)
            }
        }
        guard !texts.isEmpty else { return }
        var clip = texts.joined(separator: "\n")
        if let link { clip += "\n\(link.title)\n\(link.url.absoluteString)" }
        UIPasteboard.general.string = clip
        copiedTrigger += 1
        selectedRefs = []
    }

    private func go(to newChapter: Int) {
        guard newChapter >= 1 else { return }
        openPeeks = []
        selectedRefs = []
        scrollTarget = nil
        chapter = newChapter
    }

    // MARK: Loading

    private func loadChapter() async {
        guard chapter >= 1 else { return }
        loadFailed = false
        verseCount = nil
        let count = await BibleService.verseCount(bookId: bookId, chapter: chapter, lang: primary)
        guard !Task.isCancelled else { return }
        guard let count, count > 0 else {
            loadFailed = true
            return
        }
        verseCount = count

        let version = await BibleService.version(for: primary)
        primaryVersion = version
        ReaderHighlights.prepare(versionId: BibleService.versionId(for: primary), bookId: bookId, chapter: chapter)
        if let version, let book = version.book(with: bookId) {
            bookTitle = book.title ?? BookNames.name(bookId, lang: primary)
            chapterCount = book.chapters?.filter { Int($0.id ?? "") != nil }.count
        } else {
            bookTitle = BookNames.name(bookId, lang: primary)
        }
        for lang in Set(peekChoices + [primary]) where abbreviations[lang] == nil {
            abbreviations[lang] = await BibleService.abbreviation(for: lang)
        }
    }

    /// Licensed translations for each menu language (up to 8 each), Valley's default first.
    private func loadVersions() async {
        for lang in menuLanguages where versionsByLang[lang] == nil {
            let defaultId = BibleService.versionId(for: lang)
            let ids = (try? await YouVersionAPI.Bible.permittedVersions(forLanguageTag: lang.apiLanguageTag))?.map(\.id) ?? []
            var ordered = BibleService.hasNativeVersion(for: lang) ? [defaultId] : []
            for id in ids where !ordered.contains(id) { ordered.append(id) }
            var list: [PeekVersion] = []
            for id in ordered.prefix(8) {
                guard let v = try? await BibleVersionRepository.shared.version(withId: id) else { continue }
                list.append(PeekVersion(
                    id: id, lang: lang,
                    abbreviation: v.localizedAbbreviation ?? v.abbreviation ?? "\(id)",
                    title: v.localizedTitle ?? v.title ?? lang.displayName))
            }
            guard !Task.isCancelled else { return }
            if !list.isEmpty { versionsByLang[lang] = list }
        }
    }

    // MARK: Helpers

    private func reference(verse n: Int, lang: AppLang) -> BibleReference {
        BibleService.bibleReference(PassageRef(bookId: bookId, chapter: chapter, verse: n), lang: lang)
    }

    private func peekHeader(_ n: Int) -> String {
        [peekLang.displayName, peekAbbreviation, "\(chapter):\(n)"]
            .compactMap { $0 }
            .joined(separator: " · ")
    }
}

// MARK: - Strings (follow the reader's profile language)

enum InlinePeekStrings {
    enum Key { case peekIn, hide, change, closePeek, copyBoth, peekLanguage, previousChapter, nextChapter, loadFailed, verseHint
               case copy, share, highlight, removeHighlight, more, changeTranslation, verseUnavailable }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .peekIn: [.en: "Peek in %@", .zhHans: "用%@对照", .ms: "Intai dalam %@", .ta: "%@ இல் பார்"]
        case .hide: [.en: "Hide", .zhHans: "收起", .ms: "Sembunyi", .ta: "மறை"]
        case .change: [.en: "Change", .zhHans: "更改", .ms: "Tukar", .ta: "மாற்று"]
        case .closePeek: [.en: "Close", .zhHans: "关闭", .ms: "Tutup", .ta: "மூடு"]
        case .copyBoth: [.en: "Copy both", .zhHans: "复制两种", .ms: "Salin kedua-dua", .ta: "இரண்டையும் நகலெடு"]
        case .peekLanguage: [.en: "Peek language", .zhHans: "对照语言", .ms: "Bahasa intai", .ta: "ஒப்பீட்டு மொழி"]
        case .previousChapter: [.en: "Previous chapter", .zhHans: "上一章", .ms: "Pasal sebelumnya", .ta: "முந்தைய அதிகாரம்"]
        case .nextChapter: [.en: "Next chapter", .zhHans: "下一章", .ms: "Pasal seterusnya", .ta: "அடுத்த அதிகாரம்"]
        case .loadFailed: [.en: "Couldn't load this chapter", .zhHans: "无法载入本章", .ms: "Tidak dapat memuatkan pasal ini", .ta: "இந்த அதிகாரத்தை ஏற்ற முடியவில்லை"]
        case .verseHint: [.en: "Tap to highlight, copy, share or peek", .zhHans: "轻点以标记、复制、分享或对照", .ms: "Ketik untuk serlah, salin, kongsi atau intai", .ta: "குறிக்க, நகலெடுக்க, பகிர அல்லது ஒப்பிடத் தட்டவும்"]
        case .copy: [.en: "Copy", .zhHans: "复制", .ms: "Salin", .ta: "நகலெடு"]
        case .share: [.en: "Share", .zhHans: "分享", .ms: "Kongsi", .ta: "பகிர்"]
        case .changeTranslation: [.en: "Change translation", .zhHans: "更换译本", .ms: "Tukar terjemahan", .ta: "மொழிபெயர்ப்பை மாற்று"]
        case .verseUnavailable: [.en: "This verse isn't available in this translation.", .zhHans: "此译本中无法显示这节经文。", .ms: "Ayat ini tidak tersedia dalam terjemahan ini.", .ta: "இந்த மொழிபெயர்ப்பில் இந்த வசனம் கிடைக்கவில்லை."]
        case .more: [.en: "More", .zhHans: "更多", .ms: "Lagi", .ta: "மேலும்"]
        case .highlight: [.en: "Highlight", .zhHans: "标记", .ms: "Serlah", .ta: "குறியிடு"]
        case .removeHighlight: [.en: "Remove highlight", .zhHans: "移除标记", .ms: "Buang serlahan", .ta: "குறியை நீக்கு"]
        }
    }
}

/// One Bible translation the peek can show.
struct PeekVersion: Identifiable, Hashable {
    let id: Int
    let lang: AppLang
    let abbreviation: String
    let title: String
}
