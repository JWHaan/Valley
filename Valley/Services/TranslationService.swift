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
        return await translate(text, fromTag: sourceLang.rawValue, to: targets, backend: backend)
    }

    /// Same contract, but the source can be any BCP-47 language ("es", "ko"…), e.g. a plan shared
    /// in a language the app doesn't otherwise support. The only caller of `backend.translate`.
    static func translate(
        _ text: String,
        fromTag sourceTag: LanguageTag,
        to targetLangs: some Sequence<AppLang>,
        backend: any GroupBackend = GroupBackends.current
    ) async -> [String: String]? {
        let targets = Array(targetLangs)
        guard !targets.isEmpty, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [:] }
        do {
            return try await backend.translate(text: text, sourceTag: sourceTag, targetLangs: targets)
        } catch {
            #if DEBUG
            // DEBUG only: a request error can carry the request's URL.
            print("[BridgeWord] translate failed: \(error)")
            #endif
            return nil
        }
    }

    /// Which of `candidates` the text is written in. Han and Tamil script decide on their own,
    /// whatever the candidates (Sarah, English only, writing "我爱耶稣" is tagged Chinese). Latin
    /// text with a single candidate (or too short to call) returns `fallback`, so a monolingual
    /// reader's posts are still tagged correctly.
    static func detectLanguage(of text: String, among candidates: [AppLang], fallback: AppLang) -> AppLang {
        if let byScript = dominantScript(of: text, among: AppLang.allCases) { return byScript }
        let unique = Array(Set(candidates))
        guard unique.count > 1 else { return fallback }
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = unique.map(\.nlLanguage)
        recognizer.processString(text)
        guard let (best, confidence) = recognizer.languageHypotheses(withMaximum: 1).first,
              confidence >= 0.5,
              let match = unique.first(where: { $0.nlLanguage == best }) else { return fallback }
        return match
    }

    /// The language a stored row is really written in. Rows saved before the tagging fix in
    /// `detectLanguage` can carry the wrong tag (Sarah's "我爱耶稣" saved as English).
    static func writtenLanguage(of text: String, tagged: AppLang) -> AppLang {
        if let byScript = dominantScript(of: text, among: AppLang.allCases) { return byScript }
        guard tagged == .zhHans || tagged == .ta else { return tagged }
        return detectLanguage(of: text, among: [.en, .ms], fallback: .en)
    }

    /// How a group comment or prayer from the server should read for one reader.
    struct IncomingText: Equatable {
        /// The language it is really written in.
        let source: AppLang
        /// Someone else's text, not in the reader's first language.
        let needsTranslation: Bool
        /// The saved server translation into the reader's language, if it can be trusted.
        let stored: String?
    }

    /// One rule for translated group content (Group Talk comments, group prayers):
    ///  1. Your own text is never translated.
    ///  2. A stored server translation counts only when the row's tag matches the detected language.
    ///  3. If a usable stored translation exists when the row first renders, it is shown and the
    ///     phone never translates.
    ///  4. Otherwise the phone translates (ContentTranslator), and once that result is shown it
    ///     stays for the life of the view, even if the author-side repair
    ///     (GroupStore.repairTranslations / LibraryStore.attemptTranslation) later saves one.
    ///     The views keep it per reader language, so after a persona switch it is not reused.
    ///  5. If the stored translation lands while the phone is still translating, the phone result
    ///     is dropped. The views do this after the await: CommentRowView by checking that its task
    ///     (whose id includes whether a stored translation exists) was not cancelled,
    ///     GroupPrayersSection by re-reading the live prayer.
    /// So every reader sees at most one translated text per row, per reader language.
    static func incoming(
        text: String, tagged: AppLang, translations: [String: String], isMine: Bool, reader: AppLang
    ) -> IncomingText {
        let source = writtenLanguage(of: text, tagged: tagged)
        let saved = translations[reader.rawValue]
        let usable = saved.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        return IncomingText(
            source: source,
            needsTranslation: !isMine && source != reader,
            stored: tagged == source ? usable : nil
        )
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
