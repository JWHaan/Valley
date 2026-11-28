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
//  1. Apple's on-device Translation framework (iOS 18+): free, private, works offline. Used only
//     when the pair's languages are already downloaded (Settings → Apps → Translate), so iOS
//     never stops the reader with its download sheet. Runs through `ContentTranslationHost`
//     (a view modifier), because Apple only hands out a TranslationSession inside a SwiftUI view.
//  2. The Supabase `translate` Edge Function (LLM), through `TranslationService` (the same call
//     Group Talk uses): covers pairs Apple doesn't support (e.g. Tamil) or hasn't downloaded.
// If both fail, readers simply see the original text.
//
// Finished translations and the reading choices are saved to one file (see SavedTranslations at
// the bottom), so after a relaunch a plan opens in the language it was read in, already translated.

@MainActor
@Observable
final class ContentTranslator {

    /// Finished translations. Key: target | source tag | original text.
    private var cache: [String: String] = [:]
    /// Plans currently being translated, keyed "planId|lang", with progress for the banner.
    private(set) var progress: [String: PlanProgress] = [:]
    /// The language each plan is read in from its translate button (absent = the reader's own),
    /// keyed "memberId|planId". Kept with the translations, so the next day of the plan opens in
    /// it too. Per member, so switching demo persona doesn't hand one persona's choice to another.
    private var readingChoices: [String: LanguageTag] = [:]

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
    /// Whole-plan translations in flight, keyed "planId|lang". The translator owns them, so a
    /// reader switching language (which cancels the view's task) doesn't throw away the requests
    /// already sent; they finish and land in the cache.
    @ObservationIgnored private var planTasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private let serverGate = ServerGate.shared

    /// Where translations are saved (nil = memory only).
    @ObservationIgnored private let fileURL: URL?
    /// When each savable cache entry was last used: the file keeps the newest `maxSavedEntries`.
    @ObservationIgnored private var lastUsed: [String: Int] = [:]
    @ObservationIgnored private var useCount = 0
    @ObservationIgnored private var needsSave = false
    /// True until the saved file has been read, so a save can't overwrite it with less.
    @ObservationIgnored private var isRestoring = false
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    static let maxSavedEntries = 2000

    init(backend: any GroupBackend = GroupBackends.current,
         fileURL: URL? = ContentTranslator.defaultFileURL) {
        self.backend = backend
        self.fileURL = fileURL
        restoreSaved()
    }

    // MARK: - Reading choice

    /// The language `member` reads plan `planId` in from its translate button (nil = their own).
    func readingChoice(for planId: String, member: UUID) -> LanguageTag? {
        readingChoices[Self.choiceKey(planId, member)]
    }

    func setReadingChoice(_ tag: LanguageTag?, for planId: String, member: UUID) {
        let key = Self.choiceKey(planId, member)
        guard readingChoices[key] != tag else { return }
        readingChoices[key] = tag
        scheduleSave()
    }

