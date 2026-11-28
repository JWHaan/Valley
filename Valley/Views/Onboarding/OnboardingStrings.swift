// ms/ta: UNREVIEWED machine-drafted, needs a native reader
import Foundation

// Onboarding strings (PLAN 2.7, W1-6). Before a reading language is chosen the screen uses the
// device language when it is one of ours (else English); after that, the chosen primary.

enum OnboardingStrings {
    enum Key {
        case heading, readIn, prayIn, optionalHeart, continueButton, justOne
        case readInFooter, keepSimple, chooseReading, choosePraying
    }

    static func t(_ key: Key, _ lang: AppLang, _ args: CVarArg...) -> String {
        let format = table(key)[lang] ?? table(key)[.en] ?? ""
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .heading:
            [.en: "Which languages do you live in?", .zhHans: "你生活中使用哪些语言？",
             .ms: "Bahasa apakah yang anda gunakan setiap hari?", .ta: "நீங்கள் எந்த மொழிகளில் வாழ்கிறீர்கள்?"]
        case .readIn:
            [.en: "I read the Bible in", .zhHans: "我用这种语言读圣经",
             .ms: "Saya membaca Alkitab dalam", .ta: "நான் வேதாகமத்தை வாசிக்கும் மொழி"]
        case .prayIn:
            [.en: "I also pray in", .zhHans: "我也用这种语言祷告",
             .ms: "Saya juga berdoa dalam", .ta: "நான் ஜெபிக்கும் மற்றொரு மொழி"]
        case .optionalHeart:
            [.en: "Optional. Tap any verse to see it in this language too.",
             .zhHans: "可选。点按任何经文，也能用这种语言阅读。",
             .ms: "Pilihan. Ketik mana-mana ayat untuk melihatnya dalam bahasa ini juga.",
             .ta: "விருப்பத்தேர்வு. எந்த வசனத்தையும் தட்டி இந்த மொழியிலும் பார்க்கலாம்."]
        case .continueButton:
            [.en: "Continue", .zhHans: "继续", .ms: "Teruskan", .ta: "தொடர்"]
        case .justOne:
            [.en: "Just one language", .zhHans: "只用一种语言", .ms: "Satu bahasa sahaja", .ta: "ஒரே ஒரு மொழி"]
        case .readInFooter:
            [.en: "Plans, devotionals and your group's comments will appear in this language.",
             .zhHans: "读经计划、灵修内容和小组的留言都会以这种语言显示。",
             .ms: "Pelan, renungan harian dan komen kumpulan anda akan dipaparkan dalam bahasa ini.",
             .ta: "திட்டங்கள், தியானங்கள் மற்றும் உங்கள் குழுவின் கருத்துகள் இந்த மொழியில் தோன்றும்."]
        case .keepSimple:
            [.en: "Keep the app simple", .zhHans: "让应用保持简洁",
             .ms: "Kekalkan aplikasi ringkas", .ta: "செயலியை எளிமையாக வைத்திருங்கள்"]
        case .chooseReading:
            [.en: "Choose the language you read the Bible in.", .zhHans: "请选择你读圣经用的语言。",
             .ms: "Pilih bahasa yang anda gunakan untuk membaca Alkitab.",
             .ta: "நீங்கள் வேதாகமம் வாசிக்கும் மொழியைத் தேர்ந்தெடுங்கள்."]
        case .choosePraying:
            [.en: "Choose a second language, or Just one language.", .zhHans: "请选择第二种语言，或选“只用一种语言”。",
             .ms: "Pilih bahasa kedua, atau Satu bahasa sahaja.",
             .ta: "இரண்டாவது மொழியைத் தேர்ந்தெடுங்கள், அல்லது ஒரே ஒரு மொழி."]
        }
    }
}
