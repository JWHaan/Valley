#if DEBUG
import Foundation

/// A list of named checks that records failures instead of trapping, so a DEBUG build on the
/// demo phone can never crash at launch because a self-test went stale.
///
/// This is not XCTest: the project has no test target yet (adding one needs a pbxproj change).
/// The checks run on the device from Probes > Self-checks, and the launch-time ones print.
struct SelfCheck {
    private(set) var passed = 0
    private(set) var failures: [String] = []

    var total: Int { passed + failures.count }
    var allPassed: Bool { failures.isEmpty }

    /// Records one check. `name` says what was expected, e.g. "Ah Ma: no language tile".
    mutating func expect(_ condition: Bool, _ name: @autoclosure () -> String,
                         file: StaticString = #fileID, line: UInt = #line) {
        if condition {
            passed += 1
        } else {
            failures.append("\(name()) (\(file):\(line))")
        }
    }

    /// Records `got == expected`, naming both on failure.
    mutating func expectEqual<T: Equatable>(_ got: T, _ expected: T, _ name: @autoclosure () -> String,
                                            file: StaticString = #fileID, line: UInt = #line) {
        expect(got == expected, "\(name()): got \(got), expected \(expected)", file: file, line: line)
    }

    /// One summary line for the console, e.g. "[SelfCheck] ActivitySummary: 18/18 passed".
    func report(_ suite: String) {
        if allPassed {
            print("[SelfCheck] \(suite): \(passed)/\(total) passed")
        } else {
            print("[SelfCheck] \(suite): \(failures.count) of \(total) FAILED: \(failures.joined(separator: "; "))")
        }
    }
}
#endif
