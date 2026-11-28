import Foundation

// Shared contract (PLAN 2.11.2). W0 writes this file in full; nobody else edits it.
// One verse key is (member_id, version_id, usfm). usfm is PassageRef.usfmLabel.
// All row types use snake_case CodingKeys and are decoded with BridgeJSON.decoder (fractional-second dates).

/// The six SDK highlight colours, as hex without '#'. The SDK's BibleHighlight stores the string it is
/// given and its Color(hex:) trims non-alphanumerics, so no '#' is needed at the call site.
enum HighlightColor: String, CaseIterable, Codable, Sendable, Identifiable {
    case yellow = "ffec5b", green = "b4ffc1", blue = "bbf4ff", orange = "ffdca7", pink = "ffcff8", purple = "dfdcff"
    var id: String { rawValue }
    /// The tray's first row, in YouVersion's order; the rest sit behind "More colours".
    static let trayDefaults: [HighlightColor] = [.orange, .yellow, .blue]
}

struct HighlightRow: Codable, Hashable, Sendable {
    var memberId: UUID
    var versionId: Int
    var usfm: String
    var color: String
    var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case memberId = "member_id"
        case versionId = "version_id"
        case usfm
        case color
        case updatedAt = "updated_at"
    }
}

struct BookmarkRow: Codable, Hashable, Sendable {
    var memberId: UUID
    var versionId: Int
    var usfm: String
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case memberId = "member_id"
        case versionId = "version_id"
        case usfm
        case createdAt = "created_at"
    }
}

struct NoteRow: Codable, Hashable, Sendable, Identifiable {
    var id: UUID
    var memberId: UUID
    var versionId: Int
    var usfm: String
    var body: String
    var createdAt: Date
    var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case memberId = "member_id"
        case versionId = "version_id"
        case usfm
        case body
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

enum PrayerVisibility: String, Codable, Sendable, CaseIterable {
    case `private`, group
}

struct PrayerRow: Codable, Hashable, Sendable, Identifiable {
    var id: UUID
    var memberId: UUID
    var groupId: UUID?
    var verseRef: String?
    var lang: AppLang
    var text: String
    var translations: [String: String]
    var visibility: PrayerVisibility
    var answered: Bool
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case memberId = "member_id"
        case groupId = "group_id"
        case verseRef = "verse_ref"
        case lang
        case text
        case translations
        case visibility
        case answered
        case createdAt = "created_at"
    }
}

extension HighlightRow { var passageRef: PassageRef? { PassageRef(verseRefString: usfm) } }
extension BookmarkRow { var passageRef: PassageRef? { PassageRef(verseRefString: usfm) } }
extension NoteRow { var passageRef: PassageRef? { PassageRef(verseRefString: usfm) } }

/// Everything the store keeps on disk (cache + pending writes).
struct LibrarySnapshot: Codable, Sendable {
    var highlights: [HighlightRow] = []
    var bookmarks: [BookmarkRow] = []
    var notes: [NoteRow] = []
    var prayers: [PrayerRow] = []
    var groupPrayers: [PrayerRow] = []
    var pendingKeys: [String] = []   // ids of rows whose last write has not reached the server
}

struct ActivityCounts: Equatable, Sendable {
    var highlights = 0, notes = 0, saves = 0, prayers = 0, reflections = 0, planDays = 0
    var planComplete = false
}

enum BadgeKind: String, CaseIterable, Sendable, Identifiable {
    case firstHighlight, firstNote, firstSave, firstPrayer, firstReflection, firstPlanDay, streak3, streak7, planComplete
    var id: String { rawValue }

    /// SF Symbols only.
    var symbol: String {
        switch self {
        case .firstHighlight: "highlighter"
        case .firstNote: "note.text"
        case .firstSave: "bookmark"
        case .firstPrayer: "hands.sparkles"
        case .firstReflection: "text.bubble"
        case .firstPlanDay: "checkmark.rectangle.stack"
        case .streak3: "flame"
        case .streak7: "flame.fill"
        case .planComplete: "checkmark.seal"
        }
    }
}

struct Badge: Equatable, Sendable, Identifiable {
    var kind: BadgeKind
    var earned: Bool
    var id: BadgeKind { kind }
}

struct ActivitySummary: Equatable, Sendable {
    var currentStreak: Int
    var bestStreak: Int
    var activeDaysThisYear: Int
    var badges: [Badge]
    var earnedCount: Int { badges.filter(\.earned).count }

    /// No activity: 0 days and every badge locked.
    static let empty = ActivitySummary(
        currentStreak: 0, bestStreak: 0, activeDaysThisYear: 0,
        badges: BadgeKind.allCases.map { Badge(kind: $0, earned: false) }
    )

    /// Pure. A day counts if it holds any activity date (device calendar). The current streak is the
    /// run of consecutive days ending today, or ending yesterday if nothing has happened yet today.
    /// bestStreak >= currentStreak. Badges: first* when the count is >= 1, streak3/streak7 on
    /// bestStreak >= 3/7, planComplete when counts.planComplete.
    static func compute(activityDates: [Date], counts: ActivityCounts,
                        calendar: Calendar = .current, now: Date = .now) -> ActivitySummary {
        let today = calendar.startOfDay(for: now)
        // Future-dated activity (clock skew between phones) is ignored rather than counted.
        let days = Set(activityDates.map { calendar.startOfDay(for: $0) }.filter { $0 <= today })

        // Current streak: walk back from today, or from yesterday when today is empty.
        var current = 0
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today) {
            var cursor: Date? = days.contains(today) ? today : (days.contains(yesterday) ? yesterday : nil)
            while let day = cursor, days.contains(day) {
                current += 1
                cursor = calendar.date(byAdding: .day, value: -1, to: day)
            }
        } else if days.contains(today) {
            current = 1
        }

