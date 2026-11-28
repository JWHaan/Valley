// ms/ta: UNREVIEWED machine-drafted, needs a native reader
import Foundation

// W1-11 chrome strings (PLAN 2.7): Library lists, streak and badges, Discover search, group prayers.
// Keyed by languages.profile.primary. phoneOnly, notSynced and translationPending duplicate other
// tables on purpose, so no Wave-1 package depends on another package's strings file.
// Each b… key is a badge name and each r… key is its rule.

enum LibraryStrings {
    enum Key {
        case chipHighlights, chipNotes, chipSaved, chipPrayers
        case emptyHighlights, emptyNotes, emptySaved, emptyPrayers
        case newPrayer, answered, markAnswered, privateTag, sharedTag, delete
        case phoneOnly, offlineCached, notSynced
        case streakTitle, streakDays, streakBest, streakZero
        case badgesTitle, badgesCount, allBadges, earned, locked
        case bFirstHighlight, rFirstHighlight, bFirstNote, rFirstNote, bFirstSave, rFirstSave
        case bFirstPrayer, rFirstPrayer, bFirstReflection, rFirstReflection, bFirstPlanDay, rFirstPlanDay
        case bStreak3, rStreak3, bStreak7, rStreak7, bPlanComplete, rPlanComplete
        case searchPlaceholder, searchClear, searchIn, searchNoResults
        case groupPrayers, groupPrayersEmpty, addPrayer, machineTranslated, showOriginal, showTranslation
        case translationPending
        // Additions beyond the PLAN table (all four languages).
        case removeSaved, retrySync
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    /// Badge name, e.g. "First highlight".
    static func name(_ kind: BadgeKind, _ lang: AppLang) -> String {
        switch kind {
        case .firstHighlight: t(.bFirstHighlight, lang)
        case .firstNote: t(.bFirstNote, lang)
        case .firstSave: t(.bFirstSave, lang)
        case .firstPrayer: t(.bFirstPrayer, lang)
        case .firstReflection: t(.bFirstReflection, lang)
        case .firstPlanDay: t(.bFirstPlanDay, lang)
        case .streak3: t(.bStreak3, lang)
        case .streak7: t(.bStreak7, lang)
        case .planComplete: t(.bPlanComplete, lang)
        }
    }

