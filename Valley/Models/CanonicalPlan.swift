import Foundation

// OWNER: Kynaston (Lanes B + D).
// One canonical plan id links every language variant, so a group can complete
// the same plan together while each person reads in their own language.

// MARK: - Canonical plan (local content)

struct CanonicalPlan: Identifiable, Sendable {
    let id: String                       // canonical_plan_id, e.g. "i-have-a-new-name-7d"
    let titles: [AppLang: String]
    let days: [PlanDay]

    func title(for lang: AppLang) -> String {
        titles[lang] ?? titles[.en] ?? id
    }

    func day(_ number: Int) -> PlanDay? {
        days.first { $0.day == number }
    }
}

struct PlanDay: Identifiable, Sendable {
    let day: Int
    let passage: PassageRef
    let variants: [AppLang: PlanVariant]
    var id: Int { day }

    /// Falls back to English if a language variant is missing.
    func variant(for lang: AppLang) -> PlanVariant {
        variants[lang] ?? variants[.en]!
    }
}

struct PlanVariant: Sendable {
    let lang: AppLang
    let title: String
    let devotional: String
}

// MARK: - Supabase rows (match supabase/migrations SQL)

struct GroupMember: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    let groupId: UUID
    let name: String
    let primaryLang: AppLang
    let heartLang: AppLang?

    enum CodingKeys: String, CodingKey {
        case id, name
        case groupId = "group_id"
        case primaryLang = "primary_lang"
        case heartLang = "heart_lang"
    }

    /// Every language this member reads in (primary first).
    var languages: [AppLang] {
        var langs = [primaryLang]
        if let heartLang, heartLang != primaryLang { langs.append(heartLang) }
        return langs
    }

    var initials: String {
        let parts = name.split(separator: " ")
        let letters = parts.prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }
}

struct MemberProgress: Codable, Hashable, Sendable {
    let memberId: UUID
    let day: Int
    let completedAt: Date
    let readLang: AppLang

    enum CodingKeys: String, CodingKey {
        case day
        case memberId = "member_id"
        case completedAt = "completed_at"
        case readLang = "read_lang"
    }
}

struct GroupComment: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    let groupId: UUID
    let day: Int
    let verseRef: String?
    let authorId: UUID
    let lang: AppLang
    let text: String
    var translations: [String: String]
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id, day, lang, text, translations
        case groupId = "group_id"
        case verseRef = "verse_ref"
        case authorId = "author_id"
        case createdAt = "created_at"
    }

    init(id: UUID = UUID(), groupId: UUID, day: Int, verseRef: String?, authorId: UUID,
         lang: AppLang, text: String, translations: [String: String] = [:], createdAt: Date = .now) {
        self.id = id
        self.groupId = groupId
        self.day = day
        self.verseRef = verseRef
        self.authorId = authorId
        self.lang = lang
        self.text = text
        self.translations = translations
        self.createdAt = createdAt
    }

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        groupId = try c.decode(UUID.self, forKey: .groupId)
        day = try c.decode(Int.self, forKey: .day)
        verseRef = try c.decodeIfPresent(String.self, forKey: .verseRef)
        authorId = try c.decode(UUID.self, forKey: .authorId)
        lang = try c.decode(AppLang.self, forKey: .lang)
        text = try c.decode(String.self, forKey: .text)
        translations = (try? c.decodeIfPresent([String: String].self, forKey: .translations)) ?? [:]
        createdAt = (try? c.decode(Date.self, forKey: .createdAt)) ?? .now
    }

    /// Text to show a reader whose primary language is `lang`, plus whether it was translated.
    func displayText(for reader: AppLang) -> (text: String, isTranslated: Bool) {
        if lang == reader { return (text, false) }
        if let translated = translations[reader.rawValue], !translated.isEmpty {
            return (translated, true)
        }
        return (text, false)
    }
}

// MARK: - Fixed seed IDs (must match supabase/migrations seed SQL)

enum SeedIDs {
    static let group = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    static let sarah = UUID(uuidString: "aaaaaaaa-0000-0000-0000-000000000001")!
    static let wei   = UUID(uuidString: "aaaaaaaa-0000-0000-0000-000000000002")!
    static let ahMa  = UUID(uuidString: "aaaaaaaa-0000-0000-0000-000000000003")!
}

// MARK: - Localised passage labels

enum BookNames {
    private static let names: [String: [AppLang: String]] = [
        "ROM": [.en: "Romans", .zhHans: "罗马书", .ms: "Roma", .ta: "ரோமர்"],
        "2CO": [.en: "2 Corinthians", .zhHans: "哥林多后书", .ms: "2 Korintus", .ta: "2 கொரிந்தியர்"],
        "ISA": [.en: "Isaiah", .zhHans: "以赛亚书", .ms: "Yesaya", .ta: "ஏசாயா"],
        "JHN": [.en: "John", .zhHans: "约翰福音", .ms: "Yohanes", .ta: "யோவான்"],
        "1PE": [.en: "1 Peter", .zhHans: "彼得前书", .ms: "1 Petrus", .ta: "1 பேதுரு"],
        "EPH": [.en: "Ephesians", .zhHans: "以弗所书", .ms: "Efesus", .ta: "எபேசியர்"],
        "REV": [.en: "Revelation", .zhHans: "启示录", .ms: "Wahyu", .ta: "வெளிப்படுத்தின விசேஷம்"],
    ]

    static func name(_ bookId: String, lang: AppLang) -> String {
        names[bookId]?[lang] ?? names[bookId]?[.en] ?? bookId
    }
}

extension PassageRef {
    func label(in lang: AppLang) -> String {
        var label = "\(BookNames.name(bookId, lang: lang)) \(chapter)"
        if let verseStart {
            label += ":\(verseStart)"
            if let verseEnd, verseEnd != verseStart { label += "-\(verseEnd)" }
        }
        return label
    }
}
