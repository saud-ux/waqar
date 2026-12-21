import Observation
import SwiftUI
import WaqarPresentationCore

/// What moves while a page turns. Only the small views below read it, so the mushaf's text is not set
/// again for every movement of the finger.
@Observable
final class WaqarPagePull {
    /// 0 shows the page that was open, 1 the one it turns to.
    var shift: CGFloat = 0
    var filled: CGFloat = 0
    var isHeld = false
    /// The edge under the finger: true for the next page's.
    var pressedEdge: Bool?
    /// The touch that does not turn pages: it scrolls, or it began while a page was settling.
    @ObservationIgnored var ignoredTouch: CGPoint?
}

/// Puts a page where the turn has it, without setting its text again.
struct WaqarTurningPage: ViewModifier {
    let pull: WaqarPagePull
    let turn: WaqarPageTurn?
    let page: Int
    let width: CGFloat

    func body(content: Content) -> some View {
        let place = turn.map { $0.place(of: page, shift: pull.shift) } ?? 0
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

/// The handles at the two edges, and the ring that fills while a page is pulled.
struct WaqarEdgeMarks: View {
    let pull: WaqarPagePull
    let turn: WaqarPageTurn?
    let page: Int

    private static let forest = Color(hex: 0x254D32)

    var body: some View {
        HStack(spacing: 0) {
            handle(forward: true).opacity(page < 604 ? 1 : 0)
            Spacer(minLength: 0)
            handle(forward: false).opacity(page > 1 ? 1 : 0)
        }
        .frame(maxHeight: .infinity)
        .overlay(alignment: turn?.forward == false ? .trailing : .leading) {
            if pull.isHeld, let turn, let target = turn.to { ring(target, forward: turn.forward) }
        }
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func handle(forward: Bool) -> some View {
        let inner: CGFloat = 12
        return Image(systemName: forward ? "chevron.left" : "chevron.right")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color(hex: 0xE3C995))
            .frame(width: 18, height: 74)
            .background(Self.forest.opacity(0.94), in: UnevenRoundedRectangle(
                topLeadingRadius: forward ? 0 : inner, bottomLeadingRadius: forward ? 0 : inner,
                bottomTrailingRadius: forward ? inner : 0, topTrailingRadius: forward ? inner : 0))
            .offset(x: pull.pressedEdge == forward ? (forward ? 4 : -4) : 0)
            .animation(.easeOut(duration: 0.16), value: pull.pressedEdge)
    }

    /// Slides in from the edge the page comes from, with that page's number.
    private func ring(_ target: Int, forward: Bool) -> some View {
        let full = pull.filled >= 1
        let t = min(pull.filled * 1.6, 1)
        let slide = -70 + 84 * (t * t * (3 - 2 * t))
        return ZStack {
            Circle().fill(full ? Self.forest : Color(hex: 0xFFFAF3))
            Circle().stroke(Color(hex: 0xE7DFD1), lineWidth: 4).padding(5)
            Circle().trim(from: 0, to: min(pull.filled, 1))
                .stroke(Color(hex: 0xB5873F), lineWidth: 4)
                .rotationEffect(.degrees(-90))
                .padding(5)
            Text(verbatim: WaqarArabic.digits(target))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(full ? Color(hex: 0xFFF8EA) : Self.forest)
        }
        .frame(width: 66, height: 66)
        .shadow(color: .black.opacity(0.22), radius: 10, y: 6)
        .offset(x: forward ? slide : -slide)
    }
}

/// The invisible tap area at an edge; its handle moves while it is pressed.
struct WaqarEdgeButtonStyle: ButtonStyle {
    let pull: WaqarPagePull
    let forward: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.onChange(of: configuration.isPressed) { _, isPressed in
            pull.pressedEdge = isPressed ? forward : nil
        }
    }
}
