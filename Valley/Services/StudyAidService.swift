import Foundation

// W1-2 (PLAN 2.9). Machine-translated study aid for a verse whose language has no licensed
// Bible (Malay today). The licensed source text comes from VerseText (licensed version the
// reader is reading); the machine output is shown only inside VerseTranslatePane's dashed
// StudyAidPanel, labelled "Machine translation · study aid, not Scripture".
//
// Known limitation: the Edge `translate` function's prompt was written for group reflections,
// not Scripture, so the quality of its output for Bible verses is unmeasured until probe P4
// and a native reader have checked it. That is one reason this text is never offered as
// Scripture, never copied and never shared.

enum StudyAidPhase: Equatable, Sendable {
    case idle
    case loadingSource
    case translating
    case done(String)
    case failed
    case notPermitted
}

@MainActor @Observable
final class StudyAidService {
    static let shared = StudyAidService()

    /// "\(ref.id)|\(versionId(for: primary))|\(target.rawValue)" -> phase. In memory, per launch.
    private var phases: [String: StudyAidPhase] = [:]

    /// The one running load per key. The work runs in a task the service owns, so a view that
    /// disappears mid-load (its `.task` is cancelled) neither cancels nor restarts the work; a
    /// view that asks again for the same key waits on the same task instead of a second request.
    @ObservationIgnored private var inFlight: [String: Task<Void, Never>] = [:]

    private init() {}

    /// `.idle` if this verse/target was never loaded (or a load was cleared by retry).
    func phase(for ref: PassageRef, primary: AppLang, target: AppLang) -> StudyAidPhase {
        phases[Self.key(ref, primary: primary, target: target)] ?? .idle
    }

    /// No-op if a `.done` result is cached. If a load for the same key is already running, no
    /// new request is made; this call just waits for that one to finish.
    func load(_ ref: PassageRef, primary: AppLang, target: AppLang) async {
        let key = Self.key(ref, primary: primary, target: target)
        if case .done = phases[key] { return }
        if let running = inFlight[key] {
            await running.value
            return
        }
        let work = Task { @MainActor in
            await self.run(ref, primary: primary, target: target, key: key)
        }
        // Set before `work` can start: both run on the main actor and we have not suspended yet.
        inFlight[key] = work
        await work.value
    }

    /// Clears a failed (or not-permitted) state and loads again. A cached `.done` survives,
    /// and a load already in flight is joined rather than duplicated.
    func retry(_ ref: PassageRef, primary: AppLang, target: AppLang) async {
        let key = Self.key(ref, primary: primary, target: target)
        if inFlight[key] == nil {
            if case .done = phases[key] {} else { phases[key] = nil }
        }
        await load(ref, primary: primary, target: target)
    }

    // MARK: Work

    /// One total budget of VerseTiming.deadline for source text + translation.
    private func run(_ ref: PassageRef, primary: AppLang, target: AppLang, key: String) async {
        defer { inFlight[key] = nil }
        let start = ContinuousClock.now
        phases[key] = .loadingSource

        // 1. Licensed source text, in the version the reader is reading (bounded by VerseText).
        let source: String
        switch await VerseText.plain(ref, lang: primary) {
        case .text(let text):
            source = text
        case .notPermitted:
            phases[key] = .notPermitted
            return
        case .unavailable, .timedOut:
            phases[key] = .failed
            return
        }

        // 2. Machine translation, with whatever is left of the budget, so "failed + Try again"
        //    always shows by VerseTiming.deadline.
        let remaining = VerseTiming.deadline - Self.seconds(since: start)
        guard remaining > 0.5 else {
            phases[key] = .failed
            return
        }
        phases[key] = .translating
        let from = sourceLanguage(forReading: primary)
        // Plan translations share the laptop model; while this verse is out none start, so a
        // reader isn't left behind a whole plan in the queue.
        ServerGate.shared.beginPriority()
        let result = await withDeadline(remaining) { () async -> [String: String]? in
            await TranslationService.translate(source, from: from, to: [target])
        }
        ServerGate.shared.endPriority()

        // nil = error, timeout or cancellation.
        guard let result else {
            phases[key] = .failed
            return
        }
        // [:] or a missing key = empty input, no target, or the local demo backend.
        guard let translated = result[target.rawValue]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !translated.isEmpty else {
            #if DEBUG
            print("[Valley] study aid: translate returned no text (empty input / no target / local backend)")
            #endif
            phases[key] = .failed
            return
        }
        phases[key] = .done(translated)
    }

    // MARK: Helpers

    private static func key(_ ref: PassageRef, primary: AppLang, target: AppLang) -> String {
        "\(ref.id)|\(BibleService.versionId(for: primary))|\(target.rawValue)"
    }

    private static func seconds(since start: ContinuousClock.Instant) -> Double {
        let elapsed = start.duration(to: ContinuousClock.now)
        return Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
    }
}
