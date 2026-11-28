import Foundation
import YouVersionPlatform

// OWNER: Jiawei (Lane A).
// Minimal implementation of the shared contract so the Plan lane compiles.
// Jiawei: replace with J1 (real version IDs + copyright helper), keep the
// signatures of PassageRef / versionId(for:) / bibleReference(_:lang:).

struct PassageRef: Codable, Hashable, Sendable {
    let bookId: String      // USFM e.g. "ROM", "JHN", "PSA"
    let chapter: Int
    let verseStart: Int?
    let verseEnd: Int?
}

enum BibleService {
    /// TODO(Jiawei, J1): replace the non-English IDs with real YouVersion Platform
    /// version IDs found via `/v1/bibles`. Until then every language falls back to BSB.
    static func versionId(for lang: AppLang) -> Int {
        switch lang {
        case .en: 3034      // Berean Standard Bible
        case .zhHans: 3034  // TODO: CUNP / CUV simplified ID
        case .ms: 3034      // TODO: Malay version ID
        case .ta: 3034      // TODO: Tamil version ID
        }
    }

    static func bibleReference(_ ref: PassageRef, lang: AppLang) -> BibleReference {
        let versionId = versionId(for: lang)
        if let start = ref.verseStart {
            return BibleReference(
                versionId: versionId,
                bookId: ref.bookId,
                chapter: ref.chapter,
                verseStart: start,
                verseEnd: ref.verseEnd ?? start
            )
        }
        return BibleReference(versionId: versionId, bookId: ref.bookId, chapter: ref.chapter)
    }
}
