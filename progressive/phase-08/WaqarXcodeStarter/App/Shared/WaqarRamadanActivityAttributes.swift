import ActivityKit
import Foundation

// Design 107 ٣ «الرقم الكبير» (owner, 2026-12-23): the Ramadan countdown on the Lock Screen and in the Dynamic
// Island, as one Live Activity. This source is compiled in BOTH the app (which starts and updates it,
// `WaqarRamadanActivity`) and the widget extension (which draws it, `WaqarRamadanLiveActivity`).

/// The Ramadan Live Activity. Its words and times come ready from the app; the count and the line move by
/// themselves (`Text(timerInterval:)` and `ProgressView(timerInterval:)`), so nothing is sent while it counts.
struct WaqarRamadanActivityAttributes: ActivityAttributes {
    /// One stretch of the day: the fast (Fajr → Maghrib), the iftar moment (Maghrib, about 20 minutes),
    /// or the night (Maghrib → Fajr).
    struct Segment: Codable, Hashable {
        static let fasting = 0
        static let iftar = 1
        static let night = 2

        var kind: Int
        var start: Date
        var end: Date
        /// «الإفطار 5:56 · اليوم 5 من رمضان», or «الفجر 5:14 · اليوم 6 من رمضان» at night; empty at iftar.
        var line: String

        var isIftar: Bool { kind == Self.iftar }
        var isNight: Bool { kind == Self.night }
        /// The timers need a range that is not empty.
        var range: ClosedRange<Date> { start...max(end, start.addingTimeInterval(1)) }
    }

    struct ContentState: Codable, Hashable {
        var now: Segment
        /// What follows once `now` ends. The activity's content goes stale at that moment and the widget draws
        /// this one instead, so the phase changes even when the app is not opened. Nil when nothing follows
        /// (the last iftar of the month).
        var next: Segment?
        /// «تبقى على الإفطار», «تبقى على أذان الفجر» and «حان وقت الإفطار», in the language on screen.
        var fastingLabel: String
        var nightLabel: String
        var iftarTitle: String
        /// «حان الإفطار», for the Dynamic Island's small side.
        var iftarShort: String
        /// The app's iftar supplication (`WaqarRamadan.iftarDua`), in full; empty if it is not released.
        var dua: String

        /// The stretch to draw: the next one once the system marks the content stale.
        func shown(stale: Bool) -> Segment {
            if let next, stale || Date() >= now.end { return next }
            return now
        }

        func label(_ segment: Segment) -> String {
            switch segment.kind {
            case Segment.fasting: return fastingLabel
            case Segment.night: return nightLabel
            default: return iftarTitle
            }
        }
    }
}
