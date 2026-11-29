// ms/ta: UNREVIEWED machine-drafted, needs a native reader
import Foundation

// Group switcher and "Start a group" strings. Keyed by languages.profile.primary.
// Group names are typed by people, so they are shown as typed and never translated.

enum GroupStrings {
    enum Key {
        case yourGroups, newGroup, startGroup
        case nameHeader, namePlaceholder
        case planHeader, dayCount
        case inviteHeader, inviteFooter, invitedCount
        case peopleCount, you
        case create, cancel, creating
        case switcherHint
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .yourGroups:
            [.en: "Your groups", .zhHans: "你的小组", .ms: "Kumpulan anda", .ta: "உங்கள் குழுக்கள்"]
        case .newGroup:
            [.en: "New group", .zhHans: "新建小组", .ms: "Kumpulan baharu", .ta: "புதிய குழு"]
        case .startGroup:
            [.en: "Start a group", .zhHans: "建立小组", .ms: "Mulakan kumpulan", .ta: "குழுவைத் தொடங்கு"]
        case .nameHeader:
            [.en: "Name", .zhHans: "名称", .ms: "Nama", .ta: "பெயர்"]
        case .namePlaceholder:
            [.en: "Friday lunch readers", .zhHans: "周五午餐读经小组", .ms: "Pembaca makan tengah hari Jumaat", .ta: "வெள்ளி மதிய வாசகர்கள்"]
        case .planHeader:
            [.en: "Read together", .zhHans: "一起读", .ms: "Baca bersama", .ta: "ஒன்றாக வாசிக்க"]
        case .dayCount:
            [.en: "%d days", .zhHans: "%d 天", .ms: "%d hari", .ta: "%d நாட்கள்"]
        case .inviteHeader:
            [.en: "Invite friends", .zhHans: "邀请朋友", .ms: "Jemput rakan", .ta: "நண்பர்களை அழைக்கவும்"]
        case .inviteFooter:
            [.en: "Everyone reads in their own language. Reflections are translated for the whole group.",
             .zhHans: "每个人都用自己的语言阅读，分享会为整个小组翻译。",
             .ms: "Setiap orang membaca dalam bahasa sendiri. Renungan diterjemahkan untuk seluruh kumpulan.",
             .ta: "ஒவ்வொருவரும் தங்கள் சொந்த மொழியில் வாசிக்கிறார்கள். பகிர்வுகள் முழுக் குழுவுக்கும் மொழிபெயர்க்கப்படும்."]
        case .invitedCount:
            [.en: "%d invited", .zhHans: "已邀请 %d 人", .ms: "%d dijemput", .ta: "%d பேர் அழைக்கப்பட்டனர்"]
        case .peopleCount:
            [.en: "%d people", .zhHans: "%d 人", .ms: "%d orang", .ta: "%d பேர்"]
        case .you:
            [.en: "You", .zhHans: "你", .ms: "Anda", .ta: "நீங்கள்"]
        case .create:
            [.en: "Create", .zhHans: "建立", .ms: "Cipta", .ta: "உருவாக்கு"]
        case .cancel:
            [.en: "Cancel", .zhHans: "取消", .ms: "Batal", .ta: "ரத்துசெய்"]
        case .creating:
            [.en: "Creating…", .zhHans: "正在建立…", .ms: "Sedang mencipta…", .ta: "உருவாக்குகிறது…"]
        case .switcherHint:
            [.en: "Switch group or start a new one", .zhHans: "切换小组或建立新小组",
             .ms: "Tukar kumpulan atau mulakan yang baharu", .ta: "குழுவை மாற்றவும் அல்லது புதியதைத் தொடங்கவும்"]
        }
    }
}
