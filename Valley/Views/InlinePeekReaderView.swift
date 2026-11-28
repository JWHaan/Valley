import SwiftUI
import UIKit
import YouVersionPlatform

// OWNER: Kynaston. Inline Peek for multilingual readers (replaces the old Peek sheet).
//
// The chapter is drawn with the SDK's BibleTextView, so it looks exactly like the standard
// YouVersion reader: normal flowing paragraphs, headings and YouVersion's verse selection.
//   tap a verse  → YouVersion-style drawer (VerseActionDrawer): Peek, highlight colours, Copy, Share
//   tap "Peek in 简体中文" → that verse appears right underneath, in the heart language.
// The text is split only after verses with an open peek, so nothing else changes on screen.
// Several peeks can be open at once; the peek language can be changed any time and open peeks
// update in place. Peek cards show the verse as plain text (one clean line per verse).
//
// Why not BibleReaderView: it draws the whole chapter in one text view and takes every tap,
// so nothing can be placed between its verses (see the notes in ReaderScreenView).
//
// Only used for multilingual readers (ReaderScreenView decides). One-language readers keep
// the standard YouVersion reader, unchanged.

struct InlinePeekReaderView: View {
    @Environment(LanguageProfileStore.self) private var profileStore

    @State private var bookId: String
    @State private var chapter: Int
    @State private var peekLang: AppLang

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

    init(initialRef: PassageRef, peekLanguage: AppLang) {
        _bookId = State(initialValue: initialRef.bookId)
        _chapter = State(initialValue: initialRef.chapter)
        _peekLang = State(initialValue: peekLanguage)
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
                    peekTitle: peekChoices.isEmpty ? nil : PeekStrings.t(.peekIn, primary, peekLang.displayName),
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
                    }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: selectedRefs)
        .animation(.snappy, value: openPeeks)
        .navigationTitle(bookTitle.map { "\($0) \(chapter)" } ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .sensoryFeedback(.impact(weight: .light), trigger: peekTrigger)
        .sensoryFeedback(.success, trigger: copiedTrigger)
        .onChange(of: primary) {
            if !peekChoices.contains(peekLang), let first = peekChoices.first { peekLang = first }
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
                Label(PeekStrings.t(.loadFailed, primary), systemImage: "wifi.exclamationmark")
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
        .accessibilityHint(PeekStrings.t(.verseHint, primary))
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
                Spacer()
                peekLanguageMenu {
                    Text(PeekStrings.t(.change, primary))
                        .font(.caption2.weight(.bold))
                }
                Button {
                    openPeeks.remove(n)
                } label: {
                    Image(systemName: "xmark").font(.caption2.weight(.bold))
                }
                .foregroundStyle(.secondary)
                .accessibilityLabel(PeekStrings.t(.closePeek, primary))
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
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .overlay(alignment: .leading) { Rectangle().fill(Color.accentColor).frame(width: 3) }
        .clipShape(.rect(cornerRadius: 12))
        .animation(.easeOut(duration: 0.2), value: peekTexts[peekKey(n)])
    }

    private func peekKey(_ n: Int) -> String {
        "\(peekLang.rawValue).\(bookId).\(chapter).\(n)"
    }

    private func loadPeekText(_ n: Int) async {
        let key = peekKey(n)
        let ref = PassageRef(bookId: bookId, chapter: chapter, verse: n)
        if let passage = try? await BibleService.passageText(ref, lang: peekLang) {
            peekTexts[key] = passage.content.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            peekTexts[key] = PeekStrings.t(.loadFailed, primary)
        }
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
            .accessibilityLabel(PeekStrings.t(.previousChapter, primary))

            Button {
                go(to: chapter + 1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(chapterCount.map { chapter >= $0 } ?? true)
            .accessibilityLabel(PeekStrings.t(.nextChapter, primary))

            peekLanguageMenu {
                Label(abbreviations[peekLang] ?? peekLang.displayName, systemImage: "eye")
                    .labelStyle(.titleAndIcon)
                    .font(.footnote.weight(.bold))
            }
            .accessibilityLabel(PeekStrings.t(.peekLanguage, primary))
        }
    }

    private func peekLanguageMenu<L: View>(@ViewBuilder label: () -> L) -> some View {
        Menu {
            Picker(PeekStrings.t(.peekLanguage, primary), selection: Binding(
                get: { peekLang },
                set: { lang in withAnimation(.snappy) { peekLang = lang } }
            )) {
                ForEach(peekChoices) { lang in
                    Text([lang.displayName, abbreviations[lang]].compactMap { $0 }.joined(separator: " · "))
                        .tag(lang)
                }
            }
        } label: {
            label()
        }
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

    // MARK: Helpers

    private func peekHeader(_ n: Int) -> String {
        [peekLang.displayName, abbreviations[peekLang], "\(chapter):\(n)"]
            .compactMap { $0 }
            .joined(separator: " · ")
    }
}

// MARK: - Strings (follow the reader's profile language)

enum PeekStrings {
    enum Key { case peekIn, hide, change, closePeek, peekLanguage, previousChapter, nextChapter, loadFailed, verseHint
               case copy, share, highlight, removeHighlight }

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
        case .copy: [.en: "Copy", .zhHans: "复制", .ms: "Salin", .ta: "நகலெடு"]
        case .share: [.en: "Share", .zhHans: "分享", .ms: "Kongsi", .ta: "பகிர்"]
        case .highlight: [.en: "Highlight", .zhHans: "标记", .ms: "Serlah", .ta: "குறியிடு"]
        case .removeHighlight: [.en: "Remove highlight", .zhHans: "移除标记", .ms: "Buang serlahan", .ta: "குறியை நீக்கு"]
        }
    }
}
