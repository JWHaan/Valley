import Foundation

// OWNER: Kynaston.
// UI strings for the Plan / Group screens, keyed by the reader's *profile* language
// (not the device locale) so Ah Ma's phone says "完成第 1 天" even on an English iPhone.
// Native-speaker review needed for ms / ta.

enum PlanStrings {
    enum Key {
        case planTab, dayOf, markComplete, completed, readFullChapter, groupTalk
        case finishedDay, readIn, translatedFrom, viewOriginal, hideOriginal
        case placeholder, noComments, noCommentsHint, you, send, tagVerse, switchPersona
        case alsoRead, choosePlan, daysCount, adaptedFrom, viewOnYouVersion
        case cantReachGroup, retry, notSent, writtenIn
        case translatingFrom, translateFailed, showTranslation, sharedWithYou, sharedPlan
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .planTab:
            [.en: "Plan", .zhHans: "计划", .ms: "Rancangan", .ta: "திட்டம்"]
        case .dayOf:
            [.en: "Day %d of %d", .zhHans: "第 %d 天 · 共 %d 天", .ms: "Hari %d daripada %d", .ta: "நாள் %d / %d"]
        case .markComplete:
            [.en: "Mark Day %d Complete", .zhHans: "完成第 %d 天", .ms: "Tandakan Hari %d Selesai", .ta: "நாள் %d-ஐ முடித்தேன்"]
        case .completed:
            [.en: "Day %d complete", .zhHans: "第 %d 天已完成", .ms: "Hari %d selesai", .ta: "நாள் %d முடிந்தது"]
        case .readFullChapter:
            [.en: "Read full chapter", .zhHans: "阅读整章", .ms: "Baca seluruh pasal", .ta: "முழு அதிகாரத்தையும் வாசி"]
        case .groupTalk:
            [.en: "Group Talk", .zhHans: "小组分享", .ms: "Perbincangan Kumpulan", .ta: "குழு உரையாடல்"]
        case .finishedDay:
            [.en: "%@ finished Day %d", .zhHans: "%@ 完成了第 %d 天", .ms: "%@ selesai Hari %d", .ta: "%@ நாள் %d-ஐ முடித்தார்"]
        case .readIn:
            [.en: "read in %@", .zhHans: "用%@阅读", .ms: "dibaca dalam %@", .ta: "%@ மொழியில் வாசித்தார்"]
        case .translatedFrom:
            [.en: "Translated from %@", .zhHans: "译自%@", .ms: "Diterjemah daripada %@", .ta: "%@ இலிருந்து மொழிபெயர்க்கப்பட்டது"]
        case .viewOriginal:
            [.en: "View original", .zhHans: "查看原文", .ms: "Lihat asal", .ta: "மூலத்தைக் காண்க"]
        case .hideOriginal:
            [.en: "Hide original", .zhHans: "隐藏原文", .ms: "Sembunyi asal", .ta: "மூலத்தை மறை"]
        case .placeholder:
            [.en: "Share a reflection…", .zhHans: "分享你的感想…", .ms: "Kongsi renungan…", .ta: "உங்கள் சிந்தனையைப் பகிருங்கள்…"]
        case .noComments:
            [.en: "No reflections yet", .zhHans: "还没有感想", .ms: "Belum ada renungan", .ta: "இன்னும் சிந்தனைகள் இல்லை"]
        case .noCommentsHint:
            [.en: "Share yours below for your group to see.", .zhHans: "在下方分享，小组成员都能看到。",
             .ms: "Kongsi di bawah untuk dilihat oleh kumpulan anda.", .ta: "உங்கள் குழுவினர் காண கீழே பகிருங்கள்."]
        case .you:
            [.en: "You", .zhHans: "你", .ms: "Anda", .ta: "நீங்கள்"]
        case .send:
            [.en: "Send", .zhHans: "发送", .ms: "Hantar", .ta: "அனுப்பு"]
        case .tagVerse:
            [.en: "Tag verse", .zhHans: "标记经文", .ms: "Tag ayat", .ta: "வசனத்தைக் குறி"]
        case .switchPersona:
            [.en: "Demo persona", .zhHans: "演示角色", .ms: "Persona demo", .ta: "டெமோ நபர்"]
        case .alsoRead:
            [.en: "Also read", .zhHans: "延伸阅读", .ms: "Baca juga", .ta: "இவற்றையும் வாசியுங்கள்"]
        case .choosePlan:
            [.en: "Choose a plan", .zhHans: "选择计划", .ms: "Pilih rancangan", .ta: "திட்டத்தைத் தேர்ந்தெடுங்கள்"]
        case .daysCount:
            [.en: "%d days", .zhHans: "%d 天", .ms: "%d hari", .ta: "%d நாட்கள்"]
        case .adaptedFrom:
            [.en: "Outline and readings from “%@” by %@. Reflections written by BridgeWord.",
             .zhHans: "大纲与经文取自 %2$@ 的《%1$@》。默想内容由 BridgeWord 撰写。",
             .ms: "Rangka dan bacaan daripada “%@” oleh %@. Renungan ditulis oleh BridgeWord.",
             .ta: "%2$@ வழங்கிய “%1$@” திட்டத்திலிருந்து வரைவும் வேதப்பகுதிகளும். சிந்தனைகள் BridgeWord எழுதியவை."]
        case .viewOnYouVersion:
            [.en: "View original plan on YouVersion", .zhHans: "在 YouVersion 查看原计划",
             .ms: "Lihat rancangan asal di YouVersion", .ta: "YouVersion-இல் மூலத் திட்டத்தைக் காண்க"]
        case .cantReachGroup:
            [.en: "Can't reach your group", .zhHans: "无法连接到小组", .ms: "Tidak dapat menghubungi kumpulan anda",
             .ta: "உங்கள் குழுவை அடைய முடியவில்லை"]
        case .retry:
            [.en: "Try again", .zhHans: "重试", .ms: "Cuba lagi", .ta: "மீண்டும் முயல்க"]
        case .notSent:
            [.en: "Not sent · Tap to retry", .zhHans: "未发送 · 点按重试", .ms: "Tidak dihantar · Ketik untuk cuba lagi",
             .ta: "அனுப்பப்படவில்லை · மீண்டும் முயல தட்டவும்"]
        case .writtenIn:
            [.en: "Written in %@", .zhHans: "以%@撰写", .ms: "Ditulis dalam %@", .ta: "%@ மொழியில் எழுதப்பட்டது"]
        case .translatingFrom:
            [.en: "Translating from %@…", .zhHans: "正在从%@翻译…", .ms: "Menterjemah daripada %@…", .ta: "%@ இலிருந்து மொழிபெயர்க்கிறது…"]
        case .translateFailed:
            [.en: "Couldn't translate right now. Showing the original.", .zhHans: "暂时无法翻译，正在显示原文。",
             .ms: "Tidak dapat menterjemah sekarang. Memaparkan teks asal.", .ta: "இப்போது மொழிபெயர்க்க முடியவில்லை. மூலம் காட்டப்படுகிறது."]
        case .showTranslation:
            [.en: "Show translation", .zhHans: "显示译文", .ms: "Tunjuk terjemahan", .ta: "மொழிபெயர்ப்பைக் காட்டு"]
        case .sharedWithYou:
            [.en: "Shared with you", .zhHans: "与你分享", .ms: "Dikongsi dengan anda", .ta: "உங்களுடன் பகிரப்பட்டது"]
        case .sharedPlan:
            [.en: "%@ shared a plan", .zhHans: "%@ 分享了一个计划", .ms: "%@ berkongsi satu rancangan", .ta: "%@ ஒரு திட்டத்தைப் பகிர்ந்தார்"]
        }
    }
}

extension GroupComment {
    /// "ROM 8:28" → "罗马书 8:28" for the reader's language.
    func localizedVerseRef(_ lang: AppLang) -> String? {
        guard let verseRef else { return nil }
        let parts = verseRef.split(separator: " ", maxSplits: 1)
        guard parts.count == 2 else { return verseRef }
        return "\(BookNames.name(String(parts[0]), lang: lang)) \(parts[1])"
    }
}
