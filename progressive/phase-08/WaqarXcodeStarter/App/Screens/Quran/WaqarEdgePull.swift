import CoreGraphics
import Foundation

/// One screenful of a mushaf page (D212): the page, and the number its first word has on the page. A page fits one
/// screen; with a larger text it takes more than one.
struct WaqarLeaf: Hashable {
    let page: Int
    var start: Int = 0
}

/// Turning a page at its edge, quick to answer (owner, 2026-12-19, option «و» with «سريع», D211): a tap on the
/// edge turns it, or a pull of a fifth of the screen. Speed alone never turns a page. Android's `EdgePull` has the
/// same numbers.
enum WaqarEdgePull {
    /// How wide the tap area at each edge is.
    static let edgeWidth: CGFloat = 44
    /// How long the page takes to settle.
    static let settling: TimeInterval = 0.27
    /// The finger's way before a pull starts.
    static let slop: CGFloat = 10
    /// The share of the screen's width that turns a page.
    static let reach: CGFloat = 0.2

    /// Only a clearly sideways drag pulls the page.
    static func isSideways(_ translation: CGSize) -> Bool {
        abs(translation.width) > abs(translation.height) * 1.35
    }

    /// How complete the pull is: 1 or more turns the page. Going back takes it away again.
    static func filled(by dx: CGFloat, forward: Bool, width: CGFloat) -> CGFloat {
        guard width > 0 else { return 0 }
        return max(0, (forward ? dx : -dx) - slop) / (width * reach)
    }

    /// How far the page follows, as a share of the width: it resists until the finger lifts.
    static func shift(filled: CGFloat) -> CGFloat { 0.12 * (1 - exp(-1.6 * min(max(filled, 0), 1))) }

    /// At the first and last page there is nothing to turn to; the page only gives a little.
    static func give(filled: CGFloat, width: CGFloat) -> CGFloat {
        guard width > 0 else { return 0 }
        return 26 / width * (1 - exp(-3 * max(filled, 0) * reach))
    }
}

/// A page on its way. Forward pages come in from the left, as in a mushaf. `to` is nil when there is nothing on that
/// side, at the first and last page.
struct WaqarPageTurn: Equatable {
    let from: WaqarLeaf
    let to: WaqarLeaf?
    let forward: Bool
    /// Tapped, so it turns by itself; a pulled page waits for the finger.
    let isTap: Bool

    var leaves: [WaqarLeaf] { [from] + (to.map { [$0] } ?? []) }

    /// Where a page is, in widths from its place, when `shift` of the turn is done.
    func place(of leaf: WaqarLeaf, shift: CGFloat) -> CGFloat {
        (leaf == from ? shift : shift - 1) * (forward ? 1 : -1)
    }
}
