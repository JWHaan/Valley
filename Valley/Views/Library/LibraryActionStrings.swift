// ms/ta: UNREVIEWED machine-drafted, needs a native reader
import Foundation

// Highlight tray, note editor, prayer composer, verse image and Listen strings (PLAN 2.7, W1-10).
// Keyed by languages.profile.primary.
// prayingWith / listening: %@ = "Romans 8:28 · BSB". imageBy: %@ = the image's attribution.
// noVoice: %@ = the language's name in the reader's language (e.g. "Tamil").

enum LibraryActionStrings {
    enum Key {
        case trayLabel, fewerColors
        case cYellow, cGreen, cBlue, cOrange, cPink, cPurple
        case notePlaceholder, saveNote, deleteNote, confirmDelete, cancel, noteTooLong
        case prayingWith, prayPlaceholder, shareWithGroup, privateNote, groupTranslated, savePrayer, prayerTooLong
        case imageBy, shareImage, noImage, imageFailed
        case listening, noVoice
        case phoneOnly
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .trayLabel:
            [.en: "Highlight colours", .zhHans: "标记颜色", .ms: "Warna serlahan", .ta: "முன்னிலை நிறங்கள்"]
        case .fewerColors:
            [.en: "Fewer colours", .zhHans: "收起颜色", .ms: "Kurang warna", .ta: "குறைவான நிறங்கள்"]
        case .cYellow:
            [.en: "Yellow", .zhHans: "黄色", .ms: "Kuning", .ta: "மஞ்சள்"]
        case .cGreen:
            [.en: "Green", .zhHans: "绿色", .ms: "Hijau", .ta: "பச்சை"]
        case .cBlue:
            [.en: "Blue", .zhHans: "蓝色", .ms: "Biru", .ta: "நீலம்"]
        case .cOrange:
            [.en: "Orange", .zhHans: "橙色", .ms: "Jingga", .ta: "ஆரஞ்சு"]
        case .cPink:
            [.en: "Pink", .zhHans: "粉色", .ms: "Merah jambu", .ta: "இளஞ்சிவப்பு"]
        case .cPurple:
            [.en: "Purple", .zhHans: "紫色", .ms: "Ungu", .ta: "ஊதா"]
        case .notePlaceholder:
            [.en: "Write what this verse means to you", .zhHans: "写下这节经文对你的意义", .ms: "Tulis maksud ayat ini bagi anda", .ta: "இந்த வசனம் உங்களுக்கு என்ன சொல்கிறது என்று எழுதுங்கள்"]
        case .saveNote:
            [.en: "Save note", .zhHans: "保存笔记", .ms: "Simpan nota", .ta: "குறிப்பைச் சேமி"]
        case .deleteNote:
            [.en: "Delete note", .zhHans: "删除笔记", .ms: "Padam nota", .ta: "குறிப்பை நீக்கு"]
        case .confirmDelete:
            [.en: "Delete this note?", .zhHans: "删除这条笔记？", .ms: "Padam nota ini?", .ta: "இந்தக் குறிப்பை நீக்கவா?"]
        case .cancel:
            [.en: "Cancel", .zhHans: "取消", .ms: "Batal", .ta: "ரத்துசெய்"]
        case .noteTooLong:
            [.en: "Notes can be up to 4,000 characters.", .zhHans: "笔记最多 4000 字。", .ms: "Nota boleh mencapai 4,000 aksara.", .ta: "குறிப்புகள் 4,000 எழுத்துகள் வரை இருக்கலாம்."]
        case .prayingWith:
            [.en: "Praying with %@", .zhHans: "以 %@ 祷告", .ms: "Berdoa dengan %@", .ta: "%@ உடன் ஜெபம்"]
        case .prayPlaceholder:
            [.en: "Write your prayer", .zhHans: "写下你的祷告", .ms: "Tulis doa anda", .ta: "உங்கள் ஜெபத்தை எழுதுங்கள்"]
        case .shareWithGroup:
            [.en: "Share with my group", .zhHans: "与小组分享", .ms: "Kongsi dengan kumpulan saya", .ta: "என் குழுவுடன் பகிர்"]
        case .privateNote:
            [.en: "Only you can see this prayer.", .zhHans: "只有你能看到这条祷告。", .ms: "Hanya anda boleh melihat doa ini.", .ta: "இந்த ஜெபத்தை நீங்கள் மட்டுமே பார்க்க முடியும்."]
        case .groupTranslated:
            [.en: "Shared prayers are machine-translated for your group.", .zhHans: "分享的祷告会以机器翻译给小组成员。", .ms: "Doa yang dikongsi diterjemah oleh mesin untuk kumpulan anda.", .ta: "பகிரப்பட்ட ஜெபங்கள் உங்கள் குழுவுக்காக இயந்திரத்தால் மொழிபெயர்க்கப்படும்."]
        case .savePrayer:
            [.en: "Save prayer", .zhHans: "保存祷告", .ms: "Simpan doa", .ta: "ஜெபத்தைச் சேமி"]
        case .prayerTooLong:
            [.en: "Prayers can be up to 2,000 characters.", .zhHans: "祷告最多 2000 字。", .ms: "Doa boleh mencapai 2,000 aksara.", .ta: "ஜெபங்கள் 2,000 எழுத்துகள் வரை இருக்கலாம்."]
        case .imageBy:
            [.en: "Image: %@", .zhHans: "图片：%@", .ms: "Imej: %@", .ta: "படம்: %@"]
        case .shareImage:
            [.en: "Share image", .zhHans: "分享图片", .ms: "Kongsi imej", .ta: "படத்தைப் பகிர்"]
        case .noImage:
            [.en: "No picture for this verse yet, so this is a plain card.", .zhHans: "这节经文暂无配图，这是一张简洁卡片。", .ms: "Belum ada gambar untuk ayat ini, jadi ini kad biasa.", .ta: "இந்த வசனத்திற்கு இன்னும் படம் இல்லை, எனவே இது ஒரு எளிய அட்டை."]
        case .imageFailed:
            [.en: "Couldn't load a picture, so this is a plain card.", .zhHans: "无法加载配图，这是一张简洁卡片。", .ms: "Gambar tidak dapat dimuatkan, jadi ini kad biasa.", .ta: "படத்தை ஏற்ற முடியவில்லை, எனவே இது ஒரு எளிய அட்டை."]
        case .listening:
            [.en: "Reading %@", .zhHans: "正在朗读 %@", .ms: "Membaca %@", .ta: "%@ வாசிக்கிறது"]
        case .noVoice:
            [.en: "This iPhone has no %@ voice. Add one in Settings > Accessibility > Spoken Content.", .zhHans: "此 iPhone 没有%@语音。可在“设置 > 辅助功能 > 朗读内容”中添加。", .ms: "iPhone ini tiada suara %@. Tambah dalam Tetapan > Kebolehcapaian > Kandungan Dituturkan.", .ta: "இந்த iPhone இல் %@ குரல் இல்லை. அமைப்புகள் > அணுகல்தன்மை > பேசும் உள்ளடக்கம் என்பதில் சேர்க்கவும்."]
        case .phoneOnly:
            [.en: "Saved on this phone only", .zhHans: "仅保存在此手机上", .ms: "Disimpan pada telefon ini sahaja", .ta: "இந்த தொலைபேசியில் மட்டும் சேமிக்கப்பட்டது"]
        }
    }
}
