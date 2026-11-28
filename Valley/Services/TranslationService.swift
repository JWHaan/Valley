import Foundation

// OWNER: Kynaston (Lane D).
// Calls the Supabase Edge Function `translate` (see supabase/functions/translate).
// The LLM key lives only in the Edge Function's secrets — never in the app.

enum TranslationService {
    /// Translates `text` into every language in `targetLangs` except `sourceLang`.
    /// Returns `[langCode: translatedText]`. Never throws: on failure the comment is
    /// simply posted untranslated and readers see the original.
    static func translate(
        _ text: String,
        from sourceLang: AppLang,
        to targetLangs: some Sequence<AppLang>,
        backend: any GroupBackend = GroupBackends.current
    ) async -> [String: String] {
        let targets = Array(Set(targetLangs).subtracting([sourceLang])).sorted { $0.rawValue < $1.rawValue }
        guard !targets.isEmpty, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [:] }
        do {
            return try await backend.translate(text: text, sourceLang: sourceLang, targetLangs: targets)
        } catch {
            print("[BridgeWord] translate failed: \(error)")
            return [:]
        }
    }
}
