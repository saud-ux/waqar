import CoreGraphics
import Foundation

/// One screenful of a mushaf page (D212): the page, and the number its first word has on the page. A page fits one
/// screen; with a larger text it takes more than one.
struct WaqarLeaf: Hashable {
    let page: Int
    var start: Int = 0
}

/// Turning the mushaf's pages (owner, 2027-01-01, D296, in place of D211): the page follows the finger one to one, a
/// quick flick or half the way turns it, and two pages have an empty space between them with no shadow or curl. A tap on
/// an edge still turns one page. Android's `PageTurning` has the same numbers.
enum WaqarEdgePull {
    /// How wide the tap area at each edge is.
    static let edgeWidth: CGFloat = 44
    /// The space between two pages while they move.
    static let gap: CGFloat = 32
    /// How a page comes to rest: no bounce, and as quick as the system's own paging.
    static let rest: Double = 21.75
    /// In widths a second, the finger's speed that turns a page by itself.
    static let flick: CGFloat = 0.2
    /// In seconds without moving, after which the finger has stopped.
    static let stopped: TimeInterval = 0.07

    /// Only a clearly sideways drag moves the page.
    static func isSideways(_ translation: CGSize) -> Bool {
        abs(translation.width) > abs(translation.height) * 1.35
    }

    /// Which page a lifted finger leaves: 1 the next, -1 the one before, 0 the same. `moved` is in pages, `speed` in
    /// widths a second.
    static func target(moved: CGFloat, speed: CGFloat) -> Int {
        if speed > flick { return 1 }
        if speed < -flick { return -1 }
        return min(max(Int(moved.rounded()), -1), 1)
    }

    /// At the first and last page there is nothing to turn to; the page only gives, less and less.
    static func give(_ moved: CGFloat) -> CGFloat {
        (1 - 1 / (abs(moved) * 0.55 + 1)) * (moved < 0 ? -1 : 1)
    }

    /// The finger's way that gave `given`, so a page caught while it comes back does not jump.
    static func taken(_ given: CGFloat) -> CGFloat {
        let part = min(abs(given), 0.9)
        return part / (1 - part) / 0.55 * (given < 0 ? -1 : 1)
    }

    /// How far a page coming to rest still is, `time` seconds after it was let go `from` pages away at `speed` pages a
    /// second.
    static func resting(from: Double, speed: Double, time: Double) -> Double {
        (from + (speed + rest * from) * time) * exp(-rest * time)
    }
}
