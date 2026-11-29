import SwiftUI
import YouVersionPlatform

// OWNER: Kynaston.
//
// The plan library behind the Discover tab. YouVersion's Platform API has no reading-plans
// endpoint (only Bibles, highlights, images and search), so the library is our own data.
//
// Like the real YouVersion app, plans are published per language: some exist in several
// languages, some in only one. The Discover filter lets anyone browse plans in any language,
// and opening a plan that isn't in your language translates it (TranslatedPlanView).
//
// The four short plans below are each written in ONE language only, so the filter has something
// to show. Copy was written for this demo; native speakers should review the Chinese, Malay
// and Tamil.

struct LibraryPlan: Identifiable {
    let plan: ReadingPlan
    /// SF Symbol + two colours for the cover art (YouVersion-style image cards).
    let symbol: String
    let colors: [Color]
    var isFeatured = false

    var id: String { plan.id }
    /// Languages this plan was written in (BCP-47 tags), in the plan's own order.
    var languages: [LanguageTag] { plan.languages }
}

enum PlanLibrary {
    static let all: [LibraryPlan] = groupPlans + [
        LibraryPlan(plan: SharedPlanData.plan, symbol: "heart.circle", colors: [Color(hex: "F28B82"), Color(hex: "C2185B")]),
        LibraryPlan(plan: restForTheWeary, symbol: "leaf", colors: [Color(hex: "81C784"), Color(hex: "2E7D32")]),
        LibraryPlan(plan: meetingGodInPrayer, symbol: "hands.sparkles", colors: [Color(hex: "FFB74D"), Color(hex: "E65100")]),
        LibraryPlan(plan: faithfulLove, symbol: "sunrise", colors: [Color(hex: "64B5F6"), Color(hex: "1565C0")]),
        LibraryPlan(plan: lightOfHope, symbol: "sun.max", colors: [Color(hex: "BA68C8"), Color(hex: "6A1B9A")]),
    ]

    /// The group plans (every app language), featured at the top.
    private static var groupPlans: [LibraryPlan] {
        ReadingPlanLibrary.all.map { plan in
            let isNewName = plan.id == SeedPlanData.canonicalPlanId
            return LibraryPlan(
                plan: plan,
                symbol: isNewName ? "person.crop.circle.badge.checkmark" : "figure.and.child.holdinghands",
                colors: isNewName ? [Color(hex: "4DB6AC"), Color(hex: "00695C")] : [Color(hex: "7986CB"), Color(hex: "283593")],
                isFeatured: true
            )
        }
    }

    // MARK: - Helpers

    private static func text(_ tag: LanguageTag, _ value: String) -> LocalizedText { LocalizedText([tag: value]) }

    private static func plan(
        id: String, lang: LanguageTag, title: String, about: String, role: String,
        days: [(title: String, ref: ScriptureReference, body: String, reflect: String, pray: String)]
    ) -> ReadingPlan {
        ReadingPlan(
            id: id,
            canonicalPlanId: id,
            title: text(lang, title),
            about: text(lang, about),
            publisher: PlanPublisher(name: "BridgeWord", role: text(lang, role), website: nil, sourcePlanURL: nil, attribution: nil),
            languages: [lang],
            days: days.enumerated().map { index, day in
                let n = index + 1
                return ReadingPlanDay(
                    day: n,
                    title: text(lang, day.title),
                    devotional: [DevotionalSegment(id: "\(id)-d\(n)-p1", kind: .paragraph, text: text(lang, day.body))],
                    scripture: [day.ref],
                    prompts: [
                        DiscussionPrompt(id: "\(id)-d\(n)-r", kind: .reflect, text: text(lang, day.reflect)),
                        DiscussionPrompt(id: "\(id)-d\(n)-p", kind: .pray, text: text(lang, day.pray)),
                    ]
                )
            }
        )
    }

    // MARK: - English only

