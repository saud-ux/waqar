import CoreGraphics
import Foundation

/// A verse's four tools (owner, 2026-12-19, «ز — حول إصبعك», D214), from left to right.
enum WaqarVerseTool: String, CaseIterable {
    case save, bookmark, listen, copy
}

/// Where the four circles stand: an arc around the finger, above it, or below it near the top of the screen. All in
/// points. Android's `VerseRing` has the same sums.
enum WaqarVerseRingPlaces {
    static let circle: CGFloat = 64
    private static let reach: CGFloat = 100
    /// From a circle's middle to the side of the screen, at the least.
    private static let keep: CGFloat = 64 / 2 + 4

    /// The middles of the circles, from left to right.
    static func places(finger: CGPoint, width: CGFloat, height: CGFloat, count: Int = WaqarVerseTool.allCases.count) -> [CGPoint] {
        let arc: [CGPoint] = (0..<count).map { index in
            let angle = Double(-90 - 21 * (count - 1) + index * 42) * Double.pi / 180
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
