import Foundation

// Shared contract (PLAN 2.5). W0 owns this file.

/// What the "other language" tile in the verse sheet does for this reader.
enum TranslateTarget: Equatable, Sendable {
    case none                  // one-language reader, or nothing different to show
    case licensed(AppLang)     // a licensed version exists: tile titled lang.displayName
    case studyAid(AppLang)     // no licensed version: tile titled "Translate", opens the study aid

    /// Rule (in order):
    /// 1. !profile.isMultilingual -> .none
    /// 2. heart = profile.effectiveHeart (non-nil here)
    /// 3. hasNativeVersion(heart) && versionId(heart) != versionId(primary) -> .licensed(heart)
    /// 4. !hasNativeVersion(heart) -> .studyAid(heart)
    /// 5. !hasNativeVersion(primary) -> .studyAid(primary)   // e.g. ms primary reading BSB
    /// 6. otherwise -> .none
    static func resolve(for profile: LanguageProfile) -> TranslateTarget {
        // 1 + 2
        guard profile.isMultilingual, let heart = profile.effectiveHeart else { return .none }
        let primary = profile.primary
        // 3
        if BibleService.hasNativeVersion(for: heart),
           BibleService.versionId(for: heart) != BibleService.versionId(for: primary) {
            return .licensed(heart)
        }
        // 4
        if !BibleService.hasNativeVersion(for: heart) { return .studyAid(heart) }
        // 5
        if !BibleService.hasNativeVersion(for: primary) { return .studyAid(primary) }
        // 6
        return .none
    }

    #if DEBUG
    /// The W0 acceptance cases: the dignity rule (one-language readers get no language tile) and
    /// the honesty rule (no licensed Bible -> study aid, never Scripture). Records failures
    /// instead of trapping; run from Probes > Self-checks.
    static func selfTest(into results: inout SelfCheck) {
        func check(_ primary: AppLang, _ heart: AppLang?, _ expected: TranslateTarget, line: UInt = #line) {
            let got = resolve(for: LanguageProfile(primary: primary, heart: heart))
            results.expectEqual(got, expected, "TranslateTarget(\(primary), \(String(describing: heart)))", line: line)
        }
        check(.en, nil, .none)                       // Sarah
        check(.zhHans, nil, .none)                   // Ah Ma
        check(.en, .zhHans, .licensed(.zhHans))      // Wei
        check(.en, .ms, .studyAid(.ms))
        check(.ms, .en, .studyAid(.ms))              // en and ms both resolve to BSB 3034
        check(.zhHans, .ms, .studyAid(.ms))
        check(.ta, .en, .licensed(.en))
        check(.ms, .zhHans, .licensed(.zhHans))

        // PassageRef(verseRefString:) round trips usfmLabel.
        let samples = [
            PassageRef(bookId: "ROM", chapter: 8, verseStart: nil, verseEnd: nil),
            PassageRef(bookId: "ROM", chapter: 8, verse: 28),
            PassageRef(bookId: "ROM", chapter: 8, verseStart: 28, verseEnd: 30),
        ]
        for ref in samples {
            results.expect(PassageRef(verseRefString: ref.usfmLabel) == ref, "round trip failed for \(ref.usfmLabel)")
        }
        results.expect(PassageRef(verseRefString: "ROM 8:1") == PassageRef(bookId: "ROM", chapter: 8, verse: 1), "PassageRef(verseRefString: \"ROM 8:1\") == PassageRef(bookId: \"ROM\", chapter: 8, verse: 1)")
        for bad in ["", "ROM", "ROM x:y", "ROM 8:30-28"] {
            results.expect(PassageRef(verseRefString: bad) == nil, "expected nil for \"\(bad)\"")
        }

        results.expect(AppLang.en.apiLanguageTag == "en", "AppLang.en.apiLanguageTag == \"en\"")
        results.expect(AppLang.zhHans.apiLanguageTag == "zh", "AppLang.zhHans.apiLanguageTag == \"zh\"")
        results.expect(AppLang.ms.apiLanguageTag == "ms", "AppLang.ms.apiLanguageTag == \"ms\"")
        results.expect(AppLang.ta.apiLanguageTag == "ta", "AppLang.ta.apiLanguageTag == \"ta\"")
    }
    #endif
}

/// The language of the text the reader is actually looking at for `lang`.
/// hasNativeVersion(lang) ? lang : .en   (ms falls back to BSB 3034, which is English)
func sourceLanguage(forReading lang: AppLang) -> AppLang {
    BibleService.hasNativeVersion(for: lang) ? lang : .en
}

extension AppLang {
    /// Language tag for YouVersionAPI.Bible calls: en -> "en", zhHans -> "zh", ms -> "ms", ta -> "ta".
    /// Probe P1 records which tag returns versions; if "zh" returns none, P1 also tries "zh-Hans"
    /// and the integrator changes this one line (compile-fix rule).
    var apiLanguageTag: String {
        switch self {
        case .en: "en"
        case .zhHans: "zh"
        case .ms: "ms"
        case .ta: "ta"
        }
    }
}

struct ReflectionDraft: Equatable, Identifiable, Sendable {
    let id: UUID
    let ref: PassageRef
    init(ref: PassageRef) { self.id = UUID(); self.ref = ref }
}

extension PassageRef {
    /// Parses the string GroupComment.verseRef stores, which is PassageRef.usfmLabel
    /// ("ROM 8", "ROM 8:28", "ROM 8:28-30"). Legacy rows written as "ROM 8:1" for a whole
    /// chapter parse as verse 1. Returns nil for anything else (never crashes).
    init?(verseRefString: String) {
        let parts = verseRefString
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count == 2 else { return nil }

        let book = String(parts[0])
        guard book.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }

        let chapterAndVerses = parts[1].split(separator: ":", omittingEmptySubsequences: false)
        guard chapterAndVerses.count == 1 || chapterAndVerses.count == 2,
              let chapter = Int(chapterAndVerses[0]), chapter > 0 else { return nil }

        guard chapterAndVerses.count == 2 else {
            self.init(bookId: book, chapter: chapter, verseStart: nil, verseEnd: nil)
            return
        }

        let verses = chapterAndVerses[1].split(separator: "-", omittingEmptySubsequences: false)
        guard verses.count == 1 || verses.count == 2,
              let start = Int(verses[0]), start > 0 else { return nil }
        var end = start
        if verses.count == 2 {
            guard let last = Int(verses[1]), last >= start else { return nil }
            end = last
        }
        self.init(bookId: book, chapter: chapter, verseStart: start, verseEnd: end)
    }
}
