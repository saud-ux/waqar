import SwiftUI

/// Under the page and moving with it (D296, in place of D213): the page's number in its gold border, on the right of an
/// odd page and on the left of an even one. Its colours are the reader's for the look (D256).
struct WaqarPageFoot: View {
    @Environment(\.waqarReaderInk) private var ink
    let label: String
    let page: Int

    var body: some View {
        Text(verbatim: label)
            .font(WaqarBrandFont.time(size: 15, relativeTo: .subheadline, weight: .bold, fallback: .system(size: 15, weight: .bold)))
            .foregroundStyle(ink[\.number])
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(minWidth: 54, minHeight: 26)
            .background(ink[\.card], in: Capsule())
            .overlay(Capsule().strokeBorder(ink[\.gold], lineWidth: 1.5))
            .frame(maxWidth: .infinity, alignment: WaqarEdgePull.isNumberOnTheRight(page: page) ? .trailing : .leading)
            .padding(.horizontal, 20)
            .frame(height: WaqarMushafPages.band)
            // Screen directions, whatever the language.
            .environment(\.layoutDirection, .leftToRight)
            .dynamicTypeSize(.large)
            .allowsHitTesting(false)
            // A screen reader has the page's number in the line above the page.
            .accessibilityHidden(true)
    }
}
