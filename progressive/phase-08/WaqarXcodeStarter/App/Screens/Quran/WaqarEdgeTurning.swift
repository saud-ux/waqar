import Observation
import SwiftUI

/// What moves while a page turns. Only the small views below read it, so the page is not drawn
/// again for every movement of the finger.
@Observable
final class WaqarPagePull {
    /// 0 shows the page that was open, 1 the one it turns to.
    var shift: CGFloat = 0
    var filled: CGFloat = 0
    var isHeld = false
    /// The touch that does not turn pages: it went up or down, or it began while a page was settling.
    @ObservationIgnored var ignoredTouch: CGPoint?
}

/// Puts a page where the turn has it, without drawing it again.
struct WaqarTurningPage: ViewModifier {
    let pull: WaqarPagePull
    let turn: WaqarPageTurn?
    let leaf: WaqarLeaf
    let width: CGFloat

    func body(content: Content) -> some View {
        let place = turn.map { $0.place(of: leaf, shift: pull.shift) } ?? 0
        content.modifier(Sideways(x: place * width).ignoredByLayout())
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