    static let restForTheWeary = plan(
        id: "rest-for-the-weary-3d", lang: "en",
        title: "Rest for the Weary",
        about: "Three days on the rest Jesus offers to tired people: not first a holiday or a place, but a Person.",
        role: "Plan by",
        days: [
            ("Come to Me", ScriptureReference(book: "MAT", chapter: 11, verseStart: 28, verseEnd: 30),
             "Jesus does not wait for us to have it all together. He invites the tired and the burdened to come as they are. Rest is not first a place or a holiday; it is a Person. Today, name one weight you are carrying and hand it to Him in prayer.",
             "What weight are you carrying into today?",
             "Tell Jesus about it in one honest sentence."),
            ("He Restores My Soul", ScriptureReference(book: "PSA", chapter: 23, verseStart: 1, verseEnd: 3),
             "The shepherd makes the sheep lie down in green pastures. Sometimes rest is something God leads us into before we know we need it. Where might He be inviting you to slow down this week?",
             "Where is God inviting you to slow down?",
             "Thank Him for one green pasture in your week."),
            ("New Strength", ScriptureReference(book: "ISA", chapter: 40, verseStart: 28, verseEnd: 31),
             "God never grows tired or weary, and He gives strength to the weak. Waiting on the Lord is not doing nothing; it is trusting Him to renew us. Ask Him today for strength for the one task in front of you.",
             "What would it look like to wait on the Lord today?",
             "Ask for strength for the next task in front of you."),
        ]
    )

    // MARK: - Simplified Chinese only

    static let meetingGodInPrayer = plan(
        id: "meeting-god-in-prayer-3d", lang: "zh-Hans",
        title: "在祷告中与神相遇",
        about: "用三天学习祷告：进入内室、交托忧虑、不住地祷告。祷告不是表演，而是与天父真实的相交。",
        role: "计划来自",
        days: [
            ("进入内室", ScriptureReference(book: "MAT", chapter: 6, verseStart: 6, verseEnd: 6),
             "耶稣教导我们进入内室，关上门，向暗中的父祷告。祷告不是表演，而是与天父真实的相交。今天，找一个安静的角落，花五分钟单单与神说话。",
             "什么事常常让你没有时间安静祷告？",
             "用五分钟，单单向天父说话。"),
            ("将忧虑交托", ScriptureReference(book: "PHP", chapter: 4, verseStart: 6, verseEnd: 7),
             "保罗说，应当一无挂虑，只要凡事借着祷告、祈求和感谢，将所要的告诉神。神所赐出人意外的平安，必在基督耶稣里保守我们的心怀意念。把今天最让你担心的事，具体地交给祂。",
             "今天最让你担心的是什么？",
             "把这件事具体地交托给神，并为祂的平安感谢祂。"),
            ("不住地祷告", ScriptureReference(book: "1TH", chapter: 5, verseStart: 16, verseEnd: 18),
             "常常喜乐，不住地祷告，凡事谢恩。祷告可以成为一整天的呼吸，而不只是早晚的功课。今天试着在每件小事中，都向神说一句感谢。",
             "今天有哪三件小事值得感谢？",
             "在每一件小事上，向神说一句感谢。"),
        ]
    )

    // MARK: - Malay only

