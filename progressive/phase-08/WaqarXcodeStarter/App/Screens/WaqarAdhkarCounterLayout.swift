import CoreGraphics

/// D180 (owner, 2026-12-02, «د»): the adhkar counter fits the dhikr. A dhikr that fits above the
/// full counter keeps it (the 140 pt circle, the hint and «السابق»/«التالي» under it); a longer one
/// gets the counter as one bar (a 68 pt circle between «السابق» and «التالي»), which leaves the text
/// 122 pt more. The choice follows the dhikr's own height, so a larger text size moves more adhkar
/// to the bar. Kept free of SwiftUI so the rule is tested on its own.
enum WaqarAdhkarCounterLayout {
    /// The full counter's circle, and its height with the 6 pt gap and the 44 pt nav row under it.
    static let fullRing: CGFloat = 140
    static let fullHeight: CGFloat = fullRing + 6 + 44
    /// The bar's circle; the nav row sits beside it, centred on the same line.
    static let barRing: CGFloat = 68
    /// The dock's own padding above and below its content.
    static let dockPadding: CGFloat = 8 + 4
    /// Height each page keeps clear at the bottom for the dock (plus 4 pt of air).
    static let fullClearance: CGFloat = fullHeight + dockPadding + 4   // 206, as before D180
    static let barClearance: CGFloat = barRing + dockPadding + 4       // 84

    /// True when the dhikr's content (its text, notes and padding) is taller than the page leaves
    /// above the full counter, so the counter becomes a bar for that dhikr.
    static func usesBar(contentHeight: CGFloat, pageHeight: CGFloat) -> Bool {
        contentHeight > pageHeight - fullClearance + 0.5
    }

    /// Sizes inside the counter, scaled from the full 140 pt circle.
    static func scale(for ring: CGFloat) -> CGFloat { ring / fullRing }
}
