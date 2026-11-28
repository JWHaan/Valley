import Foundation

/// Names a plan settles for its translations, because a model translating one paragraph can't
/// tell who is meant. In "Amados para amar" (SharedPlanData), "Juan" is the apostle John, so a
/// Chinese reader should see 约翰 (as in their Bible), not 胡安 or "Juan"; "María" is the plan's
/// author, so her name stays as she writes it instead of becoming "Mary".
///
/// Only texts that are literally in a plan listed here are touched: a member called Juan in a
/// group comment is never renamed. ContentTranslator runs this on each new translation and on
/// saved translations as they load, so text translated before this rule (or before the
/// `translate` function learned to localize Bible names) reads right without clearing the cache.
enum PlanNames {
    struct Rule: Sendable {
        /// The name as the plan writes it; the rule applies only to texts that contain it.
        let name: String
        /// Per target language: (what the model writes, what it should read). A Latin-letter
        /// form matches whole words only. A Tamil form is a stem, so case endings carry over
        /// (ஜுவானின் "of Juan" becomes யோவானின்).
        let fixes: [AppLang: [(wrong: String, right: String)]]
    }

    /// The apostle John (Juan in Spanish), as each licensed Bible names him.
    private static let apostleJohn = Rule(name: "Juan", fixes: [
        .en: [("Juan", "John")],
        .zhHans: [("胡安", "约翰"), ("Juan", "约翰")],
        .ms: [("Juan", "Yohanes")],
        .ta: [("ஜுவான", "யோவான"), ("ஜூவான", "யோவான"), ("ஹுவான", "யோவான"), ("Juan", "யோவான்")],
    ])

    /// The plan's author keeps her own spelling. Chinese and Tamil write her name in their own
    /// script (玛丽亚, மரியா), which is right, so only the Latin-script languages are fixed.
    private static let authorMaria = Rule(name: "María", fixes: [
        .en: [("Mary", "María"), ("Maria", "María")],
        .ms: [("Mary", "María"), ("Maria", "María")],
    ])

    private static let rulesByPlan: [(plan: ReadingPlan, rules: [Rule])] = [
        (SharedPlanData.plan, [apostleJohn, authorMaria]),
    ]

    /// Source text -> the rules whose name it contains.
    private static let rulesBySource: [String: [Rule]] = {
        var table: [String: [Rule]] = [:]
        for (plan, rules) in rulesByPlan {
            for text in ContentTranslator.texts(in: plan) {
                guard let source = text.translationSource?.text else { continue }
                let matching = rules.filter { containsWord($0.name, in: source) }
                if !matching.isEmpty { table[source] = matching }
            }
        }
        return table
    }()

    /// `translation` of `source` into `target`, with the plan's names settled. Unchanged for any
    /// text that isn't in a listed plan. Safe to run more than once.
    static func settle(_ translation: String, source: String, target: AppLang) -> String {
        guard let rules = rulesBySource[source] else { return translation }
        var out = translation
        for rule in rules {
            for fix in rule.fixes[target] ?? [] {
                out = replace(fix.wrong, with: fix.right, in: out, target: target)
            }
        }
        return out
    }

    private static func replace(_ wrong: String, with right: String, in text: String, target: AppLang) -> String {
        guard isLatinWord(wrong) else {
            // A stem in another script: compare code units, so a stem ending before a vowel
            // sign or virama still matches inside the letter it belongs to.
            return text.replacingOccurrences(of: wrong, with: right, options: .literal)
        }
        // Chinese has no spaces between words, so drop the ones the model put around the name.
        let space = target == .zhHans ? " ?" : ""
        let pattern = space + "\\b" + NSRegularExpression.escapedPattern(for: wrong) + "\\b" + space
        return text.replacingOccurrences(of: pattern, with: NSRegularExpression.escapedTemplate(for: right),
                                         options: .regularExpression)
    }

    private static func isLatinWord(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy { $0.properties.isAlphabetic && $0.value < 0x0250 }
    }

    private static func containsWord(_ word: String, in text: String) -> Bool {
        let pattern = "\\b" + NSRegularExpression.escapedPattern(for: word) + "\\b"
        return text.range(of: pattern, options: .regularExpression) != nil
    }

    #if DEBUG
    static func selfTest(into check: inout SelfCheck) {
        let about = SharedPlanData.plan.about.translationSource?.text ?? ""
        let day1 = SharedPlanData.plan.days.first?.devotional
            .compactMap(\.text.translationSource?.text).first { $0.hasPrefix("Juan escribe") } ?? ""
        check.expect(!about.isEmpty && !day1.isEmpty, "plan texts found")

        check.expectEqual(settle("胡安写道:神就是爱。", source: day1, target: .zhHans), "约翰写道:神就是爱。", "zh 胡安")
        check.expectEqual(settle("关于 Juan 的著作", source: about, target: .zhHans), "关于约翰的著作", "zh Latin Juan")
        check.expectEqual(settle("ஜுவான் எழுதுகிறார்", source: day1, target: .ta), "யோவான் எழுதுகிறார்", "ta ஜுவான்")
        check.expectEqual(settle("ஜுவானின் எழுத்துகள்", source: about, target: .ta), "யோவானின் எழுத்துகள்", "ta case ending")
        check.expectEqual(settle("Juan writes like an old pastor.", source: day1, target: .en),
                          "John writes like an old pastor.", "en Juan")
        check.expectEqual(settle("Juan menulis", source: day1, target: .ms), "Yohanes menulis", "ms Juan")
        check.expectEqual(settle("Mary prepared it for her group.", source: about, target: .en),
                          "María prepared it for her group.", "en author name")
        check.expectEqual(settle("Juanita and Juan's", source: about, target: .en), "Juanita and John's", "whole words only")
        let once = settle("胡安写道", source: day1, target: .zhHans)
        check.expectEqual(settle(once, source: day1, target: .zhHans), once, "idempotent")
        // Not a plan text: a comment about a member called Juan is left alone.
        check.expectEqual(settle("胡安今天生病了", source: "Oren por Juan, está enfermo.", target: .zhHans),
                          "胡安今天生病了", "comment untouched")
        // María isn't in day 1, so "Mary" there (if the model wrote it) is not the author.
        check.expectEqual(settle("Mary", source: day1, target: .en), "Mary", "author rule needs María in the source")
    }
    #endif
}
