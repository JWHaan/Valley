import Foundation
import NaturalLanguage

// OWNER: Kynaston (Lane D).
// Calls the Supabase Edge Function `translate` (see supabase/functions/translate).
// The LLM key lives only in the Edge Function's secrets — never in the app.

enum TranslationService {
    /// Translates `text` into every language in `targetLangs` except `sourceLang`.
    /// Returns `[langCode: translatedText]`, `[:]` when there is nothing to translate (or no
    /// translator, offline), and `nil` when the call failed, so the caller can post the comment
    /// untranslated now and try again later. Never throws.
    static func translate(
        _ text: String,
        from sourceLang: AppLang,
        to targetLangs: some Sequence<AppLang>,
        backend: any GroupBackend = GroupBackends.current
    ) async -> [String: String]? {
        let targets = Array(Set(targetLangs).subtracting([sourceLang])).sorted { $0.rawValue < $1.rawValue }
        guard !targets.isEmpty, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [:] }
        do {
            return try await backend.translate(text: text, sourceLang: sourceLang, targetLangs: targets)
        } catch {
            print("[BridgeWord] translate failed: \(error)")
            return nil
        }
    }

    /// Which of `candidates` the text is written in. With a single candidate (or text too short
    /// to call) it returns `fallback`, so a monolingual reader's posts are always tagged correctly.
    static func detectLanguage(of text: String, among candidates: [AppLang], fallback: AppLang) -> AppLang {
        let unique = Array(Set(candidates))
        guard unique.count > 1 else { return fallback }
        if let byScript = dominantScript(of: text, among: unique) { return byScript }
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = unique.map(\.nlLanguage)
        recognizer.processString(text)
        guard let (best, confidence) = recognizer.languageHypotheses(withMaximum: 1).first,
              confidence >= 0.5,
              let match = unique.first(where: { $0.nlLanguage == best }) else { return fallback }
        return match
    }

    /// Chinese and Tamil have scripts of their own, so count characters rather than trust the
    /// recognizer on short text: "Sarah 说得对" is Chinese with a name in it, but the recognizer
    /// calls it English. Latin-script text (English vs Malay) is left to the recognizer.
    private static func dominantScript(of text: String, among candidates: [AppLang]) -> AppLang? {
        var han = 0, tamil = 0, latin = 0
        for scalar in text.unicodeScalars {
            if scalar.properties.isIdeographic {
                han += 1
            } else if (0x0B80...0x0BFF).contains(scalar.value) {
                tamil += 1
            } else if scalar.properties.isAlphabetic, scalar.value <= 0x024F {
                latin += 1
            }
        }
        // One Han character carries about a word; a Latin letter, a fraction of one.
        if candidates.contains(.zhHans), han > 0, han * 3 >= latin, han >= tamil { return .zhHans }
        if candidates.contains(.ta), tamil > 0, tamil >= latin, tamil >= han { return .ta }
        return nil
    }
}

private extension AppLang {
    /// The recognizer's language for each app language. It has no Malay model: constrained to
    /// [.english, .malay] it calls any Latin text English. Malay is close enough to Indonesian
    /// that the Indonesian model picks it out (and still tells it apart from English).
    var nlLanguage: NLLanguage {
        switch self {
        case .en: .english
        case .zhHans: .simplifiedChinese
        case .ms: .indonesian
        case .ta: .tamil
        }
    }
}