    static let faithfulLove = plan(
        id: "kasih-yang-setia-3d", lang: "ms",
        title: "Kasih Yang Setia",
        about: "Tiga hari tentang kasih setia Tuhan: baru setiap pagi, tidak dapat dipisahkan daripada kita, dan menjadi kasih yang kita kongsikan.",
        role: "Rancangan oleh",
        days: [
            ("Baru Setiap Pagi", ScriptureReference(book: "LAM", chapter: 3, verseStart: 22, verseEnd: 23),
             "Kasih setia Tuhan tidak berkesudahan; rahmat-Nya selalu baru setiap pagi. Walaupun semalam penuh dengan kegagalan, hari ini Tuhan memberi permulaan yang baru. Mulakan pagi ini dengan bersyukur atas kesetiaan-Nya.",
             "Apakah permulaan baru yang kamu perlukan hari ini?",
             "Bersyukurlah kepada Tuhan atas satu tanda kesetiaan-Nya."),
            ("Tiada Yang Dapat Memisahkan", ScriptureReference(book: "ROM", chapter: 8, verseStart: 38, verseEnd: 39),
             "Paulus yakin bahawa tiada apa pun yang dapat memisahkan kita daripada kasih Tuhan dalam Kristus Yesus: bukan kesusahan, bukan ketakutan, bukan masa depan. Apakah yang membuat kamu ragu tentang kasih-Nya? Bawalah keraguan itu kepada-Nya hari ini.",
             "Apakah yang membuat kamu ragu tentang kasih Tuhan?",
             "Bawalah keraguan itu kepada Tuhan dengan jujur."),
            ("Kita Mengasihi Kerana Dia", ScriptureReference(book: "1JN", chapter: 4, verseStart: 19, verseEnd: 19),
             "Kita mengasihi kerana Tuhan terlebih dahulu mengasihi kita. Kasih yang kita terima menjadi kasih yang kita kongsikan. Fikirkan seorang yang boleh kamu tunjukkan kasih Tuhan hari ini, dengan perbuatan kecil.",
             "Siapakah yang boleh kamu kasihi dengan perbuatan kecil hari ini?",
             "Doakan orang itu dengan menyebut namanya."),
        ]
    )

    // MARK: - Tamil only

    static let lightOfHope = plan(
        id: "light-of-hope-3d", lang: "ta",
        title: "நம்பிக்கையின் ஒளி",
        about: "இருளான நாட்களில் தேவனுடைய ஒளியையும் நம்பிக்கையையும் பற்றிய மூன்று நாட்கள்.",
        role: "திட்டம்",
        days: [
            ("கர்த்தர் என் வெளிச்சம்", ScriptureReference(book: "PSA", chapter: 27, verseStart: 1, verseEnd: 1),
             "கர்த்தர் என் வெளிச்சமும் என் இரட்சிப்புமானவர்; யாருக்குப் பயப்படுவேன்? இருளான நாட்களிலும் அவர் நம்மோடு இருக்கிறார். இன்று உங்களைப் பயமுறுத்தும் ஒன்றை அவருடைய வெளிச்சத்தில் கொண்டு வாருங்கள்.",
             "இன்று உங்களைப் பயமுறுத்துவது எது?",
             "அந்தப் பயத்தை கர்த்தரிடம் ஒப்புக்கொடுங்கள்."),
            ("உலகத்தின் ஒளி", ScriptureReference(book: "JHN", chapter: 8, verseStart: 12, verseEnd: 12),
             "நானே உலகத்துக்கு ஒளி என்று இயேசு சொன்னார். அவரைப் பின்பற்றுகிறவன் இருளில் நடக்கமாட்டான். இன்று உங்கள் முடிவுகளில் அவருடைய வழிநடத்துதலைக் கேளுங்கள்.",
             "எந்த முடிவில் உங்களுக்கு அவருடைய வழிநடத்துதல் தேவை?",
             "இயேசுவின் ஒளியில் நடக்க உதவும்படி ஜெபியுங்கள்."),
            ("நம்பிக்கையின் தேவன்", ScriptureReference(book: "ROM", chapter: 15, verseStart: 13, verseEnd: 13),
             "நம்பிக்கையின் தேவன் சகல சந்தோஷத்தினாலும் சமாதானத்தினாலும் உங்களை நிரப்புவாராக. நம்பிக்கை நம்மிலிருந்து அல்ல, அவரிடமிருந்து வருகிறது. இன்று யாருக்காவது நம்பிக்கையான ஒரு வார்த்தையைப் பகிருங்கள்.",
             "இன்று யாருக்கு நம்பிக்கையான வார்த்தை தேவை?",
             "அவர்களுக்காக நம்பிக்கையின் தேவனிடம் ஜெபியுங்கள்."),
        ]
    )
}
