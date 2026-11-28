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
        case communityHeader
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
        case .communityHeader:
            [.en: "Your group · %d people", .zhHans: "你的小组 · %d 人", .ms: "Kumpulan anda · %d orang", .ta: "உங்கள் குழு · %d பேர்"]
        }
    }
}
