// ms/ta: UNREVIEWED machine-drafted, needs a native reader
import Foundation

// Plans tab strings (PLAN 2.7, W1-5). Keyed by languages.profile.primary.
// daysLangs: first %d = days in the plan, second %d = languages the plan is written in.
// startA11y / continueA11y: %@ = the plan title in the reader's language.

enum PlansTabStrings {
    enum Key {
        case plansTitle, chipMine, chipFind, planLanguages
        case daysLangs, daysOnly, current, start, continueAction
        case switchConfirm, switchAction, switchNote, cancel
        case groupPlans, startA11y, continueA11y, languagesHint, openPlanHint
        case alsoReading, youRead, openGroup, openGroupHint, startGroupNote
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .plansTitle:
            [.en: "Plans", .zhHans: "计划", .ms: "Pelan", .ta: "திட்டங்கள்"]
        case .chipMine:
            [.en: "My plans", .zhHans: "我的计划", .ms: "Pelan saya", .ta: "என் திட்டங்கள்"]
        case .chipFind:
            [.en: "Find plans", .zhHans: "寻找计划", .ms: "Cari pelan", .ta: "திட்டங்களைத் தேடு"]
        case .planLanguages:
            [.en: "Plan languages", .zhHans: "计划语言", .ms: "Bahasa pelan", .ta: "திட்ட மொழிகள்"]
        case .daysLangs:
            [.en: "%d days · %d languages", .zhHans: "%d天 · %d种语言", .ms: "%d hari · %d bahasa", .ta: "%d நாட்கள் · %d மொழிகள்"]
        case .daysOnly:
            [.en: "%d days", .zhHans: "%d天", .ms: "%d hari", .ta: "%d நாட்கள்"]
        case .current:
            [.en: "Current", .zhHans: "进行中", .ms: "Semasa", .ta: "நடப்பு"]
        case .start:
            [.en: "Start", .zhHans: "开始", .ms: "Mula", .ta: "தொடங்கு"]
        case .continueAction:
            [.en: "Continue", .zhHans: "继续", .ms: "Teruskan", .ta: "தொடர்"]
        case .switchConfirm:
            [.en: "Read this plan with your group?", .zhHans: "和小组一起读这个计划？", .ms: "Baca pelan ini bersama kumpulan anda?", .ta: "இந்தத் திட்டத்தை உங்கள் குழுவுடன் வாசிக்கவா?"]
        case .switchAction:
            [.en: "Read with my group", .zhHans: "和小组一起读", .ms: "Baca bersama kumpulan", .ta: "என் குழுவுடன் வாசி"]
        case .switchNote:
            [.en: "Progress is kept for each plan, so you can switch back any time.",
             .zhHans: "每个计划的进度都会保留，你随时可以切换回来。",
             .ms: "Kemajuan disimpan untuk setiap pelan, jadi anda boleh bertukar semula bila-bila masa.",
             .ta: "ஒவ்வொரு திட்டத்தின் முன்னேற்றமும் சேமிக்கப்படும், எனவே எப்போது வேண்டுமானாலும் திரும்பலாம்."]
        case .cancel:
            [.en: "Cancel", .zhHans: "取消", .ms: "Batal", .ta: "ரத்து செய்"]
        case .groupPlans:
            [.en: "Plans for your group", .zhHans: "适合你小组的计划", .ms: "Pelan untuk kumpulan anda", .ta: "உங்கள் குழுவுக்கான திட்டங்கள்"]
        case .startA11y:
            [.en: "Start %@", .zhHans: "开始%@", .ms: "Mula %@", .ta: "%@ தொடங்கு"]
        case .continueA11y:
            [.en: "Continue %@", .zhHans: "继续%@", .ms: "Teruskan %@", .ta: "%@ தொடர்"]
        case .languagesHint:
            [.en: "Opens your language profile", .zhHans: "打开你的语言设置", .ms: "Membuka profil bahasa anda", .ta: "உங்கள் மொழி சுயவிவரத்தைத் திறக்கும்"]
        case .openPlanHint:
            [.en: "Opens the plan", .zhHans: "打开这个计划", .ms: "Membuka pelan", .ta: "திட்டத்தைத் திறக்கும்"]
        case .alsoReading:
            [.en: "Also reading", .zhHans: "也在读", .ms: "Turut dibaca", .ta: "மேலும் வாசிப்பவை"]
        case .youRead:
            [.en: "You've read %d of %d days", .zhHans: "你已读 %d / %d 天",
             .ms: "Anda telah membaca %d daripada %d hari", .ta: "%d / %d நாட்களை வாசித்துவிட்டீர்கள்"]
        case .openGroup:
            [.en: "Open", .zhHans: "打开", .ms: "Buka", .ta: "திற"]
        case .openGroupHint:
            [.en: "Opens this group here", .zhHans: "在这里打开这个小组",
             .ms: "Membuka kumpulan ini di sini", .ta: "இந்தக் குழுவை இங்கே திறக்கும்"]
        case .startGroupNote:
            [.en: "Pick a plan and invite friends. Everyone reads in their own language.",
             .zhHans: "选一个计划，邀请朋友。每个人都用自己的语言读。",
             .ms: "Pilih pelan dan jemput rakan. Setiap orang membaca dalam bahasa sendiri.",
             .ta: "ஒரு திட்டத்தைத் தேர்ந்தெடுத்து நண்பர்களை அழையுங்கள். ஒவ்வொருவரும் தம் மொழியில் வாசிப்பார்கள்."]
        }
    }
}
