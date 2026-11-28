import Foundation

// OWNER: Kynaston.
// Demo for "a friend shared a plan in another language": a 3-day plan that exists ONLY in
// Spanish (no English, Chinese, Malay or Tamil). ContentTranslator translates it into the
// reader's language on the fly. Bible passages are references only, so they load from
// YouVersion in the reader's own Bible version as usual.
//
// Not a group plan: finishing a day here doesn't check anyone in.
// Spanish copy written for this demo; a native speaker may want to polish it.

enum SharedPlanData {
    static let sharedBy = "María"

    static let plan = ReadingPlan(
        id: "shared-amados-para-amar-3d",
        canonicalPlanId: "shared-amados-para-amar-3d",
        title: es("Amados para amar"),
        about: es("Tres días en los escritos de Juan sobre el amor de Dios: de dónde viene, cómo echa fuera el miedo y cómo nos enseña a amar a los demás. María lo preparó para su grupo y lo compartió contigo."),
        publisher: PlanPublisher(
            name: sharedBy,
            role: es("Compartido por"),
            website: nil,
            sourcePlanURL: nil,
            attribution: es("Plan escrito por María para su grupo de estudio. Las lecturas bíblicas se muestran en tu propia versión de la Biblia.")
        ),
        languages: ["es"],
        days: [day1, day2, day3]
    )

    private static func es(_ text: String) -> LocalizedText { LocalizedText(["es": text]) }

    private static func prompts(_ day: Int, reflect: String, discuss: String, pray: String) -> [DiscussionPrompt] {
        [
            DiscussionPrompt(id: "s\(day)-r", kind: .reflect, text: es(reflect)),
            DiscussionPrompt(id: "s\(day)-d", kind: .discuss, text: es(discuss)),
            DiscussionPrompt(id: "s\(day)-p", kind: .pray, text: es(pray)),
        ]
    }

    // MARK: Day 1 — 1 John 4:7-12

    static let day1 = ReadingPlanDay(
        day: 1,
        title: es("Dios es amor"),
        devotional: [
            DevotionalSegment(id: "s1-h", kind: .heading, text: es("El amor viene de Dios")),
            DevotionalSegment(id: "s1-p1", kind: .paragraph, text: es("Juan escribe como un pastor anciano que ha visto mucho. Después de toda una vida siguiendo a Jesús, su mensaje cabe en pocas palabras: Dios es amor. No dice solamente que Dios ama, sino que el amor es parte de quién es Él.")),
            DevotionalSegment(id: "s1-p2", kind: .paragraph, text: es("Por eso, cuando amamos a otros, no estamos inventando algo nuevo. Estamos reflejando lo que recibimos primero. Hoy, piensa en una persona a la que te cuesta amar y pídele a Dios que su amor llegue a ella a través de ti.")),
        ],
        scripture: [ScriptureReference(book: "1JN", chapter: 4, verseStart: 7, verseEnd: 12)],
        prompts: prompts(1,
            reflect: "¿Qué frase de la lectura de hoy te llamó más la atención? ¿Por qué?",
            discuss: "¿Cómo has visto el amor de Dios en alguien de tu familia o de tu grupo?",
            pray: "Escribe una oración corta pidiéndole a Dios que te ayude a amar como Él ama.")
    )

    // MARK: Day 2 — 1 John 4:16-19

    static let day2 = ReadingPlanDay(
        day: 2,
        title: es("Él nos amó primero"),
        devotional: [
            DevotionalSegment(id: "s2-h", kind: .heading, text: es("Sin miedo")),
            DevotionalSegment(id: "s2-p1", kind: .paragraph, text: es("En el amor no hay temor. Muchos crecimos pensando que Dios estaba esperando nuestro error para castigarnos. Juan nos muestra otra imagen: un Padre cuyo amor perfecto echa fuera el miedo.")),
            DevotionalSegment(id: "s2-p2", kind: .paragraph, text: es("Nuestro amor por Dios no empieza con nuestro esfuerzo. Amamos porque Él nos amó primero. Si hoy te sientes lejos de Él, recuerda que Él dio el primer paso, y lo sigue dando cada mañana.")),
        ],
        scripture: [ScriptureReference(book: "1JN", chapter: 4, verseStart: 16, verseEnd: 19)],
        prompts: prompts(2,
            reflect: "¿Qué temores te impiden acercarte a Dios con confianza?",
            discuss: "¿Qué cambia en tu vida saber que Dios te amó primero?",
            pray: "Entrégale a Dios un temor concreto y dale gracias por su amor.")
    )

    // MARK: Day 3 — John 15:9-13

    static let day3 = ReadingPlanDay(
        day: 3,
        title: es("Permanezcan en mi amor"),
        devotional: [
            DevotionalSegment(id: "s3-h", kind: .heading, text: es("Quedarse cerca")),
            DevotionalSegment(id: "s3-p1", kind: .paragraph, text: es("Jesús usa una palabra sencilla: permanecer. Como una rama que sigue unida a la vid, nosotros tenemos vida cuando nos quedamos cerca de Él. No se trata de hacer más, sino de estar con Él.")),
            DevotionalSegment(id: "s3-p2", kind: .paragraph, text: es("Y el fruto de permanecer es el amor por los demás. Jesús lo mostró dando su vida por sus amigos. Hoy, busca una manera concreta de servir a alguien de tu grupo, aunque sea pequeña.")),
        ],
        scripture: [ScriptureReference(book: "JHN", chapter: 15, verseStart: 9, verseEnd: 13)],
        prompts: prompts(3,
            reflect: "¿Qué te ayuda a permanecer cerca de Jesús en una semana ocupada?",
            discuss: "¿Cómo podemos, como grupo, amarnos de la manera en que Jesús nos amó?",
            pray: "Pídele a Jesús que te enseñe a permanecer en su amor hoy.")
    )
}