    nonisolated private static func choiceKey(_ planId: String, _ member: UUID) -> String {
        member.uuidString.lowercased() + "|" + planId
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

        // 1. On-device (Apple Translation), only once its languages are on the phone. A pair that
        //    still needs a download makes iOS cover the reader with a download sheet, and the day
        //    stays untranslated until someone answers it, so the server takes those instead.
        if !missing.isEmpty, await onDeviceStatus(from: source, to: target) == .installed {
            if let out = await onDevice(missing.map { texts[$0] }, from: source, to: target.translationLanguage) {
                for (i, value) in zip(missing, out) { results[i] = value }
            }
            missing = missing.filter { results[$0] == nil }
        }

        // 2. Server (Edge Function) for whatever is left.
        if !missing.isEmpty {
            let backend = self.backend
            let gate = serverGate
            let pending = missing.map { ($0, texts[$0]) }
            await withTaskGroup(of: (Int, String?).self) { group in
                for (index, text) in pending {
                    group.addTask {
                        (index, await Self.serverTranslate(text, fromTag: sourceTag, to: target, backend: backend, gate: gate))
                    }
                }
                for await (index, value) in group { results[index] = value }
            }
        }

        for i in results.indices {
            if let value = results[i] { results[i] = PlanNames.settle(value, source: texts[i], target: target) }
        }
        for (i, value) in results.enumerated() where value != nil && value != texts[i] {
            if let value { remember(value, for: key(target, sourceTag, texts[i]), in: target) }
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

    /// Translates every piece of text in `plan` that has no `lang` version, `day` first when given.
    /// Safe to call again: cached texts are skipped, and a call while one is running joins it.
    /// The work isn't tied to the caller: cancelling the caller (e.g. the reader picking another
    /// language) leaves it running, and the language asked for last gets the server first.
    func prepare(_ plan: ReadingPlan, to lang: AppLang, startingWith day: Int? = nil) async {
        let progressKey = plan.id + "|" + lang.rawValue
        serverGate.focus = lang
        if let running = planTasks[progressKey] {
            await running.value
            return
        }
        let task = Task<Void, Never> { [weak self] in
            await self?.translatePlan(plan, to: lang, startingWith: day, progressKey: progressKey)
        }
        planTasks[progressKey] = task
        await task.value
    }

    private func translatePlan(_ plan: ReadingPlan, to lang: AppLang, startingWith day: Int?, progressKey: String) async {
        defer { planTasks[progressKey] = nil }

        // Group what's missing by the language it's written in.
        var bySource: [LanguageTag: [String]] = [:]
        for text in Self.texts(in: plan, startingWith: day) where text.authored(lang) == nil {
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
        let progressKey = plan.id + "|" + lang.rawValue
        if let running = planTasks[progressKey] { await running.value }
        availability.removeAll()
        progress[progressKey] = nil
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

    /// `texts(in:)` with one day's texts moved to the front, so the day on screen fills in first.
    nonisolated static func texts(in plan: ReadingPlan, startingWith day: Int?) -> [LocalizedText] {
        let all = texts(in: plan)
        guard let day, let first = plan.days.first(where: { $0.day == day }) else { return all }
        let dayTexts = ([first.title] + first.devotional.map(\.text) + first.prompts.map(\.text))
            .filter { !$0.values.isEmpty }
        return dayTexts + all.filter { text in !dayTexts.contains { $0.values == text.values } }
    }

    // MARK: - Server engine

    /// One text through the Edge Function.
    ///  - At most `gate.limit` requests are out at once across the app: the laptop model answers
    ///    one at a time, so a burst only queues up into the function's 30 s timeout.
    ///  - Up to three attempts, backing off after a failed request.
    ///  - An answer that drifts into another script (the small model sometimes ends a Tamil
    ///    word in Korean, "நேசித்த다는ことを") is sent back to be finished, labelled with the
    ///    stray letters' language. Asking the same question again doesn't help: the model drifts
    ///    the same way every time it sees the same text. The last answer is kept if none is clean.
    nonisolated private static func serverTranslate(_ text: String, fromTag sourceTag: String, to target: AppLang,
                                                    backend: any GroupBackend, gate: ServerGate) async -> String? {
        var drifted: String?
        var lastFailed = false
        for attempt in 0..<3 {
            if lastFailed { try? await Task.sleep(for: .seconds(Double(attempt) * 2)) }
            if Task.isCancelled { break }
            let input = drifted ?? text
            let inputTag = drifted.map { strayLanguage(in: $0, for: target) } ?? sourceTag
            await gate.acquire(for: target)
            let out = Task.isCancelled ? nil
                : await TranslationService.translate(input, fromTag: inputTag, to: [target], backend: backend)?[target.rawValue]
            await gate.release()
            guard var out, !out.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                lastFailed = true
                continue
            }
            if target == .zhHans { out = simplified(out) }
            if target == .zhHans || target == .ta { out = withoutGlosses(out, from: text) }
            if isWritten(out, inScriptOf: target) { return out }
            #if DEBUG
            // DEBUG only: the excerpt can be a member's reflection or prayer.
            let stray = strayLetters(in: out, for: target).unicodeScalars
                .prefix(6).map { String(format: "U+%04X", $0.value) }.joined(separator: " ")
            print("[BridgeWord] translation drifted out of \(target.rawValue) script (attempt \(attempt + 1)): \(stray.isEmpty ? "a mixed-script word" : stray) in \"\(text.prefix(40))…\"")
            #endif
            drifted = out
            lastFailed = false
        }
        return drifted
    }

    /// The letters in `text` that aren't in `target`'s script.
    nonisolated private static func strayLetters(in text: String, for target: AppLang) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter {
            $0.properties.isAlphabetic && !isWritten(String($0), inScriptOf: target)
        }))
    }

    /// The language a drifted answer slipped into, to name as the source when it's sent back
    /// ("ko" for "நேசித்த다는"). Latin letters fused into a word ("தuhan") count as English.
    nonisolated private static func strayLanguage(in text: String, for target: AppLang) -> String {
        let stray = strayLetters(in: text, for: target)
        guard !stray.isEmpty, let language = detectLanguage(stray) else { return "en" }
        return language.minimalIdentifier
    }

