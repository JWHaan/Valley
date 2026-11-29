// ms/ta: UNREVIEWED machine-drafted, needs a native reader
import Foundation

// You tab, language form and Settings strings (PLAN 2.7, W1-6). Keyed by languages.profile.primary.

enum YouStrings {
    enum Key {
        case youTitle, activity, profile, saved
        case groupLine, openCommunityHint, groupsCount, groupNamed
        case statDays, statReflections, statGroupLanguages
        case languagesRow, languagesTitle, readingLanguage, heartLanguage, justOne
        case whatChanges, cBible, cBibleFallback, cVerseLicensed, cVerseAid, cVerseNone
        case cPlan, cGroup, cOneLanguage, cMenus
        case settings, version, scriptureBy
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .youTitle:
            [.en: "You", .zhHans: "我", .ms: "Anda", .ta: "நீங்கள்"]
        case .activity:
            [.en: "Activity", .zhHans: "动态", .ms: "Aktiviti", .ta: "செயல்பாடு"]
        case .profile:
            [.en: "Profile", .zhHans: "个人资料", .ms: "Profil", .ta: "சுயவிவரம்"]
        case .saved:
            [.en: "Saved", .zhHans: "收藏", .ms: "Disimpan", .ta: "சேமித்தவை"]
        case .groupLine:
            [.en: "Reading with a group of %d", .zhHans: "与 %d 人的小组一起读",
             .ms: "Membaca bersama kumpulan %d orang", .ta: "%d பேர் கொண்ட குழுவுடன் வாசிக்கிறீர்கள்"]
        case .groupsCount:
            [.en: "Reading in %d groups", .zhHans: "在 %d 个小组中一起读",
             .ms: "Membaca dalam %d kumpulan", .ta: "%d குழுக்களில் வாசிக்கிறீர்கள்"]
        case .groupNamed:
            [.en: "Reading with %@", .zhHans: "与「%@」一起读",
             .ms: "Membaca bersama %@", .ta: "%@ உடன் வாசிக்கிறீர்கள்"]
        case .openCommunityHint:
            [.en: "Opens your group on Home", .zhHans: "在首页打开你的小组",
             .ms: "Membuka kumpulan anda di Utama", .ta: "முகப்பில் உங்கள் குழுவைத் திறக்கும்"]
        case .statDays:
            [.en: "Days read", .zhHans: "已读天数", .ms: "Hari dibaca", .ta: "வாசித்த நாட்கள்"]
        case .statReflections:
            [.en: "Reflections shared", .zhHans: "已分享的感想", .ms: "Renungan dikongsi", .ta: "பகிர்ந்த சிந்தனைகள்"]
        case .statGroupLanguages:
            [.en: "Languages in your group", .zhHans: "小组中的语言", .ms: "Bahasa dalam kumpulan anda", .ta: "உங்கள் குழுவின் மொழிகள்"]
        case .languagesRow:
            [.en: "Languages", .zhHans: "语言", .ms: "Bahasa", .ta: "மொழிகள்"]
        case .languagesTitle:
            [.en: "Your languages", .zhHans: "你的语言", .ms: "Bahasa anda", .ta: "உங்கள் மொழிகள்"]
        case .readingLanguage:
            [.en: "Reading language", .zhHans: "阅读语言", .ms: "Bahasa bacaan", .ta: "வாசிப்பு மொழி"]
        case .heartLanguage:
            [.en: "Language I pray in", .zhHans: "我祷告用的语言", .ms: "Bahasa saya berdoa", .ta: "நான் ஜெபிக்கும் மொழி"]
        case .justOne:
            [.en: "Just one language", .zhHans: "只用一种语言", .ms: "Satu bahasa sahaja", .ta: "ஒரே ஒரு மொழி"]
        case .whatChanges:
            [.en: "What this changes", .zhHans: "这会改变什么", .ms: "Apa yang berubah", .ta: "இது எதை மாற்றும்"]
        case .cBible:
            [.en: "Bible tab: %@ · %@", .zhHans: "圣经：%@ · %@", .ms: "Tab Alkitab: %@ · %@", .ta: "வேதாகமம்: %@ · %@"]
        case .cBibleFallback:
            [.en: "Bible tab: no licensed %@ Bible yet, so you read %@",
             .zhHans: "圣经：暂无获授权的%@圣经，你将阅读 %@",
             .ms: "Tab Alkitab: belum ada Alkitab %@ berlesen, jadi anda membaca %@",
             .ta: "வேதாகமம்: உரிமம் பெற்ற %@ வேதாகமம் இல்லை, எனவே %@ வாசிப்பீர்கள்"]
        case .cVerseLicensed:
            [.en: "Tap a verse to read it in %@ from a licensed Bible",
             .zhHans: "点按经文，可用获授权的%@圣经阅读",
             .ms: "Ketik ayat untuk membacanya dalam %@ daripada Alkitab berlesen",
             .ta: "வசனத்தைத் தட்டி, உரிமம் பெற்ற %@ வேதாகமத்தில் வாசிக்கவும்"]
        case .cVerseAid:
            [.en: "Tap a verse for a %@ study aid (machine translation, clearly labelled)",
             .zhHans: "点按经文可查看%@学习辅助（机器翻译，已清楚标示）",
             .ms: "Ketik ayat untuk bantuan belajar %@ (terjemahan mesin, dilabel jelas)",
             .ta: "வசனத்தைத் தட்டி %@ படிப்பு உதவியைப் பெறுக (இயந்திர மொழிபெயர்ப்பு, தெளிவாகக் குறிக்கப்பட்டது)"]
        case .cVerseNone:
            [.en: "Verse actions: Highlight, Copy, Share, Save, Note, Compare",
             .zhHans: "经文操作：标记、复制、分享、收藏、笔记、对照",
             .ms: "Tindakan ayat: Serlah, Salin, Kongsi, Simpan, Nota, Banding",
             .ta: "வசனச் செயல்கள்: முன்னிலைப்படுத்து, நகலெடு, பகிர், சேமி, குறிப்பு, ஒப்பிடு"]
        case .cPlan:
            [.en: "Plan reader can show both languages", .zhHans: "读经计划可同时显示两种语言",
             .ms: "Pembaca pelan boleh memaparkan kedua-dua bahasa", .ta: "திட்ட வாசிப்பில் இரு மொழிகளும் காட்டப்படலாம்"]
        case .cGroup:
            [.en: "Group reflections are shown in %@ when translated; the original is always one tap away",
             .zhHans: "小组感想翻译后以%@显示；原文随时可看",
             .ms: "Renungan kumpulan dipaparkan dalam %@ apabila diterjemah; teks asal sentiasa boleh dilihat",
             .ta: "குழு சிந்தனைகள் மொழிபெயர்க்கப்பட்டால் %@ இல் காட்டப்படும்; மூலம் எப்போதும் பார்க்கலாம்"]
        case .cOneLanguage:
            [.en: "No language buttons or tags anywhere", .zhHans: "不显示任何语言按钮或标签",
             .ms: "Tiada butang atau tag bahasa", .ta: "எங்கும் மொழி பொத்தான்கள் அல்லது குறிச்சொற்கள் இல்லை"]
        case .cMenus:
            [.en: "Menus in %@", .zhHans: "菜单语言：%@", .ms: "Menu dalam %@", .ta: "பட்டியல்கள் %@ இல்"]
        case .settings:
            [.en: "Settings", .zhHans: "设置", .ms: "Tetapan", .ta: "அமைப்புகள்"]
        case .version:
            [.en: "Version", .zhHans: "版本", .ms: "Versi", .ta: "பதிப்பு"]
        case .scriptureBy:
            [.en: "Scripture provided by YouVersion.", .zhHans: "经文由 YouVersion 提供。",
             .ms: "Kitab Suci disediakan oleh YouVersion.", .ta: "வேதவசனம் YouVersion வழங்கியது."]
        }
    }
}
