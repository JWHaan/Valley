//
//  BibleService.swift
//  BridgeWord
//
//  Owner: Jiawei
//
//  Maps our AppLang values to real YouVersion Bible version IDs, and converts
//  between our PassageRef contract and the SDK's BibleReference.
//
//  Verified against YouVersion Platform Swift SDK 5.7.0 and the shared app key
//  (28 Nov 2026):
//    - en      -> 3034 BSB    (Berean Standard Bible)
//    - zh-Hans -> 43   CSBS   (Chinese Standard Bible, Simplified)   alt: 3354 FEB
//    - ta      -> 1899 IRVTam (Indian Revised Version Tamil 2019)
//    - ms      -> NO Malay Bible is licensed to our app key (checked all 359
//                 permitted versions). Falls back to BSB; see hasNativeVersion(for:).
//

import Foundation
import YouVersionPlatform

// MARK: - Shared contract

struct PassageRef: Codable, Hashable, Sendable {
    let bookId: String      // USFM e.g. "ROM", "JHN", "PSA"
    let chapter: Int
    let verseStart: Int?
    let verseEnd: Int?
}

// MARK: - PassageRef helpers (additive; the contract above is unchanged)

extension PassageRef: Identifiable {
    /// Stable id so PassageRef works with `.sheet(item:)`.
    var id: String { "\(bookId).\(chapter).\(verseStart ?? 0)-\(verseEnd ?? verseStart ?? 0)" }
}

extension PassageRef {
    init(bookId: String, chapter: Int, verse: Int) {
        self.init(bookId: bookId.uppercased(), chapter: chapter, verseStart: verse, verseEnd: verse)
    }

    /// Builds a PassageRef from an SDK reference, dropping the version.
    init(_ reference: BibleReference) {
        self.init(
            bookId: reference.bookId,
            chapter: reference.chapter,
            verseStart: reference.verseStart,
            verseEnd: reference.verseEnd ?? reference.verseStart
        )
    }

    /// The first verse of this passage (or nil for a whole chapter).
    var firstVerse: Int? { verseStart }

    var isSingleVerse: Bool { verseStart != nil && (verseEnd == nil || verseEnd == verseStart) }

    /// The whole chapter this passage belongs to.
    var chapterOnly: PassageRef { PassageRef(bookId: bookId, chapter: chapter, verseStart: nil, verseEnd: nil) }

    /// A single-verse ref moved by `offset` verses, clamped to 1...maxVerse.
    func stepped(by offset: Int, maxVerse: Int?) -> PassageRef {
        let current = verseStart ?? 1
        var next = max(1, current + offset)
        if let maxVerse { next = min(next, maxVerse) }
        return PassageRef(bookId: bookId, chapter: chapter, verse: next)
    }

    /// Expands the passage by `context` verses on each side, clamped to the chapter.
    func expanded(by context: Int, maxVerse: Int?) -> PassageRef {
        guard let start = verseStart else { return self }
        let end = verseEnd ?? start
        var newEnd = end + context
        if let maxVerse { newEnd = min(newEnd, maxVerse) }
        return PassageRef(bookId: bookId, chapter: chapter, verseStart: max(1, start - context), verseEnd: newEnd)
    }

    /// Language-neutral label, e.g. "ROM 8:28-30". Prefer BibleService.localizedLabel(for:lang:) in UI.
    var usfmLabel: String {
        guard let start = verseStart else { return "\(bookId) \(chapter)" }
        if let end = verseEnd, end != start { return "\(bookId) \(chapter):\(start)-\(end)" }
        return "\(bookId) \(chapter):\(start)"
    }
}

// MARK: - BibleService

enum BibleService {

    /// Default version for the primary/fallback language.
    static let defaultVersionId = 3034 // BSB

    static func versionId(for lang: AppLang) -> Int {
        switch lang {
        case .en:     3034  // BSB
        case .zhHans: 43    // CSBS – Chinese Standard Bible (Simplified)
        case .ta:     1899  // IRVTam – Indian Revised Version Tamil
        case .ms:     defaultVersionId // no Malay Bible licensed to our app key yet
        }
    }

    /// False when we have to fall back to English for this language (currently only Malay).
    /// Peek uses this to avoid showing "Peek in Bahasa Melayu" and then rendering English.
    static func hasNativeVersion(for lang: AppLang) -> Bool {
        lang == .en || versionId(for: lang) != defaultVersionId
    }

    static func bibleReference(_ ref: PassageRef, lang: AppLang) -> BibleReference {
        bibleReference(ref, versionId: versionId(for: lang))
    }

    static func bibleReference(_ ref: PassageRef, versionId: Int) -> BibleReference {
        // The SDK has no (verseStart: Int?, verseEnd: Int?) initializer, so pick the right one.
        switch (ref.verseStart, ref.verseEnd) {
        case let (start?, end?) where end > start:
            return BibleReference(versionId: versionId, bookId: ref.bookId, chapter: ref.chapter, verseStart: start, verseEnd: end)
        case let (start?, _):
            return BibleReference(versionId: versionId, bookId: ref.bookId, chapter: ref.chapter, verse: start)
        case (nil, _):
            return BibleReference(versionId: versionId, bookId: ref.bookId, chapter: ref.chapter)
        }
    }

