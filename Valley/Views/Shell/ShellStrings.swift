// ms/ta: UNREVIEWED machine-drafted, needs a native reader
import Foundation

// Shell chrome strings (PLAN 2.7). W0 owns this file. Keyed by languages.profile.primary.

enum ShellStrings {
    enum Key {
        case tabHome, tabBible, tabPlans, tabDiscover, tabYou
        case retry, done, close, openInBible
        case offline, loading, stillWorking, failed
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    /// "You're offline. Connect to Wi-Fi or mobile data." when the device has no network path right now, otherwise "Couldn't load this right now."
    static func failure(_ lang: AppLang) -> String {
        t(Connectivity.shared.isOffline ? .offline : .failed, lang)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .tabHome:
            [.en: "Home", .zhHans: "首页", .ms: "Utama", .ta: "முகப்பு"]
        case .tabBible:
            [.en: "Bible", .zhHans: "圣经", .ms: "Alkitab", .ta: "வேதாகமம்"]
        case .tabPlans:
            [.en: "Plans", .zhHans: "计划", .ms: "Pelan", .ta: "திட்டங்கள்"]
        case .tabDiscover:
            [.en: "Discover", .zhHans: "发现", .ms: "Teroka", .ta: "கண்டறி"]
        case .tabYou:
            [.en: "You", .zhHans: "我", .ms: "Anda", .ta: "நீங்கள்"]
        case .retry:
            [.en: "Try again", .zhHans: "重试", .ms: "Cuba lagi", .ta: "மீண்டும் முயல்க"]
        case .done:
            [.en: "Done", .zhHans: "完成", .ms: "Selesai", .ta: "முடிந்தது"]
        case .close:
            [.en: "Close", .zhHans: "关闭", .ms: "Tutup", .ta: "மூடு"]
        case .openInBible:
            [.en: "Open in Bible", .zhHans: "在圣经中打开", .ms: "Buka dalam Alkitab", .ta: "வேதாகமத்தில் திற"]
        case .offline:
            [.en: "You're offline. Connect to Wi‑Fi or mobile data.", .zhHans: "当前离线。请连接 Wi‑Fi 或移动数据。",
             .ms: "Anda di luar talian. Sambung ke Wi‑Fi atau data mudah alih.",
             .ta: "இணைப்பு இல்லை. Wi‑Fi அல்லது மொபைல் டேட்டாவுடன் இணையுங்கள்."]
        case .loading:
            [.en: "Loading…", .zhHans: "正在载入…", .ms: "Memuatkan…", .ta: "ஏற்றுகிறது…"]
        case .stillWorking:
            [.en: "Still working…", .zhHans: "仍在处理…", .ms: "Masih diproses…", .ta: "இன்னும் செயல்படுகிறது…"]
        case .failed:
            [.en: "Couldn't load this right now.", .zhHans: "暂时无法载入。", .ms: "Tidak dapat dimuatkan sekarang.", .ta: "இப்போது ஏற்ற முடியவில்லை."]
        }
    }
}
