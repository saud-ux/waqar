#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// A verse's tools (owner, 2026-12-19, «ز — حول إصبعك», D214), from left to right. D282: «التفسير» in the middle, at the
/// top of the arc.
public enum WaqarVerseTool: String, CaseIterable, Sendable {
    case save, bookmark, tafsir, listen, copy
}

/// Where the circles stand: an arc around the finger, above it, or below it near the top of the screen. All in
/// points. Android's `VerseRing` has the same sums. Five circles stand a little farther out and closer in angle than
/// four do, so that they neither touch nor leave a screen 320 points wide.
public enum WaqarVerseRingPlaces {
    public static let circle: CGFloat = 64
    /// From a circle's middle to the side of the screen, at the least.
    private static let keep: CGFloat = 64 / 2 + 4

    private static func arc(_ count: Int) -> (reach: CGFloat, step: Double) { count > 4 ? (118, 35) : (100, 42) }

    /// The middles of the circles, from left to right.
    public static func places(finger: CGPoint, width: CGFloat, height: CGFloat, count: Int = WaqarVerseTool.allCases.count) -> [CGPoint] {
        let (reach, step) = arc(count)
        let arc: [CGPoint] = (0..<count).map { index in
            let angle = (-90 - step / 2 * Double(count - 1) + Double(index) * step) * Double.pi / 180
            return CGPoint(x: reach * CGFloat(cos(angle)), y: reach * CGFloat(sin(angle)))
        }
        let rise = -(arc.map(\.y).min() ?? 0)
        let isAbove = finger.y - rise >= keep
        let x = between(finger.x, keep - (arc.first?.x ?? 0), width - keep - (arc.last?.x ?? 0))
        let y = isAbove ? between(finger.y, keep + rise, height - keep) : between(finger.y, keep, height - keep - rise)
        return arc.map { CGPoint(x: x + $0.x, y: isAbove ? y + $0.y : y - $0.y) }
    }

    /// `most` gives way when a screen is too small for both.
    private static func between(_ value: CGFloat, _ least: CGFloat, _ most: CGFloat) -> CGFloat {
        max(min(value, most), least)
    }
}

/// D282: where a verse's card stands (design 1): above the verse or below it, whichever side has the room, with a small
/// pointer toward it. All in points of the reader's page.
public struct WaqarVerseCardPlace: Equatable, Sendable {
    public static let side: CGFloat = 14
    public static let gap: CGFloat = 14
    public static let corner: CGFloat = 22
    /// The pointer's own height and half its width.
    public static let pointer = CGSize(width: 11, height: 9)
    /// The card takes at most this much of the page; more text scrolls inside it.
    public static let share: CGFloat = 0.55
    /// Under this the switch, two lines and the credit do not fit, and the card may cover the verse.
    public static let least: CGFloat = 190

    public let isAbove: Bool
    /// The card's side toward the verse: its bottom when it is above, its top when below.
    public let edge: CGFloat
    /// The most the card may grow.
    public let maxHeight: CGFloat
    /// The pointer's middle, from the card's left side; nil when the card had to cover the verse.
    public let pointerX: CGFloat?

    /// `first` and `last` are the verse's first and last lines on the page (left, top, right, bottom); `top` and `bottom`
    /// are what the card keeps clear at the page's ends. The side does not follow the text's length, so changing the
    /// tafsir never moves the card across the verse.
    public static func place(first: CGRect, last: CGRect, width: CGFloat, height: CGFloat, top: CGFloat = 8, bottom: CGFloat = 8) -> WaqarVerseCardPlace {
        let most = max(height * share, least)
        let above = first.minY - gap - top
        let below = height - bottom - last.maxY - gap
        let isAbove = above >= most || (below < most && above >= below)
        let room = isAbove ? above : below
        let line = isAbove ? first : last
        guard room >= least else {
            // A verse that fills the page: the card stands at the page's end and covers some of it.
            let tall = min(most, height - top - bottom)
            return WaqarVerseCardPlace(isAbove: isAbove, edge: isAbove ? min(top + tall, height - bottom) : max(height - bottom - tall, top),
                                       maxHeight: tall, pointerX: nil)
        }
        let card = width - 2 * side
        let clear = corner + pointer.width
        let x = min(max(line.midX - side, clear), max(card - clear, clear))
        return WaqarVerseCardPlace(isAbove: isAbove, edge: isAbove ? first.minY - gap : last.maxY + gap, maxHeight: min(most, room), pointerX: x)
    }

    /// The height the scrolling text takes: its own when it fits, else what the switch and the credit leave.
    public func textHeight(wanted: CGFloat, others: CGFloat) -> CGFloat { min(max(wanted, 20), max(maxHeight - others, 44)) }
}