    // MARK: Version metadata (cached by the SDK's BibleVersionRepository)

    /// Bounded by VerseTiming.deadline, so every caller (abbreviation, copyright, verse count)
    /// ends in a value or nil, never an open-ended wait on slow Wi-Fi. nil = failed or timed out.
    static func version(for lang: AppLang) async -> BibleVersion? {
        let id = versionId(for: lang)
        return await withDeadline(VerseTiming.deadline) { () async -> BibleVersion? in
            try? await BibleVersionRepository.shared.version(withId: id)
        }
    }

    /// e.g. "CSBS", "BSB", "IRVTam".
    static func abbreviation(for lang: AppLang) async -> String? {
        guard let version = await version(for: lang) else { return nil }
        return version.localizedAbbreviation ?? version.abbreviation
    }

    /// Short copyright line for the bottom of a passage.
    /// The SDK exposes `copyright` (multi-line) – there is no `copyrightShort` – so we pick one
    /// line with `copyrightLine(from:)`.
    static func copyrightCaption(for lang: AppLang) async -> String? {
        guard let copyright = await version(for: lang)?.copyright else { return nil }
        return copyrightLine(from: copyright)
    }

    /// The line of a version's multi-line copyright text to show under a passage: the notice that
    /// names the holder ("Copyright © 2005… by Global Bible Initiative") when there is one, else
    /// the first line with "©" ("CHINESE STANDARD BIBLE©"), else the first non-empty line.
    /// nil only when the text is blank.
    static func copyrightLine(from copyright: String) -> String? {
        let lines = copyright
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let notice = lines.first { $0.range(of: "copyright", options: .caseInsensitive) != nil }
        return notice ?? lines.first { $0.contains("©") } ?? lines.first
    }

    /// Number of verses in the chapter, from the version's book index. Used to clamp Peek's Next button.
    static func verseCount(bookId: String, chapter: Int, lang: AppLang) async -> Int? {
        guard let version = await version(for: lang),
              let book = version.book(with: bookId),
              let chapters = book.chapters else { return nil }
        let chapterId = String(chapter)
        let match = chapters.first { $0.id == chapterId || $0.passageId == "\(bookId).\(chapter)" }
        // Count only numbered verses (skip any intro/heading entries).
        return match?.verses?.filter { Int($0.id ?? "") != nil }.count
    }

    // MARK: Passage text (for "Copy both" and localized headers)

    struct PassageText: Decodable, Sendable {
        let id: String
        let content: String
        /// Localized reference label, e.g. "罗马书 8:28" or "Romans 8:28".
        let reference: String
    }

    /// Plain-text passage from `/v1/bibles/{id}/passages/{ref}?format=text`.
    /// The SDK has no public plain-text API, so we call the REST endpoint with the configured app key.
    static func passageText(_ ref: PassageRef, lang: AppLang) async throws -> PassageText {
        // Don't use URLBuilder.passageURL / BibleReference.passageId here: for ranges the SDK
        // builds "ROM.8.27-ROM.8.31", which this endpoint rejects (404). It wants "ROM.8.27-31".
        var components = URLComponents()
        components.scheme = "https"
        components.host = YouVersionPlatformConfiguration.apiHost
        components.path = "/v1/bibles/\(versionId(for: lang))/passages/\(restPassageId(ref))"
        components.queryItems = [URLQueryItem(name: "format", value: "text")]
        guard let url = components.url else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        // URLSession's default is 60 s; no caller waits longer than VerseTiming.deadline.
        request.timeoutInterval = VerseTiming.deadline
        if let appKey = YouVersionPlatformConfiguration.appKey {
            request.setValue(appKey, forHTTPHeaderField: "x-yvp-app-key")
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(PassageText.self, from: data)
    }

    /// "ROM.8", "ROM.8.28" or "ROM.8.27-31" (the format /v1/bibles/{id}/passages accepts).
    static func restPassageId(_ ref: PassageRef) -> String {
        let base = "\(ref.bookId).\(ref.chapter)"
        guard let start = ref.verseStart else { return base }
        if let end = ref.verseEnd, end > start { return "\(base).\(start)-\(end)" }
        return "\(base).\(start)"
    }

    /// Localized label like "罗马书 8:28", falling back to "ROM 8:28" when offline.
    static func localizedLabel(for ref: PassageRef, lang: AppLang) async -> String {
        (try? await passageText(ref, lang: lang).reference) ?? ref.usfmLabel
    }

    // MARK: Debug

    #if DEBUG
    /// Prints every version our app key can use for a BCP 47 language range, e.g. "zh", "ta", "ms".
    /// Call once from a `.task {}` and read the Xcode console.
    static func printVersions(for languageRange: String) async {
        do {
            let versions = try await YouVersionAPI.Bible.versions(forLanguageTag: languageRange)
            print("── \(versions.count) versions for \(languageRange) ──")
            for version in versions {
                print("\(version.id)\t\(version.abbreviation ?? "?")\t\(version.languageTag ?? "?")\t\(version.title ?? "")")
            }
        } catch {
            print("printVersions(\(languageRange)) failed: \(error)")
        }
    }
    #endif
}
