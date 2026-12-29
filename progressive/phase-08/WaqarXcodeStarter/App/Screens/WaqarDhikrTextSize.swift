import CoreGraphics

/// D182 (owner, 2026-12-02, «د»): every dhikr shows in full on its page. By default (the control reads «تكبير») a dhikr
/// that does not fit is drawn a little smaller, one step at a time, until the whole of it fits; a
/// short one keeps the normal size. «أ+» / «أ−» beside «الذكر n/m» choose a larger fixed size
/// instead, kept for every dhikr and remembered; a long dhikr then scrolls on its page.
/// Kept free of SwiftUI so the steps are tested on their own.
enum WaqarDhikrTextSize {
    /// The choices of «أ−» / «أ+», as a factor of the normal text size. Level 0 is no enlargement.
    static let levels: [CGFloat] = [1, 1.12, 1.25, 1.45]
    /// The sizes fitting tries, largest first; the first at which the dhikr fits is used.
    static let fitScales: [CGFloat] = [1, 0.94, 0.88, 0.82, 0.76, 0.7, 0.65, 0.6]
    /// D282: with its meaning under it, the Arabic gives way this much and no more to show both whole.
    static let meaningScales: [CGFloat] = [1, 0.94, 0.88, 0.82]
    /// Never smaller than this: a dhikr that does not fit even here scrolls at this size.
    static var minimumScale: CGFloat { fitScales[fitScales.count - 1] }

    static let fitLevel = 0
    static var largestLevel: Int { levels.count - 1 }

    static func clamped(_ level: Int) -> Int { min(max(level, fitLevel), largestLevel) }

    /// The size a level shows (for level 0, the size before any fitting).
    static func scale(forLevel level: Int) -> CGFloat { levels[clamped(level)] }

    /// The level's size as a whole percentage, e.g. 112 for «١١٢٪»; nil for level 0, which reads «تكبير».
    static func percent(forLevel level: Int) -> Int? {
        let level = clamped(level)
        return level == fitLevel ? nil : Int((levels[level] * 100).rounded())
    }
}
