// ms/ta: UNREVIEWED machine-drafted, needs a native reader
import Foundation

// "Bibles in your languages" strings (PLAN 2.7, W1-5). Keyed by languages.profile.primary.
// youRead: %@ = version abbreviation ("CSBS"), "—" until it loads.
// licensedCount: %@ = the exact count from permittedVersions, as "\(ids.count)".

enum BiblesStrings {
    enum Key {
        case biblesTitle, youRead, licensedCount, noneLicensed, otherSupported
        case showVersions, hideVersions, readingThis
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .biblesTitle:
            [.en: "Bibles in your languages", .zhHans: "你的语言的圣经", .ms: "Alkitab dalam bahasa anda", .ta: "உங்கள் மொழிகளில் வேதாகமங்கள்"]
        case .youRead:
            [.en: "You read: %@", .zhHans: "你正在读：%@", .ms: "Anda membaca: %@", .ta: "நீங்கள் வாசிப்பது: %@"]
        case .licensedCount:
            [.en: "%@ licensed versions", .zhHans: "%@ 个授权版本", .ms: "%@ versi berlesen", .ta: "%@ உரிமம் பெற்ற பதிப்புகள்"]
        case .noneLicensed:
            [.en: "No licensed version yet", .zhHans: "暂无授权版本", .ms: "Belum ada versi berlesen", .ta: "உரிமம் பெற்ற பதிப்பு இன்னும் இல்லை"]
        case .otherSupported:
            [.en: "Other languages Valley supports", .zhHans: "Valley 支持的其他语言", .ms: "Bahasa lain yang disokong Valley", .ta: "Valley ஆதரிக்கும் பிற மொழிகள்"]
        case .showVersions:
            [.en: "Shows licensed versions", .zhHans: "显示授权版本", .ms: "Menunjukkan versi berlesen", .ta: "உரிமம் பெற்ற பதிப்புகளைக் காட்டும்"]
        case .hideVersions:
            [.en: "Hides licensed versions", .zhHans: "隐藏授权版本", .ms: "Menyembunyikan versi berlesen", .ta: "உரிமம் பெற்ற பதிப்புகளை மறைக்கும்"]
        case .readingThis:
            [.en: "The version you read", .zhHans: "你正在读的版本", .ms: "Versi yang anda baca", .ta: "நீங்கள் வாசிக்கும் பதிப்பு"]
        }
    }
}
