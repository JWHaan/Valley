import Foundation

/// Builds a `ReadingPlan` for every group plan in `PlanCatalog`.
///
/// - Days with rich, hand-authored content (multi-paragraph devotional, quotes, prompts) come
///   from bundled JSON (`meet-jesus-days-1-3.json`).
/// - Every other day is adapted from the plan's `CanonicalPlan` (one devotional paragraph, the
///   day's passages, and the default Talk It Over prompts), so all days are readable now and
///   richer content can be dropped in day by day without code changes.
enum ReadingPlanLibrary {
    static let all: [ReadingPlan] = PlanCatalog.all.map(build)

    static func readingPlan(for canonicalPlanId: String) -> ReadingPlan? {
        all.first { $0.canonicalPlanId == canonicalPlanId }
    }

    // MARK: Build

    private static func build(_ plan: CanonicalPlan) -> ReadingPlan {
        let rich = richDays(for: plan.id)
        let days = plan.days.map { day in rich[day.day] ?? adapt(day) }
        return ReadingPlan(
            id: plan.id,
            canonicalPlanId: plan.id,
            title: LocalizedText(Dictionary(uniqueKeysWithValues: plan.titles.map { ($0.key.rawValue, $0.value) })),
            about: about[plan.id] ?? LocalizedText(["en": ""]),
            publisher: publisher(for: plan),
            languages: AppLang.allCases.map(\.rawValue),
            days: days
        )
    }

    private static func adapt(_ day: PlanDay) -> ReadingPlanDay {
        var title: [LanguageTag: String] = [:]
        var body: [LanguageTag: String] = [:]
        for (lang, variant) in day.variants {
            title[lang.rawValue] = variant.title
            body[lang.rawValue] = variant.devotional
        }
        return ReadingPlanDay(
            day: day.day,
            title: LocalizedText(title),
            devotional: [DevotionalSegment(id: "d\(day.day)-p1", kind: .paragraph, text: LocalizedText(body))],
            scripture: ([day.passage] + day.alsoRead).map(ScriptureReference.init),
            prompts: defaultPrompts(day: day.day)
        )
    }

    private static func richDays(for planId: String) -> [Int: ReadingPlanDay] {
        guard planId == MeetJesusPlanData.canonicalPlanId,
              let url = Bundle.main.url(forResource: "meet-jesus-days-1-3", withExtension: "json")
        else { return [:] }
        struct File: Decodable { let days: [ReadingPlanDay] }
        do {
            let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
            return Dictionary(uniqueKeysWithValues: file.days.map { ($0.day, $0) })
        } catch {
            assertionFailure("meet-jesus-days-1-3.json failed to decode: \(error)")
            return [:]
        }
    }

    // MARK: Metadata

    private static func publisher(for plan: CanonicalPlan) -> PlanPublisher {
        guard let source = plan.source else {
            return PlanPublisher(
                name: "BridgeWord",
                role: LocalizedText(["en": "Plan by", "zh-Hans": "计划来自", "ms": "Rancangan oleh", "ta": "திட்டம்"]),
                website: nil, sourcePlanURL: nil, attribution: nil
            )
        }
        return PlanPublisher(
            name: source.publisher,
            role: LocalizedText(["en": "Plan outline by", "zh-Hans": "计划大纲来自", "ms": "Rangka rancangan oleh", "ta": "திட்ட வரைவு"]),
            website: source.publisherURL,
            sourcePlanURL: source.youVersionURL,
            attribution: LocalizedText([
                "en": "Day titles and readings follow “\(plan.title(for: .en))” by \(source.publisher) on YouVersion. Devotionals and questions are written by BridgeWord.",
                "zh-Hans": "每日标题与经文依照 \(source.publisher) 在 YouVersion 上的《\(plan.title(for: .en))》。默想与讨论问题由 BridgeWord 撰写。",
                "ms": "Tajuk harian dan bacaan mengikut “\(plan.title(for: .en))” oleh \(source.publisher) di YouVersion. Renungan dan soalan ditulis oleh BridgeWord.",
                "ta": "தினசரி தலைப்புகளும் வேதப்பகுதிகளும் YouVersion-இல் உள்ள \(source.publisher) வழங்கிய “\(plan.title(for: .en))” திட்டத்தைப் பின்பற்றுகின்றன. சிந்தனைகளும் கேள்விகளும் BridgeWord எழுதியவை.",
            ])
        )
    }

