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
    /// Verse for the full action sheet (VerseActionSheet), from the drawer's More tile. While the
    /// sheet is open, tapping another verse retargets it (like the standard reader).
    @State private var moreRef: PassageRef?
    @State private var showMore = false
    @Environment(LanguageProfileStore.self) private var profileStore
    @Environment(AppRouter.self) private var router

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
    /// Licensed text, reference and link for Copy / Share, kept with the selection it was loaded for.
    @State private var selectionShare: SelectionShare?
    /// Peek verse text by "lang.book.chapter.verse", loaded once.
    @State private var peekTexts: [String: String] = [:]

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
            if !selectedRefs.isEmpty && !showMore {
                VerseActionDrawer(
                    selection: selectedRefs,
                    uiLang: primary,
                    peekTitle: peekChoices.isEmpty ? nil : InlinePeekStrings.t(.peekIn, primary, peekLang.displayName),
                    isPeekOpen: !selectedVerseNumbers.isEmpty && selectedVerseNumbers.allSatisfy(openPeeks.contains),
                    copyText: shareString(includesLink: false),
                    shareText: shareString(includesLink: true),
                    onPeek: togglePeekForSelection,
                    onCopy: copySelection,
                    onHighlightChanged: { selectedRefs = [] },
                    onMore: {
                        if let first = selectedRefs.min(by: { ($0.verseStart ?? 0) < ($1.verseStart ?? 0) }) {
                            moreRef = PassageRef(first)
                            selectedRefs = []
                            showMore = true
                        }
                    }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $showMore, onDismiss: { moreRef = nil }) {
            if let moreRef {
                VerseActionSheet(ref: moreRef, onClose: { showMore = false })
            }
        }
        .task(id: selectedRefs) { await loadSelectionShare() }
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
        // Before the persona switcher opens, and on any persona switch (even one that keeps the
        // same languages, so the reader is not rebuilt): no sheet or selection from the old persona.
        .onChange(of: router.dismissTransientSheets) { closeSelectionAndSheet() }
        .onChange(of: profileStore.profile) { closeSelectionAndSheet() }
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

            ListenButton(chapter: PassageRef(bookId: bookId, chapter: chapter, verseStart: nil, verseEnd: nil),
                         lang: primary)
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
    /// While the full verse sheet is open, a tap moves the sheet to that verse instead.
    private func tap(_ reference: BibleReference) {
        if showMore {
            moreRef = PassageRef(reference)
            return
        }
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

    /// Copy / Share text for the current selection, in VerseActionSheet's format (VerseShareText).
    /// nil until the payload for this exact selection has loaded.
    private func shareString(includesLink: Bool) -> String? {
        guard let share = selectionShare, share.refs == selectedRefs else { return nil }
        return VerseShareText.string(text: share.text, reference: share.reference,
                                     abbreviation: abbreviations[primary], url: share.url,
                                     includesLink: includesLink)
    }

    private func copySelection() {
        guard let clip = shareString(includesLink: false) else { return }
        let hasText = selectionShare?.text != nil && abbreviations[primary] != nil
        UIPasteboard.general.string = clip
        if hasText { copiedTrigger += 1 }
        UIAccessibility.post(notification: .announcement,
                             argument: VerseActionStrings.t(hasText ? .copied : .copiedReference, primary))
        selectedRefs = []
    }

    private func closeSelectionAndSheet() {
        showMore = false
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

    /// Licensed text (bounded, via VerseText), reference and link for the selection, like
    /// VerseActionSheet's payload. Text is nil unless every selected range loaded, so a partial
    /// selection is never copied as if it were the whole one.
    private func loadSelectionShare() async {
        let refs = selectedRefs
        let lang = primary
        // Merged into ranges, e.g. 28, 29, 30 → 28-30 (as the SDK does).
        let ranges = BibleReference.referencesByMerging(references: Array(refs).sorted())
        guard let first = ranges.first else { return }
        var texts: [String] = []
        for range in ranges {
            let passage = PassageRef(bookId: range.bookId, chapter: range.chapter,
                                     verseStart: range.verseStart, verseEnd: range.verseEnd ?? range.verseStart)
            guard case .text(let text) = await VerseText.plain(passage, lang: lang) else { break }
            texts.append(text)
        }
        guard !Task.isCancelled, refs == selectedRefs, lang == primary else { return }
        let reference = ranges.map { range in
            primaryVersion?.displayTitle(for: range, includesVersionAbbreviation: false)
                ?? PassageRef(range).label(in: lang)
        }.joined(separator: ", ")
        selectionShare = SelectionShare(
            refs: refs,
            text: texts.count == ranges.count ? texts.joined(separator: "\n") : nil,
            reference: reference,
            url: primaryVersion?.shareUrl(reference: first))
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

    private func peekHeader(_ n: Int) -> String {
        [peekLang.displayName, peekAbbreviation, "\(chapter):\(n)"]
            .compactMap { $0 }
            .joined(separator: " · ")
    }
}

// MARK: - Strings (follow the reader's profile language)

enum InlinePeekStrings {
    enum Key { case peekIn, hide, change, closePeek, peekLanguage, previousChapter, nextChapter, loadFailed, verseHint
               case more, changeTranslation, verseUnavailable }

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
        case .peekLanguage: [.en: "Peek language", .zhHans: "对照语言", .ms: "Bahasa intai", .ta: "ஒப்பீட்டு மொழி"]
        case .previousChapter: [.en: "Previous chapter", .zhHans: "上一章", .ms: "Pasal sebelumnya", .ta: "முந்தைய அதிகாரம்"]
        case .nextChapter: [.en: "Next chapter", .zhHans: "下一章", .ms: "Pasal seterusnya", .ta: "அடுத்த அதிகாரம்"]
        case .loadFailed: [.en: "Couldn't load this chapter", .zhHans: "无法载入本章", .ms: "Tidak dapat memuatkan pasal ini", .ta: "இந்த அதிகாரத்தை ஏற்ற முடியவில்லை"]
        case .verseHint: [.en: "Tap to highlight, copy, share or peek", .zhHans: "轻点以标记、复制、分享或对照", .ms: "Ketik untuk serlah, salin, kongsi atau intai", .ta: "குறிக்க, நகலெடுக்க, பகிர அல்லது ஒப்பிடத் தட்டவும்"]
        case .changeTranslation: [.en: "Change translation", .zhHans: "更换译本", .ms: "Tukar terjemahan", .ta: "மொழிபெயர்ப்பை மாற்று"]
        case .verseUnavailable: [.en: "This verse isn't available in this translation.", .zhHans: "此译本中无法显示这节经文。", .ms: "Ayat ini tidak tersedia dalam terjemahan ini.", .ta: "இந்த மொழிபெயர்ப்பில் இந்த வசனம் கிடைக்கவில்லை."]
        case .more: [.en: "More", .zhHans: "更多", .ms: "Lagi", .ta: "மேலும்"]
        }
    }
}

/// What the drawer's Copy and Share carry for one selection.
private struct SelectionShare {
    let refs: Set<BibleReference>
    /// Licensed text of the whole selection; nil when any of it could not be loaded.
    let text: String?
    /// "Romans 8:28-30, 32" in the reading language.
    let reference: String
    let url: URL?
}

/// One Bible translation the peek can show.
struct PeekVersion: Identifiable, Hashable {
    let id: Int
    let lang: AppLang
    let abbreviation: String
    let title: String
}
