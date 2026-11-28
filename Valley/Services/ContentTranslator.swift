import Foundation
import NaturalLanguage
import Observation
import SwiftUI
import Translation

// OWNER: Kynaston.
//
// Translates content written in ANY language into the reader's chosen language.
//
// The problem it solves: YouVersion plans are published per language. If a friend shares a
// plan that only exists in Spanish, an English reader is stuck reading Spanish. Here, any
// `LocalizedText` that has no version in the reader's language is translated on the fly.
//
// Engines, in order:
//  1. Apple's on-device Translation framework (iOS 18+): free, private, works offline once the
//     language is downloaded. The first time a language pair is needed, iOS shows its own
//     "Download languages?" sheet. Runs through `ContentTranslationHost` (a view modifier),
//     because Apple only hands out a TranslationSession inside a SwiftUI view.
//  2. The Supabase `translate` Edge Function (LLM), through `TranslationService` (the same call
//     Group Talk uses): covers pairs Apple doesn't support (e.g. Tamil) or when the user
//     declines the download.
// If both fail, readers simply see the original text.

@MainActor
@Observable
final class ContentTranslator {

    /// Finished translations. Key: target | source tag | original text.
    private var cache: [String: String] = [:]
    /// Plans currently being translated, keyed "planId|lang", with progress for the banner.
    private(set) var progress: [String: PlanProgress] = [:]

    /// Read by `ContentTranslationHost`; setting or invalidating it runs the on-device engine.
    var sessionConfiguration: TranslationSession.Configuration?

    struct PlanProgress: Equatable {
        var done: Int
        var total: Int
        var failed: Int
        var isFinished: Bool { done + failed >= total }
    }

    @ObservationIgnored private let backend: any GroupBackend
    @ObservationIgnored private var jobs: [OnDeviceJob] = []
    @ObservationIgnored private var isRunningOnDevice = false
    @ObservationIgnored private var availability: [String: LanguageAvailability.Status] = [:]

    init(backend: any GroupBackend = GroupBackends.current) {
        self.backend = backend
    }

    // MARK: - The core function

    /// Translates `texts` (in any language) into `target`.
    ///
    /// - Parameters:
    ///   - source: the language the texts are written in, or `nil` to detect it.
    /// - Returns: one entry per input, in order; `nil` where it couldn't be translated.
    ///   Never throws. Results are cached, so asking again is free.
    func translate(_ texts: [String], from source: Locale.Language? = nil, to target: AppLang) async -> [String?] {
        guard let source = source ?? Self.detectLanguage(texts.joined(separator: "\n")) else {
            return texts.map { _ in nil }
        }
        let sourceTag = source.minimalIdentifier
        if Self.isSameLanguage(source, target) { return texts }

        var results: [String?] = texts.map { cache[key(target, sourceTag, $0)] }
        var missing = results.indices.filter {
            results[$0] == nil && !texts[$0].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        // 1. On-device (Apple Translation).
        if !missing.isEmpty, await onDeviceStatus(from: source, to: target) != .unsupported {
            if let out = await onDevice(missing.map { texts[$0] }, from: source, to: target.translationLanguage) {
                for (i, value) in zip(missing, out) { results[i] = value }
            }
            missing = missing.filter { results[$0] == nil }
        }

        // 2. Server (Edge Function) for whatever is left.
        if !missing.isEmpty {
            let backend = self.backend
            let pending = missing.map { ($0, texts[$0]) }
            await withTaskGroup(of: (Int, String?).self) { group in
                for (index, text) in pending {
                    group.addTask {
                        let out = await TranslationService.translate(text, fromTag: sourceTag, to: [target], backend: backend)
                        return (index, out?[target.rawValue])
                    }
                }
                for await (index, value) in group { results[index] = value }
            }
        }

        for (i, value) in results.enumerated() where value != nil && value != texts[i] {
            cache[key(target, sourceTag, texts[i])] = value
        }
        return results
    }

    /// Detects the language of any text (Spanish, French, Korean, …). `nil` if it can't tell.
    nonisolated static func detectLanguage(_ text: String) -> Locale.Language? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let language = recognizer.dominantLanguage, language != .undetermined else { return nil }
        return Locale.Language(identifier: language.rawValue)
    }

    /// "Spanish" / "西班牙语" / "Sepanyol": a language's name, written in the reader's language.
    nonisolated static func displayName(of tag: LanguageTag, in reader: AppLang) -> String {
        Locale(identifier: reader.rawValue).localizedString(forIdentifier: tag)
            ?? Locale(identifier: tag).localizedString(forIdentifier: tag)
            ?? tag
    }

    // MARK: - LocalizedText

    /// The text in `lang`: authored if it exists, else a finished translation, else the original.
    func text(_ text: LocalizedText, in lang: AppLang) -> String {
        if let authored = text.authored(lang) { return authored }
        guard let source = text.translationSource else { return "" }
        return cache[key(lang, source.tag, source.text)] ?? source.text
    }

