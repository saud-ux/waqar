import CoreGraphics
import Foundation

/// One swipe turns one page (owner, 2026-12-19: «بمجرد تحريك خفيف يصبح سريع جدا»). A swipe over the
/// mushaf is heard twice: by the text's own swipe recognizer, while the finger is still moving, and by
/// the page's drag, when the finger lifts. Each used to turn a page, so one light swipe could skip one.
/// The drag decides; the text's swipe counts only when no drag is under way.
final class WaqarPageTurnGate {
    private var dragStart: CGPoint?
    /// The text's swipe turned a page that the drag of the same touch has not been told about yet.
    private var turnedBySwipe: Date?

    /// The text heard a swipe: true when it should turn the page.
    func textSwiped(whileDragging isDragging: Bool, at now: Date = .now) -> Bool {
        guard !isDragging else { return false }
        turnedBySwipe = now
        return true
    }

    /// The drag moved. A new starting point is a new touch.
    func dragMoved(from start: CGPoint, at now: Date = .now) {
        guard dragStart != start else { return }
        dragStart = start
        // The drag of the same touch starts in the same moment; a later one is another touch.
        if let turned = turnedBySwipe, now.timeIntervalSince(turned) > 0.1 { turnedBySwipe = nil }
    }

    /// The finger lifted: true when this drag may turn the page, if it was long enough.
    func dragEnded(from start: CGPoint, at now: Date = .now) -> Bool {
        dragMoved(from: start, at: now)
        defer { dragStart = nil; turnedBySwipe = nil }
        return turnedBySwipe == nil
    }
}

/// Turning a page at its edge, quick to answer (owner, 2026-12-19, option «و» with «سريع»): a tap on the
/// edge turns it, or a pull that fills the ring. Speed alone never turns a page.
enum WaqarEdgePull {
    /// How wide the tap area at each edge is.
    static let edgeWidth: CGFloat = 44
    /// How long the page takes to settle.
    static let settling: TimeInterval = 0.27
    /// The finger's way before a pull starts.
    static let slop: CGFloat = 10
    /// The share of the screen's width that fills the ring.
    static let reach: CGFloat = 0.2

    /// Only a clearly sideways drag pulls the page, so reading by scrolling never turns one.
    static func isSideways(_ translation: CGSize) -> Bool {
        abs(translation.width) > abs(translation.height) * 1.35
    }

    /// How full the ring is: 1 or more turns the page. Going back empties it again.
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

/// A page on its way. Forward pages come in from the left, as in a mushaf.
struct WaqarPageTurn: Equatable {
    let from: Int
    /// nil when there is no page on that side.
    let to: Int?
    let forward: Bool
    /// Tapped, so it turns by itself; a pulled page waits for the finger.
    let isTap: Bool

    init(from: Int, forward: Bool, isTap: Bool) {
        let target = from + (forward ? 1 : -1)
        self.from = from
        self.to = (1...604).contains(target) ? target : nil
        self.forward = forward
        self.isTap = isTap
    }

    var pages: [Int] { [from] + (to.map { [$0] } ?? []) }

    /// Where a page is, in widths from its place, when `shift` of the turn is done.
    func place(of page: Int, shift: CGFloat) -> CGFloat {
        (page == from ? shift : shift - 1) * (forward ? 1 : -1)
    }
}
