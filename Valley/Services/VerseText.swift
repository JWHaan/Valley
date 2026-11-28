import Foundation
import YouVersionPlatform

// Shared contract (PLAN 2.4). W0 owns this file.

enum VerseTextOutcome: Sendable, Equatable {
    case text(String)
    case notPermitted   // version not licensed to this key (SDK threw notPermitted)
    case unavailable    // plainTextOf returned nil or threw anything else (offline or failed)
    case timedOut       // deadline hit
}

enum VerseText {
    /// Only successful text is cached, keyed "\(ref.id)|\(versionId)". In memory, per launch.
    @MainActor private static var cache: [String: String] = [:]

    /// Plain text of `ref` in the version Valley uses for `lang` (BibleService.bibleReference(ref, lang:)).
    /// Bounded by VerseTiming.deadline. Results are cached in memory per (ref.id, versionId).
    @MainActor static func plain(_ ref: PassageRef, lang: AppLang) async -> VerseTextOutcome {
        await plain(ref, versionId: BibleService.versionId(for: lang))
    }

    /// Same, for an explicit version id (Compare uses this).
    @MainActor static func plain(_ ref: PassageRef, versionId: Int) async -> VerseTextOutcome {
        let key = "\(ref.id)|\(versionId)"
        if let cached = cache[key] { return .text(cached) }

        let bref = BibleService.bibleReference(ref, versionId: versionId)
        let outcome = await withDeadline(VerseTiming.deadline) { () async -> VerseTextOutcome? in
            do {
                let raw = try await BibleVersionRendering.plainTextOf(bref) ?? ""
                let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                return text.isEmpty ? .unavailable : .text(text)
            } catch YouVersionAPIError.notPermitted {
                return .notPermitted
            } catch {
                return .unavailable
            }
        }
        // nil = deadline hit (or the calling task was cancelled; callers check Task.isCancelled).
        guard let outcome else { return .timedOut }
        if case .text(let text) = outcome { cache[key] = text }
        return outcome
    }
}
