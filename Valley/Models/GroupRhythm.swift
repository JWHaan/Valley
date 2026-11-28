import Foundation

// Shared contract (PLAN 2.6). W0 owns this file.
// GroupRhythm.todayDay is the group's day: Today and Community both read it.

enum GroupRhythm {
    /// The demo group's time zone. Day boundaries are counted here, not on the device clock.
    private static let timeZone = TimeZone(identifier: "Asia/Singapore") ?? TimeZone(secondsFromGMT: 8 * 3600) ?? .current

    private static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal
    }()

    /// Day 1 of the demo group: 29 Nov 2026, Asia/Singapore.
    static let groupStartDate: Date = {
        let components = DateComponents(year: 2026, month: 11, day: 29)
        // Fixed, valid components: this cannot fail; the fallback (00:00 SGT = 16:00 UTC on 28 Nov) is belt and braces.
        return calendar.date(from: components) ?? Date(timeIntervalSince1970: 1_795_881_600)
    }()

    /// Calendar day number since groupStartDate (1-based) clamped to 1...max(1, planLength).
    static func todayDay(planLength: Int, now: Date = .now) -> Int {
        let start = calendar.startOfDay(for: groupStartDate)
        let today = calendar.startOfDay(for: now)
        let elapsed = calendar.dateComponents([.day], from: start, to: today).day ?? 0
        return min(max(1, elapsed + 1), max(1, planLength))
    }

    /// True when `now` is on or after groupStartDate (rehearsal on 28 Nov shows "Starts …").
    static func hasStarted(now: Date = .now) -> Bool {
        now >= groupStartDate
    }

    #if DEBUG
    /// The W0 acceptance cases. Records failures instead of trapping; run from Probes > Self-checks.
    static func selfTest(into check: inout SelfCheck) {
        func sgt(_ day: Int, _ month: Int, _ hour: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)) ?? groupStartDate
        }
        check.expect(todayDay(planLength: 7, now: sgt(29, 11, 9)) == 1, "todayDay(planLength: 7, now: sgt(29, 11, 9)) == 1")
        check.expect(todayDay(planLength: 7, now: sgt(28, 11, 9)) == 1, "todayDay(planLength: 7, now: sgt(28, 11, 9)) == 1")
        check.expect(hasStarted(now: sgt(28, 11, 9)) == false, "hasStarted(now: sgt(28, 11, 9)) == false")
        check.expect(hasStarted(now: sgt(29, 11, 9)) == true, "hasStarted(now: sgt(29, 11, 9)) == true")
        check.expect(todayDay(planLength: 7, now: sgt(30, 11, 9)) == 2, "todayDay(planLength: 7, now: sgt(30, 11, 9)) == 2")
        check.expect(todayDay(planLength: 7, now: sgt(10, 12, 9)) == 7, "todayDay(planLength: 7, now: sgt(10, 12, 9)) == 7")
        check.expect(todayDay(planLength: 0, now: sgt(10, 12, 9)) == 1, "todayDay(planLength: 0, now: sgt(10, 12, 9)) == 1")
    }
    #endif
}