    // MARK: - Whole plans

    /// The language a plan needs translating from to reach `lang`, or `nil` if it was written
    /// in `lang` already (then the app shows no translation UI at all).
    func sourceLanguage(of plan: ReadingPlan, for lang: AppLang) -> LanguageTag? {
        Self.texts(in: plan).first { $0.authored(lang) == nil }?.translationSource?.tag
    }

    func progress(of plan: ReadingPlan, to lang: AppLang) -> PlanProgress? {
        progress[plan.id + "|" + lang.rawValue]
    }

    /// Translates every piece of text in `plan` that has no `lang` version. Safe to call again:
    /// cached texts are skipped, and a second call while one is running does nothing.
    func prepare(_ plan: ReadingPlan, to lang: AppLang) async {
        let progressKey = plan.id + "|" + lang.rawValue
        if let running = progress[progressKey], !running.isFinished { return }

        // Group what's missing by the language it's written in.
        var bySource: [LanguageTag: [String]] = [:]
        for text in Self.texts(in: plan) where text.authored(lang) == nil {
            guard let source = text.translationSource,
                  cache[key(lang, source.tag, source.text)] == nil,
                  !(bySource[source.tag]?.contains(source.text) ?? false) else { continue }
            bySource[source.tag, default: []].append(source.text)
        }
        let total = bySource.values.reduce(0) { $0 + $1.count }
        guard total > 0 else { return }

        progress[progressKey] = PlanProgress(done: 0, total: total, failed: 0)
        for (tag, texts) in bySource {
            // Translate in small batches so the banner moves and the first days appear quickly.
            for batch in stride(from: 0, to: texts.count, by: 8).map({ Array(texts[$0..<min($0 + 8, texts.count)]) }) {
                let out = await translate(batch, from: Locale.Language(identifier: tag), to: lang)
                let ok = out.compactMap { $0 }.count
                progress[progressKey]?.done += ok
                progress[progressKey]?.failed += batch.count - ok
            }
        }
    }

    /// "Try again" after a failure: forget which engines failed (e.g. a declined download, or the
    /// server being down) and translate whatever is still missing.
    func retry(_ plan: ReadingPlan, to lang: AppLang) async {
        availability.removeAll()
        progress[plan.id + "|" + lang.rawValue] = nil
        await prepare(plan, to: lang)
    }

    /// A copy of `plan` where every text missing `lang` carries its translation (when ready).
    /// Views can use it exactly like an authored plan.
    func localized(_ plan: ReadingPlan, to lang: AppLang) -> ReadingPlan {
        func fill(_ text: LocalizedText) -> LocalizedText {
            guard text.authored(lang) == nil, let source = text.translationSource,
                  let translated = cache[key(lang, source.tag, source.text)] else { return text }
            var copy = text
            copy.values[lang.rawValue] = translated
            return copy
        }
        return ReadingPlan(
            id: plan.id,
            canonicalPlanId: plan.canonicalPlanId,
            title: fill(plan.title),
            about: fill(plan.about),
            publisher: PlanPublisher(
                name: plan.publisher.name,
                role: fill(plan.publisher.role),
                website: plan.publisher.website,
                sourcePlanURL: plan.publisher.sourcePlanURL,
                attribution: plan.publisher.attribution.map(fill)
            ),
            languages: plan.languages,
            days: plan.days.map { day in
                ReadingPlanDay(
                    day: day.day,
                    title: fill(day.title),
                    devotional: day.devotional.map {
                        DevotionalSegment(id: $0.id, kind: $0.kind, text: fill($0.text), reference: $0.reference)
                    },
                    scripture: day.scripture,
                    prompts: day.prompts.map { DiscussionPrompt(id: $0.id, kind: $0.kind, text: fill($0.text)) }
                )
            }
        )
    }

    /// Every human-readable string in a plan, in reading order.
    nonisolated static func texts(in plan: ReadingPlan) -> [LocalizedText] {
        var texts = [plan.title, plan.about, plan.publisher.role]
        if let attribution = plan.publisher.attribution { texts.append(attribution) }
        for day in plan.days {
            texts.append(day.title)
            texts += day.devotional.map(\.text)
            texts += day.prompts.map(\.text)
        }
        return texts.filter { !$0.values.isEmpty }
    }

    // MARK: - On-device engine (driven by ContentTranslationHost)

    private func onDeviceStatus(from source: Locale.Language, to target: AppLang) async -> LanguageAvailability.Status {
        let pair = Self.pairKey(source, target.translationLanguage)
        if let known = availability[pair] { return known }
        let status = await LanguageAvailability().status(from: source, to: target.translationLanguage)
        availability[pair] = status
        return status
    }

