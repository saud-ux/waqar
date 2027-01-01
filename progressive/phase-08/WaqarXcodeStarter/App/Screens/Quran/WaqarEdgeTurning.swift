import Observation
import SwiftUI

/// What moves while pages turn. Only the small views below read it, so no page is drawn again for every movement of the
/// finger.
@Observable
final class WaqarPageRoll {
    /// How far the pages are from the open one's place, in pages: above 0 the next page comes in from the left.
    var moved: CGFloat = 0
    /// Where the pages and the finger were when it took them.
    @ObservationIgnored var held: CGFloat = 0
    @ObservationIgnored var grip: CGFloat = 0
    @ObservationIgnored var isHeld = false
    /// When the finger last moved.
    @ObservationIgnored var lastMove = Date.distantPast
    /// The touch that does not turn pages: it went up or down.
    @ObservationIgnored var ignoredTouch: CGPoint?
    /// The page coming to rest: where it was let go, how fast, and when.
    @ObservationIgnored private var rest: (from: Double, speed: Double, since: Date)?

    func comesToRest(from: CGFloat, speed: CGFloat) { rest = (Double(from), Double(speed), .now) }

    /// Where the pages are on the screen now, also while they come to rest.
    func takeHold() -> CGFloat {
        defer { rest = nil }
        guard let rest else { return moved }
        let time = Date.now.timeIntervalSince(rest.since)
        return time > 0.8 ? 0 : CGFloat(WaqarEdgePull.resting(from: rest.from, speed: rest.speed, time: max(time, 0)))
    }
}

/// Puts a page where the turn has it, without drawing it again. `place` is 0 for the open page, 1 for the next one and -1
/// for the one before.
struct WaqarRollingPage: ViewModifier {
    let roll: WaqarPageRoll
    let place: Int
    let width: CGFloat

    func body(content: Content) -> some View {
        content.modifier(Sideways(x: (roll.moved - CGFloat(place)) * (width + WaqarEdgePull.gap)).ignoredByLayout())
    }

    /// Always in screen directions, whatever the language.
    private struct Sideways: GeometryEffect {
        var x: CGFloat
        var animatableData: CGFloat {
            get { x }
            set { x = newValue }
        }
        func effectValue(size: CGSize) -> ProjectionTransform {
            ProjectionTransform(CGAffineTransform(translationX: x, y: 0))
        }
    }
}