    /// How a badge is earned, e.g. "Highlight a verse".
    static func rule(_ kind: BadgeKind, _ lang: AppLang) -> String {
        switch kind {
        case .firstHighlight: t(.rFirstHighlight, lang)
        case .firstNote: t(.rFirstNote, lang)
        case .firstSave: t(.rFirstSave, lang)
        case .firstPrayer: t(.rFirstPrayer, lang)
        case .firstReflection: t(.rFirstReflection, lang)
        case .firstPlanDay: t(.rFirstPlanDay, lang)
        case .streak3: t(.rStreak3, lang)
        case .streak7: t(.rStreak7, lang)
        case .planComplete: t(.rPlanComplete, lang)
        }
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .chipHighlights:
            [.en: "Highlights", .zhHans: "标记", .ms: "Serlahan", .ta: "முன்னிலைகள்"]
        case .chipNotes:
            [.en: "Notes", .zhHans: "笔记", .ms: "Nota", .ta: "குறிப்புகள்"]
        case .chipSaved:
            [.en: "Saved", .zhHans: "收藏", .ms: "Disimpan", .ta: "சேமித்தவை"]
        case .chipPrayers:
            [.en: "Prayers", .zhHans: "祷告", .ms: "Doa", .ta: "ஜெபங்கள்"]
        case .emptyHighlights:
            [.en: "Highlight a verse in the Bible tab and it shows here.",
             .zhHans: "在圣经页标记经文，就会显示在这里。",
             .ms: "Serlahkan ayat di tab Alkitab dan ia dipaparkan di sini.",
             .ta: "வேதாகமத் தாவலில் ஒரு வசனத்தை முன்னிலைப்படுத்தினால் அது இங்கே தோன்றும்."]
        case .emptyNotes:
            [.en: "Notes you write on verses show here.",
             .zhHans: "你为经文写的笔记会显示在这里。",
             .ms: "Nota yang anda tulis pada ayat dipaparkan di sini.",
             .ta: "வசனங்களில் நீங்கள் எழுதும் குறிப்புகள் இங்கே தோன்றும்."]
        case .emptySaved:
            [.en: "Verses you save show here.",
             .zhHans: "你收藏的经文会显示在这里。",
             .ms: "Ayat yang anda simpan dipaparkan di sini.",
             .ta: "நீங்கள் சேமிக்கும் வசனங்கள் இங்கே தோன்றும்."]
        case .emptyPrayers:
            [.en: "Your prayers show here.",
             .zhHans: "你的祷告会显示在这里。",
             .ms: "Doa anda dipaparkan di sini.",
             .ta: "உங்கள் ஜெபங்கள் இங்கே தோன்றும்."]
        case .newPrayer:
            [.en: "New prayer", .zhHans: "新祷告", .ms: "Doa baharu", .ta: "புதிய ஜெபம்"]
        case .answered:
            [.en: "Answered", .zhHans: "已蒙应允", .ms: "Dijawab", .ta: "பதில் கிடைத்தது"]
        case .markAnswered:
            [.en: "Mark as answered", .zhHans: "标记为已蒙应允", .ms: "Tandakan sebagai dijawab",
             .ta: "பதில் கிடைத்ததாகக் குறி"]
        case .privateTag:
            [.en: "Private", .zhHans: "私密", .ms: "Peribadi", .ta: "தனிப்பட்டது"]
        case .sharedTag:
            [.en: "Shared with group", .zhHans: "已与小组分享", .ms: "Dikongsi dengan kumpulan",
             .ta: "குழுவுடன் பகிரப்பட்டது"]
        case .delete:
            [.en: "Delete", .zhHans: "删除", .ms: "Padam", .ta: "நீக்கு"]
        case .phoneOnly:
            [.en: "Saved on this phone only", .zhHans: "仅保存在此手机上",
             .ms: "Disimpan pada telefon ini sahaja", .ta: "இந்த தொலைபேசியில் மட்டும் சேமிக்கப்பட்டது"]
        case .offlineCached:
            [.en: "Offline · showing what's saved on this phone",
             .zhHans: "离线 · 显示此手机上保存的内容",
             .ms: "Luar talian · menunjukkan yang disimpan pada telefon ini",
             .ta: "இணைப்பு இல்லை · இந்த தொலைபேசியில் சேமித்தவை காட்டப்படுகின்றன"]
        case .notSynced:
            [.en: "Not synced yet", .zhHans: "尚未同步", .ms: "Belum disegerakkan",
             .ta: "இன்னும் ஒத்திசைக்கப்படவில்லை"]
        case .streakTitle:
            [.en: "App streak", .zhHans: "连续使用", .ms: "Rentetan aplikasi", .ta: "தொடர் பயன்பாடு"]
        case .streakDays:
            [.en: "%d days", .zhHans: "%d 天", .ms: "%d hari", .ta: "%d நாட்கள்"]
        case .streakBest:
            [.en: "Best: %d", .zhHans: "最佳：%d", .ms: "Terbaik: %d", .ta: "சிறந்தது: %d"]
        case .streakZero:
            [.en: "Read, highlight or pray today to start a streak.",
             .zhHans: "今天阅读、标记或祷告，就能开始连续记录。",
             .ms: "Baca, serlah atau berdoa hari ini untuk memulakan rentetan.",
             .ta: "தொடரைத் தொடங்க இன்று வாசியுங்கள், முன்னிலைப்படுத்துங்கள் அல்லது ஜெபியுங்கள்."]
        case .badgesTitle:
            [.en: "Badges", .zhHans: "徽章", .ms: "Lencana", .ta: "பதக்கங்கள்"]
        case .badgesCount:
            [.en: "%d of %d", .zhHans: "%d / %d", .ms: "%d daripada %d", .ta: "%d / %d"]
        case .allBadges:
            [.en: "All badges", .zhHans: "全部徽章", .ms: "Semua lencana", .ta: "அனைத்து பதக்கங்கள்"]
        case .earned:
            [.en: "Earned", .zhHans: "已获得", .ms: "Diperoleh", .ta: "பெற்றது"]
        case .locked:
            [.en: "Locked", .zhHans: "未解锁", .ms: "Berkunci", .ta: "பூட்டப்பட்டது"]
        case .bFirstHighlight:
            [.en: "First highlight", .zhHans: "首次标记", .ms: "Serlahan pertama", .ta: "முதல் முன்னிலை"]
        case .rFirstHighlight:
            [.en: "Highlight a verse", .zhHans: "标记一节经文", .ms: "Serlahkan satu ayat",
             .ta: "ஒரு வசனத்தை முன்னிலைப்படுத்துங்கள்"]
        case .bFirstNote:
            [.en: "First note", .zhHans: "第一条笔记", .ms: "Nota pertama", .ta: "முதல் குறிப்பு"]
        case .rFirstNote:
            [.en: "Write a note on a verse", .zhHans: "为经文写一条笔记", .ms: "Tulis nota pada satu ayat",
             .ta: "ஒரு வசனத்தில் குறிப்பு எழுதுங்கள்"]
        case .bFirstSave:
            [.en: "First save", .zhHans: "首次收藏", .ms: "Simpanan pertama", .ta: "முதல் சேமிப்பு"]
        case .rFirstSave:
            [.en: "Save a verse", .zhHans: "收藏一节经文", .ms: "Simpan satu ayat", .ta: "ஒரு வசனத்தைச் சேமியுங்கள்"]
        case .bFirstPrayer:
            [.en: "First prayer", .zhHans: "第一条祷告", .ms: "Doa pertama", .ta: "முதல் ஜெபம்"]
        case .rFirstPrayer:
            [.en: "Write a prayer", .zhHans: "写一条祷告", .ms: "Tulis satu doa", .ta: "ஒரு ஜெபத்தை எழுதுங்கள்"]
        case .bFirstReflection:
            [.en: "First reflection", .zhHans: "第一条感想", .ms: "Renungan pertama", .ta: "முதல் சிந்தனை"]
        case .rFirstReflection:
            [.en: "Share a reflection with your group", .zhHans: "与小组分享一条感想",
             .ms: "Kongsi renungan dengan kumpulan anda", .ta: "உங்கள் குழுவுடன் ஒரு சிந்தனையைப் பகிருங்கள்"]
        case .bFirstPlanDay:
            [.en: "First plan day", .zhHans: "完成第一天", .ms: "Hari pelan pertama", .ta: "முதல் திட்ட நாள்"]
        case .rFirstPlanDay:
            [.en: "Finish a day of your plan", .zhHans: "完成计划中的一天", .ms: "Selesaikan satu hari pelan anda",
             .ta: "உங்கள் திட்டத்தின் ஒரு நாளை முடியுங்கள்"]
        case .bStreak3:
            [.en: "3-day streak", .zhHans: "连续 3 天", .ms: "Rentetan 3 hari", .ta: "3 நாள் தொடர்"]
        case .rStreak3:
            [.en: "Use Valley 3 days in a row", .zhHans: "连续 3 天使用 Valley", .ms: "Guna Valley 3 hari berturut-turut",
             .ta: "Valley-ஐ தொடர்ந்து 3 நாட்கள் பயன்படுத்துங்கள்"]
        case .bStreak7:
            [.en: "7-day streak", .zhHans: "连续 7 天", .ms: "Rentetan 7 hari", .ta: "7 நாள் தொடர்"]
        case .rStreak7:
            [.en: "Use Valley 7 days in a row", .zhHans: "连续 7 天使用 Valley", .ms: "Guna Valley 7 hari berturut-turut",
             .ta: "Valley-ஐ தொடர்ந்து 7 நாட்கள் பயன்படுத்துங்கள்"]
        case .bPlanComplete:
            [.en: "Plan complete", .zhHans: "完成计划", .ms: "Pelan selesai", .ta: "திட்டம் நிறைவு"]
        case .rPlanComplete:
            [.en: "Finish every day of the plan", .zhHans: "完成计划的每一天", .ms: "Selesaikan setiap hari pelan",
             .ta: "திட்டத்தின் எல்லா நாட்களையும் முடியுங்கள்"]
        case .searchPlaceholder:
            [.en: "Search verses", .zhHans: "搜索经文", .ms: "Cari ayat", .ta: "வசனங்களைத் தேடு"]
        case .searchClear:
            [.en: "Clear search", .zhHans: "清除搜索", .ms: "Kosongkan carian", .ta: "தேடலை அழி"]
        case .searchIn:
            [.en: "Searching %@", .zhHans: "正在搜索 %@", .ms: "Mencari dalam %@", .ta: "%@ இல் தேடுகிறது"]
        case .searchNoResults:
            [.en: "No verses found for \"%@\".", .zhHans: "未找到与“%@”相关的经文。",
             .ms: "Tiada ayat ditemui untuk \"%@\".", .ta: "\"%@\" க்கு வசனங்கள் எதுவும் கிடைக்கவில்லை."]
        case .groupPrayers:
            [.en: "Group prayers", .zhHans: "小组祷告", .ms: "Doa kumpulan", .ta: "குழு ஜெபங்கள்"]
        case .groupPrayersEmpty:
            [.en: "No shared prayers yet. Add one for your group.",
             .zhHans: "还没有分享的祷告。为小组添加一条吧。",
             .ms: "Belum ada doa dikongsi. Tambah satu untuk kumpulan anda.",
             .ta: "இன்னும் பகிரப்பட்ட ஜெபங்கள் இல்லை. உங்கள் குழுவுக்காக ஒன்றைச் சேருங்கள்."]
        case .addPrayer:
            [.en: "Add a prayer", .zhHans: "添加祷告", .ms: "Tambah doa", .ta: "ஜெபத்தைச் சேர்"]
        case .machineTranslated:
            [.en: "Machine translation from %@", .zhHans: "由%@机器翻译", .ms: "Terjemahan mesin daripada %@",
             .ta: "%@ இலிருந்து இயந்திர மொழிபெயர்ப்பு"]
        case .showOriginal:
            [.en: "Show original", .zhHans: "显示原文", .ms: "Tunjuk asal", .ta: "மூலத்தைக் காட்டு"]
        case .showTranslation:
            [.en: "Show translation", .zhHans: "显示译文", .ms: "Tunjuk terjemahan", .ta: "மொழிபெயர்ப்பைக் காட்டு"]
        case .translationPending:
            [.en: "Translation on its way", .zhHans: "翻译稍后送达", .ms: "Terjemahan sedang dalam perjalanan",
             .ta: "மொழிபெயர்ப்பு வருகிறது"]
        case .removeSaved:
            [.en: "Remove from saved", .zhHans: "从收藏中移除", .ms: "Buang daripada simpanan",
             .ta: "சேமித்தவையிலிருந்து நீக்கு"]
        case .retrySync:
            [.en: "Try syncing again", .zhHans: "重新同步", .ms: "Cuba segerakkan semula",
             .ta: "மீண்டும் ஒத்திசைக்க முயல்க"]
        }
    }
}