    private func onDevice(_ texts: [String], from source: Locale.Language, to target: Locale.Language) async -> [String?]? {
        await withCheckedContinuation { continuation in
            let job = OnDeviceJob(source: source, target: target, texts: texts, continuation: continuation)
            jobs.append(job)
            schedule()
            // If no host is on screen, or the download sheet is left open, fall back to the server.
            Task { [weak self, weak job] in
                try? await Task.sleep(for: .seconds(60))
                guard let self, let job, !job.isFinished else { return }
                self.jobs.removeAll { $0 === job }
                job.finish(nil)
            }
        }
    }

    /// Points the host at the next job's language pair (or re-runs it for the same pair).
    private func schedule() {
        guard !isRunningOnDevice, let next = jobs.first else { return }
        if let current = sessionConfiguration, current.source == next.source, current.target == next.target {
            sessionConfiguration?.invalidate()
        } else {
            sessionConfiguration = TranslationSession.Configuration(source: next.source, target: next.target)
        }
    }

    /// Called by the host with a session for `sessionConfiguration`'s language pair.
    func run(_ session: TranslationSession) async {
        guard let config = sessionConfiguration else { return }
        isRunningOnDevice = true
        defer {
            isRunningOnDevice = false
            schedule()
        }
        while let index = jobs.firstIndex(where: { $0.source == config.source && $0.target == config.target }) {
            let job = jobs.remove(at: index)
            let requests = job.texts.enumerated().map {
                TranslationSession.Request(sourceText: $0.element, clientIdentifier: String($0.offset))
            }
            do {
                let responses = try await session.translations(from: requests)
                var out = [String?](repeating: nil, count: job.texts.count)
                for response in responses {
                    if let id = response.clientIdentifier, let i = Int(id), out.indices.contains(i) {
                        out[i] = response.targetText
                    }
                }
                job.finish(out)
            } catch {
                print("[BridgeWord] on-device translation failed: \(error)")
                job.finish(nil)
                // The same pair will fail the same way (e.g. download declined): let the server try.
                for other in jobs where other.source == config.source && other.target == config.target {
                    other.finish(nil)
                }
                jobs.removeAll { $0.source == config.source && $0.target == config.target }
                if let source = config.source, let target = config.target {
                    availability[Self.pairKey(source, target)] = .unsupported
                }
                return
            }
        }
    }

    // MARK: - Helpers

    /// "zh-Hans" and "zh" (or "es-ES" and "es") name the same source, so normalise the tag.
    private func key(_ target: AppLang, _ sourceTag: String, _ text: String) -> String {
        target.rawValue + "|" + Locale.Language(identifier: sourceTag).minimalIdentifier + "|" + text
    }

    nonisolated private static func pairKey(_ source: Locale.Language, _ target: Locale.Language) -> String {
        source.minimalIdentifier + ">" + target.minimalIdentifier
    }

    nonisolated private static func isSameLanguage(_ source: Locale.Language, _ target: AppLang) -> Bool {
        let t = target.translationLanguage
        guard source.languageCode == t.languageCode else { return false }
        // Chinese: Traditional vs Simplified are different scripts, so still translate.
        if source.languageCode == .chinese, let script = source.script { return script == t.script }
        return true
    }
}

@MainActor
private final class OnDeviceJob {
    let source: Locale.Language
    let target: Locale.Language
    let texts: [String]
    private var continuation: CheckedContinuation<[String?]?, Never>?

    init(source: Locale.Language, target: Locale.Language, texts: [String],
         continuation: CheckedContinuation<[String?]?, Never>) {
        self.source = source
        self.target = target
        self.texts = texts
        self.continuation = continuation
    }

    var isFinished: Bool { continuation == nil }

    func finish(_ result: [String?]?) {
        continuation?.resume(returning: result)
        continuation = nil
    }
}

// MARK: - Host

/// Gives the translator an on-device TranslationSession. Attach once, near the app root.
struct ContentTranslationHost: ViewModifier {
    @Environment(ContentTranslator.self) private var translator

    func body(content: Content) -> some View {
        content.translationTask(translator.sessionConfiguration) { session in
            await translator.run(session)
        }
    }
}

extension View {
    func contentTranslationHost() -> some View { modifier(ContentTranslationHost()) }
}

// MARK: - LocalizedText helpers

extension LocalizedText {
    /// Text written for `lang` (same language, any region/script variant), or `nil` when the
    /// reader would otherwise get another language's fallback.
    func authored(_ lang: AppLang) -> String? {
        if let exact = values[lang.rawValue] { return exact }
        let base = lang.rawValue.split(separator: "-").first.map(String.init) ?? lang.rawValue
        return values.first { ($0.key.split(separator: "-").first.map(String.init) ?? $0.key) == base }?.value
    }

    /// What to translate from: English if the plan has it (best machine-translation quality),
    /// otherwise the first authored language.
    var translationSource: (tag: LanguageTag, text: String)? {
        if let english = values["en"] { return ("en", english) }
        guard let tag = values.keys.sorted().first, let text = values[tag] else { return nil }
        return (tag, text)
    }
}

extension AppLang {
    /// The language as Apple Translation identifies it.
    var translationLanguage: Locale.Language { Locale.Language(identifier: rawValue) }
}
