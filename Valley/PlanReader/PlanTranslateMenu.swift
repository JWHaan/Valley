import SwiftUI

// OWNER: Kynaston.
//
// The language button at the top right of a plan day (replaces the Bilingual pill).
// Tap it and it opens into every language the day can be read in: the plan's own languages
// ("Original") and the app's languages, which are translated on the fly (ContentTranslator).
// Picking one switches the whole day: title, devotional, prompts, and the Bible version where
// there is one. App chrome (buttons, step names) stays in the reader's own language.

struct PlanTranslateMenu: View {
    let plan: ReadingPlan
    /// nil = the reader's own language.
    @Binding var readIn: LanguageTag?
    let uiLang: AppLang

    @Environment(ContentTranslator.self) private var translator

    private var current: LanguageTag { readIn ?? uiLang.rawValue }

    /// Languages the plan was written in that aren't app languages (e.g. Spanish).
    private var otherOriginals: [LanguageTag] {
        plan.languages.filter { tag in !AppLang.allCases.contains { DiscoverSame.lang($0.rawValue, tag) } }
    }

    private func isOriginal(_ tag: LanguageTag) -> Bool {
        plan.languages.contains { DiscoverSame.lang($0, tag) }
    }

    /// Translation still running for the chosen language.
    private var isTranslating: Bool {
        guard let readIn, let app = AppLang(rawValue: readIn),
              let progress = translator.progress(of: plan, to: app) else { return false }
        return !progress.isFinished
    }

    var body: some View {
        Menu {
            Section(PlanTranslateStrings.t(.readIn, uiLang)) {
                ForEach(AppLang.allCases) { lang in
                    option(lang.rawValue, name: lang.displayName)
                }
                ForEach(otherOriginals, id: \.self) { tag in
                    option(tag, name: ContentTranslator.displayName(of: tag, in: uiLang))
                }
            }
        } label: {
            HStack(spacing: 6) {
                if isTranslating {
                    ProgressView().controlSize(.mini)
                } else {
                    Image(systemName: "translate")
                }
                Text(name(of: current))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
            }
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            // Picked language: an ink capsule with a background-coloured label, so it stays legible
            // in dark mode (the app tint is ink, which is white there).
            .foregroundStyle(readIn == nil ? Color.primary : Color(.systemBackground))
            .background {
                if readIn == nil {
                    Capsule().fill(.regularMaterial)
                } else {
                    Capsule().fill(ValleyTheme.ink)
                }
            }
            .shadow(color: .black.opacity(0.1), radius: 8, y: 3)
        }
        .accessibilityLabel(PlanTranslateStrings.t(.readIn, uiLang) + ", " + name(of: current))
    }

    private func option(_ tag: LanguageTag, name: String) -> some View {
        Button {
            withValleyAnimation(ValleyMotion.quick) {
                readIn = DiscoverSame.lang(tag, uiLang.rawValue) ? nil : tag
            }
        } label: {
            let subtitle = isOriginal(tag) ? PlanTranslateStrings.t(.original, uiLang)
                                           : PlanTranslateStrings.t(.translated, uiLang)
            if DiscoverSame.lang(tag, current) {
                Label { Text(name); Text(subtitle) } icon: { Image(systemName: "checkmark") }
            } else {
                Text(name)
                Text(subtitle)
            }
        }
    }

    private func name(of tag: LanguageTag) -> String {
        AppLang(rawValue: tag)?.displayName ?? ContentTranslator.displayName(of: tag, in: uiLang)
    }

    // MARK: - Showing a day in another language

    /// `day` with every text in `tag` filed under the reader's own language, so the step views
    /// (which read `text(uiLang)`) show it without changing the app chrome. Texts not ready yet
    /// stay as they were.
    @MainActor
    static func day(_ day: ReadingPlanDay, of plan: ReadingPlan, in tag: LanguageTag,
                    for uiLang: AppLang, translator: ContentTranslator) -> ReadingPlanDay {
        let source: ReadingPlan
        if let app = AppLang(rawValue: tag), !plan.languages.contains(where: { DiscoverSame.lang($0, tag) }) {
            source = translator.localized(plan, to: app)
        } else {
            source = plan
        }
        guard let sourceDay = source.days.first(where: { $0.day == day.day }) else { return day }

        func move(_ text: LocalizedText) -> LocalizedText {
            let base = tag.split(separator: "-").first.map(String.init) ?? tag
            guard let value = text.values[tag]
                    ?? text.values.first(where: { ($0.key.split(separator: "-").first.map(String.init) ?? $0.key) == base })?.value
            else { return text }
            var copy = text
            copy.values[uiLang.rawValue] = value
            return copy
        }
        return ReadingPlanDay(
            day: sourceDay.day,
            title: move(sourceDay.title),
            devotional: sourceDay.devotional.map {
                DevotionalSegment(id: $0.id, kind: $0.kind, text: move($0.text), reference: $0.reference)
            },
            scripture: sourceDay.scripture,
            prompts: sourceDay.prompts.map { DiscussionPrompt(id: $0.id, kind: $0.kind, text: move($0.text)) }
        )
    }
}

/// "zh-Hans" and "zh" count as the same language.
enum DiscoverSame {
    static func lang(_ a: LanguageTag, _ b: LanguageTag) -> Bool {
        func base(_ t: LanguageTag) -> Substring { t.split(separator: "-").first ?? Substring(t) }
        return a == b || base(a) == base(b)
    }
}

enum PlanTranslateStrings {
    enum Key { case readIn, original, translated }

    static func t(_ key: Key, _ lang: AppLang) -> String {
        table(key)[lang] ?? table(key)[.en] ?? ""
    }

    private static func table(_ key: Key) -> [AppLang: String] {
        switch key {
        case .readIn: [.en: "Read this plan in", .zhHans: "用以下语言阅读", .ms: "Baca rancangan ini dalam", .ta: "இந்தத் திட்டத்தை இதில் படி"]
        case .original: [.en: "Original", .zhHans: "原文", .ms: "Asal", .ta: "மூலம்"]
        case .translated: [.en: "Translated", .zhHans: "翻译", .ms: "Terjemahan", .ta: "மொழிபெயர்ப்பு"]
        }
    }
}
