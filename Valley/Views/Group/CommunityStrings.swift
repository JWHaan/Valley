// ms/ta: UNREVIEWED machine-drafted, needs a native reader
import Foundation

// Group reflection strings (PLAN W1-7): the Reflect chip in the composer, the tappable verse chip
// on a reflection, ReflectionVerseSheet's section headings and the "translation on its way" caption.
// Keyed by languages.profile.primary. W1-7 owns this file.

enum CommunityStrings {
    enum Key {
        case reflectingOn, removeVerse, openVerse
        case inYourBible, inAuthorBible
        case translationPending
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .reflectingOn:
            [.en: "Reflecting on %@", .zhHans: "默想 %@", .ms: "Merenung %@", .ta: "%@ பற்றி சிந்திக்கிறது"]
        case .removeVerse:
            [.en: "Remove verse", .zhHans: "移除经文", .ms: "Buang ayat", .ta: "வசனத்தை நீக்கு"]
        case .openVerse:
            [.en: "Open %@", .zhHans: "打开 %@", .ms: "Buka %@", .ta: "%@ திற"]
        case .inYourBible:
            [.en: "In your Bible (%@)", .zhHans: "你的圣经（%@）", .ms: "Dalam Alkitab anda (%@)",
             .ta: "உங்கள் வேதாகமத்தில் (%@)"]
        case .inAuthorBible:
            // First argument: the author's name. Second: the version abbreviation.
            [.en: "In %@'s Bible (%@)", .zhHans: "%@ 的圣经（%@）", .ms: "Dalam Alkitab %@ (%@)",
             .ta: "%@ இன் வேதாகமத்தில் (%@)"]
        case .translationPending:
            [.en: "Translation on its way", .zhHans: "翻译稍后送达", .ms: "Terjemahan sedang dalam perjalanan",
             .ta: "மொழிபெயர்ப்பு வருகிறது"]
        }
    }
}