        // Best streak: longest run of consecutive days anywhere in the history.
        var best = 0
        var run = 0
        var previous: Date?
        for day in days.sorted() {
            if let previous, let next = calendar.date(byAdding: .day, value: 1, to: previous),
               calendar.isDate(next, inSameDayAs: day) {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }
        best = max(best, current)

        let thisYear = calendar.component(.year, from: today)
        let activeThisYear = days.filter { calendar.component(.year, from: $0) == thisYear }.count

        let badges = BadgeKind.allCases.map { kind -> Badge in
            let earned: Bool
            switch kind {
            case .firstHighlight: earned = counts.highlights >= 1
            case .firstNote: earned = counts.notes >= 1
            case .firstSave: earned = counts.saves >= 1
            case .firstPrayer: earned = counts.prayers >= 1
            case .firstReflection: earned = counts.reflections >= 1
            case .firstPlanDay: earned = counts.planDays >= 1
            case .streak3: earned = best >= 3
            case .streak7: earned = best >= 7
            case .planComplete: earned = counts.planComplete
            }
            return Badge(kind: kind, earned: earned)
        }

        return ActivitySummary(currentStreak: current, bestStreak: best,
                               activeDaysThisYear: activeThisYear, badges: badges)
    }

    #if DEBUG
    /// The W0 acceptance cases. Records failures instead of trapping (LibraryStore runs this once
    /// per DEBUG launch and prints the result; Probes > Self-checks runs it on demand).
    static func selfTest(into check: inout SelfCheck) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Singapore") ?? .current
        let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 12)) ?? Date(timeIntervalSince1970: 1_795_924_800)
        func daysAgo(_ n: Int) -> Date { cal.date(byAdding: .day, value: -n, to: now) ?? now }
        func run(_ dates: [Date], _ counts: ActivityCounts = ActivityCounts()) -> ActivitySummary {
            compute(activityDates: dates, counts: counts, calendar: cal, now: now)
        }

        // No dates -> 0/0 and every badge locked.
        let none = run([])
        check.expect(none.currentStreak == 0 && none.bestStreak == 0 && none.activeDaysThisYear == 0, "none.currentStreak == 0 && none.bestStreak == 0 && none.activeDaysThisYear == 0")
        check.expect(none.earnedCount == 0, "none.earnedCount == 0")
        check.expect(none == .empty, "none == .empty")

        // Today + yesterday -> 2.
        check.expect(run([now, daysAgo(1)]).currentStreak == 2, "run([now, daysAgo(1)]).currentStreak == 2")
        // Two entries on the same day count once.
        check.expect(run([now, now, daysAgo(1)]).currentStreak == 2, "run([now, now, daysAgo(1)]).currentStreak == 2")
        // Yesterday only -> 1 (today has not happened yet).
        check.expect(run([daysAgo(1)]).currentStreak == 1, "run([daysAgo(1)]).currentStreak == 1")
        // Two days ago only -> the streak has reset.
        check.expect(run([daysAgo(2)]).currentStreak == 0, "run([daysAgo(2)]).currentStreak == 0")
        // Gap resets the current streak, but the best run is kept.
        let gap = run([now, daysAgo(2), daysAgo(3), daysAgo(4), daysAgo(5)])
        check.expect(gap.currentStreak == 1, "gap.currentStreak == 1")
        check.expect(gap.bestStreak == 4, "gap.bestStreak == 4")
        check.expect(gap.badges.first { $0.kind == .streak3 }?.earned == true, "gap.badges.first { $0.kind == .streak3 }?.earned == true")
        check.expect(gap.badges.first { $0.kind == .streak7 }?.earned == false, "gap.badges.first { $0.kind == .streak7 }?.earned == false")
        // Seven in a row earns streak7.
        check.expect(run((0..<7).map(daysAgo)).bestStreak == 7, "run((0..<7).map(daysAgo)).bestStreak == 7")
        check.expect(run((0..<7).map(daysAgo)).badges.first { $0.kind == .streak7 }?.earned == true, "run((0..<7).map(daysAgo)).badges.first { $0.kind == .streak7 }?.earned == true")

        // Badges follow the counts.
        var counts = ActivityCounts()
        counts.highlights = 1
        counts.planComplete = true
        let badged = run([], counts)
        check.expect(badged.badges.first { $0.kind == .firstHighlight }?.earned == true, "badged.badges.first { $0.kind == .firstHighlight }?.earned == true")
        check.expect(badged.badges.first { $0.kind == .firstNote }?.earned == false, "badged.badges.first { $0.kind == .firstNote }?.earned == false")
        check.expect(badged.badges.first { $0.kind == .planComplete }?.earned == true, "badged.badges.first { $0.kind == .planComplete }?.earned == true")
        check.expect(badged.earnedCount == 2, "badged.earnedCount == 2")
    }
    #endif
}
