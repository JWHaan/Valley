// ms/ta: UNREVIEWED machine-drafted, needs a native reader
import Foundation

// Discover chrome strings (PLAN 2.7, W1-4). Keyed by languages.profile.primary.

enum DiscoverStrings {
    enum Key {
        case discoverTitle
        case tilePlans, tileBibles, tileGroup, tileToday
        case plansForYou, daysCount
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .discoverTitle:
            [.en: "Discover", .zhHans: "发现", .ms: "Teroka", .ta: "கண்டறி"]
        case .tilePlans:
            [.en: "Plans", .zhHans: "计划", .ms: "Pelan", .ta: "திட்டங்கள்"]
        case .tileBibles:
            [.en: "Bibles", .zhHans: "圣经版本", .ms: "Alkitab", .ta: "வேதாகமங்கள்"]
        case .tileGroup:
            [.en: "My group", .zhHans: "我的小组", .ms: "Kumpulan saya", .ta: "என் குழு"]
        case .tileToday:
            [.en: "Today", .zhHans: "今天", .ms: "Hari ini", .ta: "இன்று"]
        case .plansForYou:
            [.en: "Plans for you", .zhHans: "为你推荐的计划", .ms: "Pelan untuk anda", .ta: "உங்களுக்கான திட்டங்கள்"]
        case .daysCount:
            [.en: "%d days", .zhHans: "%d天", .ms: "%d hari", .ta: "%d நாட்கள்"]
        }
    }
}
