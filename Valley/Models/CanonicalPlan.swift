import Foundation

// OWNER: Kynaston (Lanes B + D).
// One canonical plan id links every language variant, so a group can complete
// the same plan together while each person reads in their own language.

// MARK: - Canonical plan (local content)

struct CanonicalPlan: Identifiable, Sendable {
    let id: String                       // canonical_plan_id, e.g. "i-have-a-new-name-7d"
    let titles: [AppLang: String]
    let days: [PlanDay]
    /// Set for plans adapted from a published YouVersion plan (attribution + link back).
    var source: PlanSource? = nil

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
    /// Extra readings for the day, shown under the main passage card.
    var alsoRead: [PassageRef] = []
    var id: Int { day }

    /// Falls back to English if a language variant is missing.
    func variant(for lang: AppLang) -> PlanVariant {
        variants[lang] ?? variants[.en]!
    }
}

/// Where an adapted plan came from. We keep the original plan's outline (day titles and
/// scripture) with credit; the devotional text in Valley is our own.
struct PlanSource: Sendable {
    let publisher: String
    let publisherURL: URL
    let youVersionURL: URL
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
    /// ISO 3166-1 alpha-2 ("MY"), or nil for rows from before groups_and_friends.sql.
    var country: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, name, country
        case groupId = "group_id"
        case primaryLang = "primary_lang"
        case heartLang = "heart_lang"
    }

    var flag: String { CountryFlag.emoji(country) }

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

/// A group you belong to (supabase `groups`), with how many people are in it.
struct GroupSummary: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    let name: String
    let canonicalPlanId: String
    let createdBy: UUID?
    var memberCount: Int = 0

    enum CodingKeys: String, CodingKey {
        case id, name
        case canonicalPlanId = "canonical_plan_id"
        case createdBy = "created_by"
    }

    init(id: UUID = UUID(), name: String, canonicalPlanId: String, createdBy: UUID?, memberCount: Int = 0) {
        self.id = id
        self.name = name
        self.canonicalPlanId = canonicalPlanId
        self.createdBy = createdBy
        self.memberCount = memberCount
    }
}

/// Someone you can invite to a group (supabase `members`, any group or none).
struct Friend: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    let name: String
    let primaryLang: AppLang
    let heartLang: AppLang?
    let country: String?

    enum CodingKeys: String, CodingKey {
        case id, name, country
        case primaryLang = "primary_lang"
        case heartLang = "heart_lang"
    }

    var languages: [AppLang] {
        var langs = [primaryLang]
        if let heartLang, heartLang != primaryLang { langs.append(heartLang) }
        return langs
    }

    var flag: String { CountryFlag.emoji(country) }

    var initials: String {
        let letters = name.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }
}

enum CountryFlag {
    /// "MY" -> 🇲🇾. Empty for nil or anything that isn't two ASCII letters.
    static func emoji(_ code: String?) -> String {
        guard let code, code.count == 2, code.allSatisfy({ $0.isASCII && $0.isLetter }) else { return "" }
        return String(String.UnicodeScalarView(code.uppercased().unicodeScalars.compactMap {
            Unicode.Scalar(127_397 + $0.value)
        }))
    }

    /// The country's name in the reader's language ("Malaysia", "马来西亚", "Malaysia", "மலேசியா").
    static func name(_ code: String?, in lang: AppLang) -> String {
        guard let code else { return "" }
        return lang.locale.localizedString(forRegionCode: code) ?? code
    }
}

struct MemberProgress: Codable, Hashable, Sendable {
    let memberId: UUID
    let planId: String
    let day: Int
    let completedAt: Date
    let readLang: AppLang

    enum CodingKeys: String, CodingKey {
        case day
        case memberId = "member_id"
        case planId = "plan_id"
        case completedAt = "completed_at"
        case readLang = "read_lang"
    }

    init(memberId: UUID, planId: String, day: Int, completedAt: Date, readLang: AppLang) {
        self.memberId = memberId
        self.planId = planId
        self.day = day
        self.completedAt = completedAt
        self.readLang = readLang
    }

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        memberId = try c.decode(UUID.self, forKey: .memberId)
        // Rows written before the plan_id migration belong to the original plan.
        planId = try c.decodeIfPresent(String.self, forKey: .planId) ?? SeedPlanData.canonicalPlanId
        day = try c.decode(Int.self, forKey: .day)
        completedAt = try c.decode(Date.self, forKey: .completedAt)
        readLang = try c.decode(AppLang.self, forKey: .readLang)
    }
}

