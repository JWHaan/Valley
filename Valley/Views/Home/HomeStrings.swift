// ms/ta: UNREVIEWED machine-drafted, needs a native reader
import Foundation

// Home chrome strings (PLAN 2.7, W1-4). Keyed by languages.profile.primary.

enum HomeStrings {
    enum Key {
        case today, community
        case morning, afternoon, evening
        case morningNoName, afternoonNoName, eveningNoName
        case todayDay, startsOn, readToday, presence, presenceNone
        case continuePlan, dayOfTotal, noReading
        // Home > Today group cards (HomeReadingTogetherCard, HomeLatestReflectionCard,
        // HomePlanRhythmCard, HomeGroupsSection).
        case readingTogether, readOfTotal, readersNames, readsIn
        case latestReflection
        case thisWeek, daysRead, todayIs, todayDone
        case startGroupDetail, opensCommunity, opensGroup
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .today:
            [.en: "Today", .zhHans: "今天", .ms: "Hari ini", .ta: "இன்று"]
        case .community:
            [.en: "Community", .zhHans: "社群", .ms: "Komuniti", .ta: "சமூகம்"]
        case .morning:
            [.en: "Good morning, %@", .zhHans: "早安，%@", .ms: "Selamat pagi, %@", .ta: "காலை வணக்கம், %@"]
        case .afternoon:
            [.en: "Good afternoon, %@", .zhHans: "午安，%@", .ms: "Selamat petang, %@", .ta: "மதிய வணக்கம், %@"]
        case .evening:
            [.en: "Good evening, %@", .zhHans: "晚上好，%@", .ms: "Selamat malam, %@", .ta: "மாலை வணக்கம், %@"]
        case .morningNoName:
            [.en: "Good morning", .zhHans: "早安", .ms: "Selamat pagi", .ta: "காலை வணக்கம்"]
        case .afternoonNoName:
            [.en: "Good afternoon", .zhHans: "午安", .ms: "Selamat petang", .ta: "மதிய வணக்கம்"]
        case .eveningNoName:
            [.en: "Good evening", .zhHans: "晚上好", .ms: "Selamat malam", .ta: "மாலை வணக்கம்"]
        case .todayDay:
            [.en: "Today · Day %d", .zhHans: "今天 · 第%d天", .ms: "Hari ini · Hari %d", .ta: "இன்று · நாள் %d"]
        case .startsOn:
            [.en: "Starts %@", .zhHans: "%@开始", .ms: "Bermula %@", .ta: "%@ தொடங்கும்"]
        case .readToday:
            [.en: "Read today's passage", .zhHans: "阅读今日经文", .ms: "Baca petikan hari ini", .ta: "இன்றைய பகுதியை வாசி"]
        case .presence:
            [.en: "%d read today", .zhHans: "今天 %d 人已读", .ms: "%d orang sudah membaca hari ini", .ta: "இன்று %d பேர் வாசித்தனர்"]
        case .presenceNone:
            [.en: "Be the first to read today", .zhHans: "成为今天第一个读经的人", .ms: "Jadilah yang pertama membaca hari ini", .ta: "இன்று முதலில் வாசிப்பவராக இருங்கள்"]
        case .continuePlan:
            [.en: "Continue plan", .zhHans: "继续计划", .ms: "Teruskan pelan", .ta: "திட்டத்தைத் தொடர்"]
        case .dayOfTotal:
            [.en: "Day %d of %d", .zhHans: "第%d天，共%d天", .ms: "Hari %d daripada %d", .ta: "நாள் %d / %d"]
        case .noReading:
            [.en: "Today's reading isn't available", .zhHans: "今日经文暂不可用", .ms: "Bacaan hari ini tidak tersedia", .ta: "இன்றைய வாசிப்பு கிடைக்கவில்லை"]
        case .readingTogether:
            [.en: "Reading together", .zhHans: "一起读经", .ms: "Membaca bersama", .ta: "ஒன்றாக வாசிக்கிறோம்"]
        case .readOfTotal:
            [.en: "%d of %d read today", .zhHans: "今天 %d/%d 人已读", .ms: "%d daripada %d sudah membaca hari ini", .ta: "இன்று %d / %d பேர் வாசித்தனர்"]
        case .readersNames:
            [.en: "Read today: %@", .zhHans: "今天已读：%@", .ms: "Sudah membaca hari ini: %@", .ta: "இன்று வாசித்தவர்கள்: %@"]
        case .readsIn:
            [.en: "Reads in %@", .zhHans: "阅读语言：%@", .ms: "Membaca dalam %@", .ta: "வாசிக்கும் மொழிகள்: %@"]
        case .latestReflection:
            [.en: "Latest reflection", .zhHans: "最新感想", .ms: "Renungan terkini", .ta: "சமீபத்திய சிந்தனை"]
        case .thisWeek:
            [.en: "This week", .zhHans: "本周", .ms: "Minggu ini", .ta: "இந்த வாரம்"]
        case .daysRead:
            [.en: "%d of %d days read", .zhHans: "已读 %d/%d 天", .ms: "%d daripada %d hari dibaca", .ta: "%d / %d நாட்கள் வாசிக்கப்பட்டன"]
        case .todayIs:
            [.en: "Today is Day %d", .zhHans: "今天是第%d天", .ms: "Hari ini Hari %d", .ta: "இன்று நாள் %d"]
        case .todayDone:
            [.en: "Today's reading done", .zhHans: "今日经文已读", .ms: "Bacaan hari ini selesai", .ta: "இன்றைய வாசிப்பு முடிந்தது"]
        case .startGroupDetail:
            [.en: "Read a plan with friends", .zhHans: "和朋友一起读计划", .ms: "Baca pelan bersama rakan", .ta: "நண்பர்களுடன் ஒரு திட்டத்தை வாசியுங்கள்"]
        case .opensCommunity:
            [.en: "Opens Community", .zhHans: "打开社群", .ms: "Membuka Komuniti", .ta: "சமூகத்தைத் திறக்கும்"]
        case .opensGroup:
            [.en: "Opens this group", .zhHans: "打开这个小组", .ms: "Membuka kumpulan ini", .ta: "இந்தக் குழுவைத் திறக்கும்"]
        }
    }
}
