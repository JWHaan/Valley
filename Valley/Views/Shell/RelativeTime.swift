import SwiftUI

extension Text {
    /// A relative timestamp ("5 minutes ago", "5分钟前") in the environment's locale. The plain numeric
    /// style renders a just-posted item as "in 0 seconds" / "0秒钟后", and a time a moment ahead (clock
    /// skew) as "in N seconds". So the date is clamped to now, and under a minute uses the named style:
    /// "now" / "现在", then "1 second ago".
    init(relative date: Date) {
        let now = Date.now
        let recent = now.timeIntervalSince(date) < 60
        self.init(min(date, now), format: .relative(presentation: recent ? .named : .numeric))
    }
}
