import Observation
import SwiftUI

/// The number under the page while it changes (owner, 2026-12-19, choice «ج», D213): it grows, and gold wipes the old
/// number away from the side the new page comes from. It stays large for a moment, then goes back to its place.
/// The reader moves it after a turn; a finger that pulls the page leads it.
@Observable
final class WaqarPageNumber {
    /// The numbers that change, or nil when the number of the open page is simply shown.
    struct Change: Equatable {
        let id: Int
        let from: String
        let to: String
        let forward: Bool
    }

    var change: Change?
    /// How much of the new number shows, and how far the number has grown: 0 to 1.
    var shown: CGFloat = 0
    var grown: CGFloat = 0
    @ObservationIgnored private var count = 0

    /// How long the new number stays large.
    static let stays: TimeInterval = 0.7

    func begin(from: String, to: String, forward: Bool) {
        count += 1
        change = Change(id: count, from: from, to: to, forward: forward)
        shown = 0
        grown = 0
    }

    /// The finger leads it; only a pull that will turn the page shows the whole new number.
    func follow(_ filled: CGFloat) {
        shown = filled >= 1 ? 1 : max(filled, 0) * 0.94
        let grow = min(max(filled * 1.7, 0), 1)
        grown = grow * grow * (3 - 2 * grow)
    }
}

/// Under the page: its number between two gold arrows (owner, 2026-12-19, choice «هـ», D213). The edges themselves stay
/// empty, and still turn the page when tapped.
struct WaqarPageFoot: View {
    let label: String
    let number: WaqarPageNumber
    let hasNext: Bool
    let hasPrevious: Bool
    let onTurn: (Bool) -> Void

    /// The number is laid out at its large size and drawn at half of it at rest, so it stays sharp as it grows.
    private static let large: CGFloat = 48
    private static let gold = Color(hex: 0xB5873F)
    private static let paper = Color(hex: 0xFBF6E9)

    var body: some View {
        let change = number.change
        // A page on several screens has «42 · 1/2» for its number, which needs more room.
        let isWide = max(label.count, change?.from.count ?? 0, change?.to.count ?? 0) > 3
        let wide: CGFloat = isWide ? 168 : 104
        let grown = number.grown
        ZStack(alignment: .bottom) {
            Self.paper
                .frame(height: WaqarMushafPages.band)
                .allowsHitTesting(false)
            if hasNext { arrow(forward: true).offset(x: -(isWide ? 108 : 80)) }
            if hasPrevious { arrow(forward: false).offset(x: isWide ? 108 : 80) }
            ZStack {
                figure(change?.from ?? label, color: Color(hex: 0x4E4637), fill: Color(hex: 0xFFFAF3))
                if let change {
                    figure(change.to, color: .white, fill: Self.gold)
                        .mask(alignment: change.forward ? .leading : .trailing) {
                            Rectangle().frame(width: wide * number.shown)
                        }
                }
            }
            .frame(width: wide, height: Self.large)
            .compositingGroup()
            .shadow(color: Color.black.opacity(0.22 * Double(grown)), radius: 6 * grown, y: 3 * grown)
            .scaleEffect(0.5 + 0.5 * grown)
            .offset(y: Self.large / 2 - WaqarMushafPages.band / 2 - 24 * grown)
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity)
        .frame(height: WaqarMushafPages.band, alignment: .bottom)
        // Screen directions, whatever the language: the next page is on the left.
        .environment(\.layoutDirection, .leftToRight)
        .dynamicTypeSize(.large)
        // A screen reader has the edges for this, and the page's number in the line above it.
        .accessibilityHidden(true)
    }

    private func arrow(forward: Bool) -> some View {
        Chevron(pointsLeft: forward)
            .stroke(Self.gold, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            .frame(width: 54, height: WaqarMushafPages.band)
            .frame(width: 54, height: 44, alignment: .bottom)
            .contentShape(Rectangle())
            .onTapGesture { onTurn(forward) }
    }

    private func figure(_ text: String, color: Color, fill: Color) -> some View {
        let size: CGFloat = text.count > 3 ? 26 : 32
        return Text(verbatim: text)
            .font(WaqarBrandFont.time(size: size, relativeTo: .title, weight: .bold, fallback: .system(size: size, weight: .bold)))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(fill, in: Capsule())
            .overlay(Capsule().strokeBorder(Self.gold, lineWidth: 1.5))
            .clipShape(Capsule())
    }

    /// A small open arrow, «<» for the next page.
    private struct Chevron: Shape {
        let pointsLeft: Bool
        /// Drawn as it is, whatever the language.
        var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }

        func path(in rect: CGRect) -> Path {
            let x: CGFloat = pointsLeft ? 3.5 : -3.5
            var path = Path()
            path.move(to: CGPoint(x: rect.midX + x, y: rect.midY - 7))
            path.addLine(to: CGPoint(x: rect.midX - x, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.midX + x, y: rect.midY + 7))
            return path
        }
    }
}