struct GroupComment: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    let groupId: UUID
    let planId: String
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
        case planId = "plan_id"
        case verseRef = "verse_ref"
        case authorId = "author_id"
        case createdAt = "created_at"
    }

    init(id: UUID = UUID(), groupId: UUID, planId: String = SeedPlanData.canonicalPlanId, day: Int, verseRef: String?, authorId: UUID,
         lang: AppLang, text: String, translations: [String: String] = [:], createdAt: Date = .now) {
        self.id = id
        self.groupId = groupId
        self.planId = planId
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
        planId = try c.decodeIfPresent(String.self, forKey: .planId) ?? SeedPlanData.canonicalPlanId
        day = try c.decode(Int.self, forKey: .day)
        verseRef = try c.decodeIfPresent(String.self, forKey: .verseRef)
        authorId = try c.decode(UUID.self, forKey: .authorId)
        lang = try c.decode(AppLang.self, forKey: .lang)
        text = try c.decode(String.self, forKey: .text)
        translations = (try? c.decodeIfPresent([String: String].self, forKey: .translations)) ?? [:]
        createdAt = (try? c.decode(Date.self, forKey: .createdAt)) ?? .now
    }
}

// MARK: - Fixed seed IDs
// Evan's DemoPersona is the source of truth; supabase/migrations seed SQL uses the same UUIDs.

enum SeedIDs {
    static let group = DemoPersona.groupId
    static let sarah = DemoPersona.sarah.memberId
    static let wei   = DemoPersona.wei.memberId
    static let ahMa  = DemoPersona.ahMa.memberId
}

// MARK: - Localised passage labels

enum BookNames {
    private static let names: [String: [AppLang: String]] = [
        "ROM": [.en: "Romans", .zhHans: "罗马书", .ms: "Roma", .ta: "ரோமர்"],
        "2CO": [.en: "2 Corinthians", .zhHans: "哥林多后书", .ms: "2 Korintus", .ta: "2 கொரிந்தியர்"],
        "ISA": [.en: "Isaiah", .zhHans: "以赛亚书", .ms: "Yesaya", .ta: "ஏசாயா"],
        "JHN": [.en: "John", .zhHans: "约翰福音", .ms: "Yohanes", .ta: "யோவான்"],
        "1JN": [.en: "1 John", .zhHans: "约翰一书", .ms: "1 Yohanes", .ta: "1 யோவான்"],
        "1PE": [.en: "1 Peter", .zhHans: "彼得前书", .ms: "1 Petrus", .ta: "1 பேதுரு"],
        "EPH": [.en: "Ephesians", .zhHans: "以弗所书", .ms: "Efesus", .ta: "எபேசியர்"],
        "REV": [.en: "Revelation", .zhHans: "启示录", .ms: "Wahyu", .ta: "வெளிப்படுத்தின விசேஷம்"],
        "MAT": [.en: "Matthew", .zhHans: "马太福音", .ms: "Matius", .ta: "மத்தேயு"],
        "MRK": [.en: "Mark", .zhHans: "马可福音", .ms: "Markus", .ta: "மாற்கு"],
        "LUK": [.en: "Luke", .zhHans: "路加福音", .ms: "Lukas", .ta: "லூக்கா"],
        "PSA": [.en: "Psalm", .zhHans: "诗篇", .ms: "Mazmur", .ta: "சங்கீதம்"],
        "JER": [.en: "Jeremiah", .zhHans: "耶利米书", .ms: "Yeremia", .ta: "எரேமியா"],
        "ZEP": [.en: "Zephaniah", .zhHans: "西番雅书", .ms: "Zefanya", .ta: "செப்பனியா"],
        "MAL": [.en: "Malachi", .zhHans: "玛拉基书", .ms: "Maleakhi", .ta: "மல்கியா"],
        "1TH": [.en: "1 Thessalonians", .zhHans: "帖撒罗尼迦前书", .ms: "1 Tesalonika", .ta: "1 தெசலோனிக்கேயர்"],
        "LAM": [.en: "Lamentations", .zhHans: "耶利米哀歌", .ms: "Ratapan", .ta: "புலம்பல்"],
        "PHP": [.en: "Philippians", .zhHans: "腓立比书", .ms: "Filipi", .ta: "பிலிப்பியர்"],
        "2TI": [.en: "2 Timothy", .zhHans: "提摩太后书", .ms: "2 Timotius", .ta: "2 தீமோத்தேயு"],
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
