// ms/ta: UNREVIEWED machine-drafted, needs a native reader
import Foundation

// Verse sheet, panes, Peek, side by side and plan reader strings (PLAN 2.7). W0 owns this file.
// noLicensed: first %@ = AppLang.displayName of the missing language, second %@ = abbreviation being read (e.g. "BSB").

enum VerseActionStrings {
    enum Key {
        case selected, translate, otherLanguages, readIn, copy, copied, copiedReference, share, compare
        case reflect, reflectHint, studyAidLabel, studyAidSource, translating, loadingVersion, offlineAid
        case notPermitted, noLicensed, copyBoth, previousVerse, nextVerse, sideBySide, compareOnlyOne
        case unofficialQuote, paraphraseNote, readPassage
        case highlight, removeHighlight, moreColors, image, note, save, saved, pray
        case listen, stopListening, deviceVoice
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .selected:
            [.en: "Selected: %@", .zhHans: "已选：%@", .ms: "Dipilih: %@", .ta: "தேர்ந்தெடுத்தது: %@"]
        case .translate:
            [.en: "Translate", .zhHans: "翻译", .ms: "Terjemah", .ta: "மொழிபெயர்"]
        case .otherLanguages:
            [.en: "Other languages", .zhHans: "其他语言", .ms: "Bahasa lain", .ta: "பிற மொழிகள்"]
        case .readIn:
            [.en: "Read this verse in %@", .zhHans: "用%@阅读这节经文", .ms: "Baca ayat ini dalam %@", .ta: "இந்த வசனத்தை %@ இல் வாசி"]
        case .copy:
            [.en: "Copy", .zhHans: "复制", .ms: "Salin", .ta: "நகலெடு"]
        case .copied:
            [.en: "Copied", .zhHans: "已复制", .ms: "Disalin", .ta: "நகலெடுக்கப்பட்டது"]
        case .copiedReference:
            [.en: "Copied reference", .zhHans: "已复制经文出处", .ms: "Rujukan disalin", .ta: "குறிப்பு நகலெடுக்கப்பட்டது"]
        case .share:
            [.en: "Share", .zhHans: "分享", .ms: "Kongsi", .ta: "பகிர்"]
        case .compare:
            [.en: "Compare", .zhHans: "对照", .ms: "Banding", .ta: "ஒப்பிடு"]
        case .reflect:
            [.en: "Reflect", .zhHans: "写感想", .ms: "Renung", .ta: "சிந்தி"]
        case .reflectHint:
            [.en: "Share a reflection on this verse with your group", .zhHans: "与小组分享你对这节经文的感想", .ms: "Kongsi renungan ayat ini dengan kumpulan anda", .ta: "இந்த வசனம் பற்றிய சிந்தனையை உங்கள் குழுவுடன் பகிர்"]
        case .studyAidLabel:
            [.en: "Machine translation · study aid, not Scripture", .zhHans: "机器翻译 · 学习辅助，并非经文", .ms: "Terjemahan mesin · bantuan belajar, bukan Kitab Suci", .ta: "இயந்திர மொழிபெயர்ப்பு · படிப்பு உதவி, வேதவசனம் அல்ல"]
        case .studyAidSource:
            [.en: "Translated by machine from %@", .zhHans: "由机器译自 %@", .ms: "Diterjemah oleh mesin daripada %@", .ta: "%@ இலிருந்து இயந்திரம் மொழிபெயர்த்தது"]
        case .translating:
            [.en: "Translating…", .zhHans: "正在翻译…", .ms: "Sedang menterjemah…", .ta: "மொழிபெயர்க்கிறது…"]
        case .loadingVersion:
            [.en: "Loading %@…", .zhHans: "正在载入 %@…", .ms: "Memuatkan %@…", .ta: "%@ ஏற்றுகிறது…"]
        case .offlineAid:
            [.en: "Translation needs a connection. Your verse is still here.", .zhHans: "翻译需要网络连接。你的经文仍在这里。", .ms: "Terjemahan memerlukan sambungan. Ayat anda masih di sini.", .ta: "மொழிபெயர்ப்புக்கு இணைப்பு தேவை. உங்கள் வசனம் இங்கேயே உள்ளது."]
        case .notPermitted:
            [.en: "This version can't be shown here.", .zhHans: "此版本无法在此显示。", .ms: "Versi ini tidak boleh dipaparkan di sini.", .ta: "இந்தப் பதிப்பை இங்கே காட்ட முடியாது."]
        case .noLicensed:
            [.en: "No licensed %@ Bible is available yet. You're reading %@.", .zhHans: "暂无获授权的%@圣经。你正在阅读 %@。", .ms: "Belum ada Alkitab %@ berlesen. Anda sedang membaca %@.", .ta: "உரிமம் பெற்ற %@ வேதாகமம் இன்னும் இல்லை. நீங்கள் %@ வாசிக்கிறீர்கள்."]
        case .copyBoth:
            [.en: "Copy both", .zhHans: "复制两种语言", .ms: "Salin kedua-duanya", .ta: "இரண்டையும் நகலெடு"]
        case .previousVerse:
            [.en: "Previous verse", .zhHans: "上一节", .ms: "Ayat sebelumnya", .ta: "முந்தைய வசனம்"]
        case .nextVerse:
            [.en: "Next verse", .zhHans: "下一节", .ms: "Ayat seterusnya", .ta: "அடுத்த வசனம்"]
        case .sideBySide:
            [.en: "Side by side", .zhHans: "并排阅读", .ms: "Sebelah-menyebelah", .ta: "அருகருகே"]
        case .compareOnlyOne:
            [.en: "This is the only licensed version Valley can show in %@.", .zhHans: "这是 Valley 能显示的唯一%@授权版本。", .ms: "Ini satu-satunya versi berlesen %@ yang boleh dipaparkan Valley.", .ta: "Valley காட்டக்கூடிய ஒரே உரிமம் பெற்ற %@ பதிப்பு இது."]
        case .unofficialQuote:
            [.en: "Unofficial rendering · not from a licensed Bible", .zhHans: "非官方译文 · 并非出自授权圣经", .ms: "Terjemahan tidak rasmi · bukan daripada Alkitab berlesen", .ta: "அதிகாரப்பூர்வமற்ற மொழியாக்கம் · உரிமம் பெற்ற வேதாகமத்திலிருந்து அல்ல"]
        case .paraphraseNote:
            [.en: "Any Scripture quoted here is the plan writer's rendering, not from a licensed Bible.", .zhHans: "此处引用的经文为计划作者的译述，并非出自授权圣经。", .ms: "Petikan Kitab Suci di sini ialah olahan penulis pelan, bukan daripada Alkitab berlesen.", .ta: "இங்கு மேற்கோள் காட்டப்படும் வேதவசனம் திட்ட ஆசிரியரின் மொழியாக்கம், உரிமம் பெற்ற வேதாகமத்திலிருந்து அல்ல."]
        case .readPassage:
            [.en: "Read %@ in your Bible", .zhHans: "在你的圣经中阅读 %@", .ms: "Baca %@ dalam Alkitab anda", .ta: "%@ ஐ உங்கள் வேதாகமத்தில் வாசி"]
        case .highlight:
            [.en: "Highlight", .zhHans: "标记", .ms: "Serlah", .ta: "முன்னிலைப்படுத்து"]
        case .removeHighlight:
            [.en: "Remove highlight", .zhHans: "移除标记", .ms: "Buang serlahan", .ta: "முன்னிலையை நீக்கு"]
        case .moreColors:
            [.en: "More colours", .zhHans: "更多颜色", .ms: "Lagi warna", .ta: "மேலும் நிறங்கள்"]
        case .image:
            [.en: "Image", .zhHans: "图片", .ms: "Imej", .ta: "படம்"]
        case .note:
            [.en: "Note", .zhHans: "笔记", .ms: "Nota", .ta: "குறிப்பு"]
        case .save:
            [.en: "Save", .zhHans: "收藏", .ms: "Simpan", .ta: "சேமி"]
        case .saved:
            [.en: "Saved", .zhHans: "已收藏", .ms: "Disimpan", .ta: "சேமிக்கப்பட்டது"]
        case .pray:
            [.en: "Pray", .zhHans: "祷告", .ms: "Berdoa", .ta: "ஜெபி"]
        case .listen:
            [.en: "Listen", .zhHans: "收听", .ms: "Dengar", .ta: "கேள்"]
        case .stopListening:
            [.en: "Stop listening", .zhHans: "停止收听", .ms: "Berhenti mendengar", .ta: "கேட்பதை நிறுத்து"]
        case .deviceVoice:
            [.en: "Device voice · not a recorded Bible", .zhHans: "设备语音 · 并非录制的圣经", .ms: "Suara peranti · bukan Alkitab rakaman", .ta: "சாதனக் குரல் · பதிவுசெய்யப்பட்ட வேதாகமம் அல்ல"]
        }
    }
}