    private static let about: [String: LocalizedText] = [
        MeetJesusPlanData.canonicalPlanId: LocalizedText([
            "en": "Thirty days with the Jesus of the Gospels: how He welcomes, heals, weeps, answers hard questions and calls people to follow Him. Read together with your group, each of you in your own language.",
            "zh-Hans": "用三十天认识福音书中的耶稣：祂怎样接纳人、医治人、与人同哭、回应难题，并呼召人跟从祂。与你的小组一起读，每个人都用自己的语言。",
            "ms": "Tiga puluh hari bersama Yesus dalam Injil: bagaimana Dia menyambut, menyembuhkan, menangis, menjawab soalan sukar dan memanggil orang untuk mengikut-Nya. Bacalah bersama kumpulanmu, masing-masing dalam bahasa sendiri.",
            "ta": "சுவிசேஷங்களின் இயேசுவோடு முப்பது நாட்கள்: அவர் எப்படி வரவேற்கிறார், குணமாக்குகிறார், கண்ணீர்விடுகிறார், கடினமான கேள்விகளுக்குப் பதில் சொல்கிறார், தம்மைப் பின்பற்ற அழைக்கிறார். உங்கள் குழுவோடு சேர்ந்து, ஒவ்வொருவரும் தங்கள் சொந்த மொழியில் வாசியுங்கள்.",
        ]),
        SeedPlanData.canonicalPlanId: LocalizedText([
            "en": "Seven days on who God says you are: called, made new, known by name, part of His family.",
            "zh-Hans": "用七天默想神说你是谁：蒙召的、新造的、被按名呼召的、属于祂家的人。",
            "ms": "Tujuh hari tentang siapa kamu menurut Tuhan: dipanggil, diperbaharui, dikenali dengan nama, sebahagian daripada keluarga-Nya.",
            "ta": "தேவன் உங்களை யார் என்று சொல்கிறார் என்பதைப் பற்றிய ஏழு நாட்கள்: அழைக்கப்பட்டவர், புதிதாக்கப்பட்டவர், பெயர் சொல்லி அறியப்பட்டவர், அவருடைய குடும்பத்தின் அங்கம்.",
        ]),
    ]

    private static func defaultPrompts(day: Int) -> [DiscussionPrompt] {
        [
            DiscussionPrompt(id: "d\(day)-r", kind: .reflect, text: LocalizedText([
                "en": "What word or phrase stood out to you in today's reading? Why?",
                "zh-Hans": "今天的经文中，哪个字词或句子特别触动你？为什么？",
                "ms": "Perkataan atau frasa apakah yang paling menonjol bagimu dalam bacaan hari ini? Mengapa?",
                "ta": "இன்றைய வாசிப்பில் எந்த வார்த்தை அல்லது சொற்றொடர் உங்கள் கவனத்தை ஈர்த்தது? ஏன்?",
            ])),
            DiscussionPrompt(id: "d\(day)-d", kind: .discuss, text: LocalizedText([
                "en": "What does today's passage show you about what Jesus is like?",
                "zh-Hans": "今天的经文让你看见耶稣是怎样的一位？",
                "ms": "Apakah yang ditunjukkan oleh petikan hari ini tentang siapa Yesus?",
                "ta": "இன்றைய பகுதி இயேசு எப்படிப்பட்டவர் என்பதைப் பற்றி உங்களுக்கு என்ன காட்டுகிறது?",
            ])),
            DiscussionPrompt(id: "d\(day)-p", kind: .pray, text: LocalizedText([
                "en": "Turn today's reading into a one-sentence prayer.",
                "zh-Hans": "把今天的经文化成一句祷告。",
                "ms": "Jadikan bacaan hari ini satu doa ringkas.",
                "ta": "இன்றைய வாசிப்பை ஒரு வாக்கிய ஜெபமாக மாற்றுங்கள்.",
            ])),
        ]
    }
}