    /// The small model sometimes glosses a word with the English it came from, "神（God）的爱（love）".
    /// A bracketed Latin word right after Chinese or Tamil text is dropped when it repeats the
    /// source, which the translation already says; anything else in brackets is left alone.
    nonisolated static func withoutGlosses(_ text: String, from source: String) -> String {
        guard let regex = try? NSRegularExpression(
            pattern: #"(?<=[^\p{ASCII}\s])\s?[（(]\s*([A-Za-z][A-Za-z'’ -]*?)\s*[)）]"#) else { return text }
        let out = NSMutableString(string: text)
        for match in regex.matches(in: text, range: NSRange(location: 0, length: out.length)).reversed()
        where source.range(of: out.substring(with: match.range(at: 1)), options: .caseInsensitive) != nil {
            out.deleteCharacters(in: match.range)
        }
        return out as String
    }

    /// The small model sometimes slips Traditional characters into Simplified Chinese ("一樣去愛").
    /// ICU's Traditional→Simplified transform maps them back. 藉 is kept: Simplified church writing
    /// uses it ("藉着"), where ICU would write 借.
    nonisolated static func simplified(_ text: String) -> String {
        let transform = StringTransform("Hant-Hans")
        return text.components(separatedBy: "藉")
            .map { $0.applyingTransform(transform, reverse: false) ?? $0 }
            .joined(separator: "藉")
    }

    /// Whether every letter is in `target`'s script. Basic Latin and Latin-1 are always allowed
    /// (names, references, "BSB"), so this only catches letters from a different script, and, in
    /// Tamil, a word that runs Tamil into Latin ("தuhan").
    nonisolated static func isWritten(_ text: String, inScriptOf target: AppLang) -> Bool {
        if target == .ta, joinsTamilToLatin(text) { return false }
        return text.unicodeScalars.allSatisfy { scalar in
            guard scalar.properties.isAlphabetic, scalar.value > 0xFF else { return true }
            let v = scalar.value
            switch target {
            case .ta:
                return (0x0B80...0x0BFF).contains(v)
            case .zhHans:
                return (0x3000...0x303F).contains(v) || (0x3400...0x4DBF).contains(v)
                    || (0x4E00...0x9FFF).contains(v) || (0xF900...0xFAFF).contains(v)
                    || (0xFF00...0xFFEF).contains(v) || (0x20000...0x2FA1F).contains(v)
            case .en, .ms:
                return (0x0100...0x024F).contains(v)
            }
        }
    }

    /// A word (letters and their vowel signs, between spaces or punctuation) holding both Tamil
    /// and ASCII letters. Latin words on their own ("IRVTam", "BSB-இல்") are not counted.
    nonisolated private static func joinsTamilToLatin(_ text: String) -> Bool {
        let words = text.unicodeScalars.split { scalar in
            let kind = scalar.properties.generalCategory
            return !(scalar.properties.isAlphabetic || kind == .nonspacingMark || kind == .spacingMark)
        }
        return words.contains { word in
            word.contains { (0x0B80...0x0BFF).contains($0.value) }
                && word.contains { $0.isASCII && $0.properties.isAlphabetic }
        }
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
            // If no host is on screen to run the job, fall back to the server.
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

    // MARK: - Saved translations

    /// Application Support/Valley/translations.json
    nonisolated static var defaultFileURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Valley", isDirectory: true)
            .appendingPathComponent("translations.json", isDirectory: false)
    }

    /// Caches a finished translation. A clean one (every letter in the target's script) is saved
    /// too; a drifted answer is kept for this session only, so the next launch tries it again.
    private func remember(_ value: String, for key: String, in target: AppLang) {
        let isNew = cache[key] != value
        cache[key] = value
        guard Self.isWritten(value, inScriptOf: target) else {
            lastUsed[key] = nil
            return
        }
        useCount += 1
        lastUsed[key] = useCount
        if isNew { scheduleSave() }
    }

    /// Reads the saved file off the main thread, then adds what it holds.
    private func restoreSaved() {
        guard let fileURL else { return }
        isRestoring = true
        Task { [weak self] in
            let saved = await withCheckedContinuation { continuation in
                SavedTranslations.queue.async { continuation.resume(returning: SavedTranslations.read(from: fileURL)) }
            }
            self?.restore(saved)
        }
    }

    /// Anything translated or picked before the file was read wins over the file.
    private func restore(_ saved: SavedTranslations?) {
        defer {
            isRestoring = false
            if needsSave { scheduleSave() }
        }
        guard let saved else { return }
        var restored = cache
        for (offset, entry) in saved.entries.enumerated() where restored[entry.key] == nil {
            restored[entry.key] = Self.settlingNames(entry.value, key: entry.key)
            lastUsed[entry.key] = offset - saved.entries.count   // older than anything this session
        }
        cache = restored
        readingChoices.merge(saved.readingChoices) { current, _ in current }
    }

    /// Saves a couple of seconds after the first change, so a plan arriving in batches is a few
    /// writes, not one per text.
    private func scheduleSave() {
        guard fileURL != nil else { return }
        needsSave = true
        guard saveTask == nil else { return }
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Writes the newest `maxSavedEntries` translations and the reading choices, if anything
    /// changed. Also called when the app goes to the background.
    func saveNow() {
        saveTask?.cancel()
        saveTask = nil
        guard needsSave, !isRestoring, let fileURL else { return }
        needsSave = false
        let keys = lastUsed.sorted { $0.value < $1.value }.suffix(Self.maxSavedEntries).map(\.key)
        let saved = SavedTranslations(
            entries: keys.compactMap { key in cache[key].map { SavedTranslations.Entry(key: key, value: $0) } },
            readingChoices: readingChoices
        )
        SavedTranslations.queue.async { saved.write(to: fileURL) }
    }

    // MARK: - Helpers

    /// A saved translation with PlanNames applied, so one made before a name rule existed reads
    /// right too. `key` is `key(_:_:_:)`'s "target|source|text"; the text may contain "|".
    nonisolated private static func settlingNames(_ value: String, key: String) -> String {
        let parts = key.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, let target = AppLang(rawValue: String(parts[0])) else { return value }
        return PlanNames.settle(value, source: String(parts[2]), target: target)
    }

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

/// The one queue in front of the laptop model, shared by everything that calls the Edge Function
/// in bulk. It caps how many plan requests are out at once, lets the language the reader picked
/// last go first (someone flicking Tamil → Malay wants Malay now, and Tamil carries on after),
/// and steps aside for a verse a reader is waiting on.
@MainActor
final class ServerGate {
    static let shared = ServerGate(limit: 4)

    let limit: Int
    /// The language whose requests skip the queue.
    var focus: AppLang?
    private var inFlight = 0
    /// Study aid requests out now (see `beginPriority`).
    private var priorityInFlight = 0
    private var waiting: [(lang: AppLang, continuation: CheckedContinuation<Void, Never>)] = []

    init(limit: Int) {
        self.limit = limit
    }

    /// Waits for a slot. While a priority request is out, no new one is handed out.
    func acquire(for lang: AppLang) async {
        if inFlight < limit, priorityInFlight == 0 {
            inFlight += 1
            return
        }
        await withCheckedContinuation { waiting.append((lang, $0)) }
    }

    func release() {
        inFlight -= 1
        handOutSlots()
    }

    /// A reader is waiting on this one request now (the study aid, inside its 10 s budget). It
    /// never queues, and until `endPriority()` no plan request starts, so the model takes it
    /// as soon as the requests already sent are done. Plan requests already out are not
    /// cancelled: their answers are kept.
    func beginPriority() {
        priorityInFlight += 1
    }

    func endPriority() {
        priorityInFlight = max(0, priorityInFlight - 1)
        handOutSlots()
    }

    /// Hands free slots to waiters, focused language first.
    private func handOutSlots() {
        while priorityInFlight == 0, inFlight < limit, !waiting.isEmpty {
            let next = waiting.firstIndex { $0.lang == focus } ?? 0
            inFlight += 1
            waiting.remove(at: next).continuation.resume()
        }
    }
}

// MARK: - Saved translations file

/// Application Support/Valley/translations.json: the clean finished translations (the newest
/// `ContentTranslator.maxSavedEntries`) and each member's reading choice per plan. A missing,
/// unreadable or other-format file reads as empty and is replaced by the next save.
private struct SavedTranslations: Codable, Sendable {
    /// Bump when this layout changes: a file in another format is discarded.
    static let currentFormat = 1
    /// Bump when a text would now translate differently (the `translate` function's prompt or
    /// model, or the clean-up in ContentTranslator: `simplified`, `withoutGlosses`, the script
    /// check), so translations made the old way are dropped. Reading choices are kept.
    static let currentEngine = 1
    /// Reads and writes in order, off the main thread.
    static let queue = DispatchQueue(label: "valley.translations-file", qos: .utility)

    struct Entry: Codable, Sendable {
        let key: String
        let value: String
    }

    var format = SavedTranslations.currentFormat
    var engine = SavedTranslations.currentEngine
    /// Oldest first.
    var entries: [Entry]
    var readingChoices: [String: LanguageTag]

    static func read(from url: URL) -> SavedTranslations? {
        guard let data = try? Data(contentsOf: url),
              var saved = try? JSONDecoder().decode(SavedTranslations.self, from: data),
              saved.format == currentFormat else { return nil }
        if saved.engine != currentEngine { saved.entries = [] }
        return saved
    }

    func write(to url: URL) {
        do {
            let data = try JSONEncoder().encode(self)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        } catch {
            print("[BridgeWord] Could not save translations: \(error.localizedDescription)")
        }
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
