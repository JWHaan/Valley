import Foundation

// Reading-plan schema for the plan overview + step-by-step daily reader.
//
// Design notes
// - Every human-readable string is a `LocalizedText`, keyed by BCP-47 tag ("en", "zh-Hans",
//   "zh-Hant", "es", ...). Adding a language is a data change, never a schema change, and any
//   two tags can be shown side by side (bilingual mode).
// - Scripture is stored as *references only*. Verse text is fetched at runtime through the
//   YouVersion SDK in whichever licensed version maps to the reader's language
//   (BibleService.versionId(for:)). We never bundle copyrighted Bible text (NIV, ESV, CUV...).
// - `canonicalPlanId` links a ReadingPlan to the group's CanonicalPlan, so finishing a day
//   here checks the reader in for their group.

typealias LanguageTag = String

// MARK: - Localized text

struct LocalizedText: Codable, Hashable, Sendable {
    var values: [LanguageTag: String]

    init(_ values: [LanguageTag: String]) { self.values = values }

    /// Encoded as a plain JSON object: { "en": "...", "zh-Hans": "..." }
    init(from decoder: any Decoder) throws {
        values = try decoder.singleValueContainer().decode([LanguageTag: String].self)
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(values)
    }

    /// Exact language, then the base language ("zh" for "zh-Hant"), then English, then anything.
    func text(_ tag: LanguageTag, fallback: LanguageTag = "en") -> String {
        if let exact = values[tag] { return exact }
        let base = tag.split(separator: "-").first.map(String.init) ?? tag
        if let match = values.first(where: { $0.key.hasPrefix(base) })?.value { return match }
        return values[fallback] ?? values.values.first ?? ""
    }

    func text(_ lang: AppLang) -> String { text(lang.rawValue) }

    /// True when this exact language was authored (used to hide "translation" UI that would
    /// just repeat the fallback).
    func has(_ lang: AppLang) -> Bool { values[lang.rawValue] != nil }
}

// MARK: - Plan

struct ReadingPlan: Codable, Identifiable, Sendable {
    let id: String
    /// The group plan this reading plan drives (CanonicalPlan.id).
    let canonicalPlanId: String
    let title: LocalizedText
    let about: LocalizedText
    let publisher: PlanPublisher
    /// Languages with full devotional content (the bilingual picker prefers these).
    let languages: [LanguageTag]
    let days: [ReadingPlanDay]

    var totalDays: Int { days.count }

    func day(_ number: Int) -> ReadingPlanDay? { days.first { $0.day == number } }
}

struct PlanPublisher: Codable, Hashable, Sendable {
    let name: String
    let role: LocalizedText          // e.g. "Plan outline by" / "Plan by"
    let website: URL?
    let sourcePlanURL: URL?          // the original YouVersion plan, if adapted
    let attribution: LocalizedText?  // footer credit line
}

// MARK: - Day

struct ReadingPlanDay: Codable, Identifiable, Hashable, Sendable {
    let day: Int
    let title: LocalizedText
    let devotional: [DevotionalSegment]
    let scripture: [ScriptureReference]
    let prompts: [DiscussionPrompt]

    var id: Int { day }

    /// The reader's step sequence: Devotional → each passage → Talk It Over.
    var steps: [PlanStep] {
        var steps: [PlanStep] = []
        if !devotional.isEmpty { steps.append(.devotional) }
        steps += scripture.indices.map(PlanStep.scripture)
        steps.append(.talkItOver)
        return steps
    }
}

enum PlanStep: Hashable, Codable, Sendable {
    case devotional
    case scripture(Int)   // index into ReadingPlanDay.scripture
    case talkItOver
}

struct DevotionalSegment: Codable, Identifiable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case heading
        case paragraph
        /// A short, highlighted Bible quotation. `reference` says where it is from.
        case quote
    }

    let id: String
    let kind: Kind
    let text: LocalizedText
    var reference: ScriptureReference?
}

struct ScriptureReference: Codable, Identifiable, Hashable, Sendable {
    let book: String        // USFM book id, e.g. "JHN"
    let chapter: Int
    var verseStart: Int?
    var verseEnd: Int?

    var id: String { "\(book).\(chapter).\(verseStart ?? 0)-\(verseEnd ?? verseStart ?? 0)" }

    /// Bridge to the app's existing reader / BibleService.
    var passageRef: PassageRef {
        PassageRef(bookId: book, chapter: chapter, verseStart: verseStart, verseEnd: verseEnd ?? verseStart)
    }

    init(book: String, chapter: Int, verseStart: Int? = nil, verseEnd: Int? = nil) {
        self.book = book
        self.chapter = chapter
        self.verseStart = verseStart
        self.verseEnd = verseEnd
    }

    init(_ ref: PassageRef) {
        self.init(book: ref.bookId, chapter: ref.chapter, verseStart: ref.verseStart, verseEnd: ref.verseEnd)
    }

    func label(_ lang: AppLang) -> String { passageRef.label(in: lang) }
}

/// One verse of loaded Bible text. Not bundled; this is the shape of SDK results if a view
/// needs verse-level data (e.g. verse-by-verse bilingual alignment).
struct Verse: Codable, Identifiable, Hashable, Sendable {
    let reference: ScriptureReference
    let number: Int
    let text: String
    let versionId: Int
    let language: LanguageTag

    var id: String { "\(versionId).\(reference.book).\(reference.chapter).\(number)" }
}

struct DiscussionPrompt: Codable, Identifiable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable { case reflect, discuss, pray }

    let id: String
    let kind: Kind
    let text: LocalizedText
}
