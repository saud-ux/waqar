import CoreText
import SwiftUI
import UIKit

/// A whole page of the mushaf drawn small: on the shelf and in the khatma (owner, 2026-12-20). The text is the official
/// one, laid out once for a page of this shape and then scaled. Its paper stays cream in every look (D31).
struct WaqarMushafLeaf: View {
    @EnvironmentObject private var library: WaqarQuranLibrary
    @Environment(\.displayScale) private var displayScale
    let page: Int
    let width: CGFloat
    var focus: WaqarVerseKey?

    static func height(forWidth width: CGFloat) -> CGFloat { width * WaqarMushafPrinter.size.height / WaqarMushafPrinter.size.width }

    var body: some View {
        Image(uiImage: WaqarMushafPrinter.image(page: page, focus: focus, width: width, scale: displayScale, library: library))
            .resizable()
            .frame(width: width, height: Self.height(forWidth: width))
            .accessibilityHidden(true)
    }
}

/// A number in the mushaf's own verse mark (owner, 2026-12-20, look «ج»). The official font joins the mark and the
/// digits after it into one sign; it is placed by its own edges, so none of it is cut.
struct WaqarVerseSeal: View {
    let number: Int
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 46
    private static let gold = Color(light: 0x8A6224, dark: 0xD9B56E)

    var body: some View {
        Outline(sign: "\u{06DD}" + String(String.UnicodeScalarView(String(number).unicodeScalars.compactMap { Unicode.Scalar($0.value + 0x0630) })))
            .fill(Self.gold)
            .frame(width: min(side, 64), height: min(side, 64))
            .accessibilityHidden(true)
    }

    private struct Outline: Shape {
        let sign: String
        /// Digits: a right-to-left screen must not mirror them.
        var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }

        func path(in rect: CGRect) -> Path {
            let font = UIFont(name: WaqarQuranLibrary.fontName, size: 100) ?? UIFont.systemFont(ofSize: 100)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: sign, attributes: [.font: font]))
            let outline = CGMutablePath()
            for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
                let count = CTRunGetGlyphCount(run)
                var glyphs = [CGGlyph](repeating: 0, count: count)
                var places = [CGPoint](repeating: .zero, count: count)
                CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
                CTRunGetPositions(run, CFRange(location: 0, length: 0), &places)
                for (glyph, place) in zip(glyphs, places) {
                    guard let shape = CTFontCreatePathForGlyph(font as CTFont, glyph, nil) else { continue }
                    outline.addPath(shape, transform: CGAffineTransform(translationX: place.x, y: place.y))
                }
            }
            let edges = outline.boundingBoxOfPath
            guard edges.width > 0, edges.height > 0 else { return Path() }
            let fit = min(rect.width / edges.width, rect.height / edges.height)
            // A glyph's path goes up where the screen goes down.
            return Path(outline).applying(CGAffineTransform(translationX: -edges.midX, y: -edges.midY)
                .concatenating(CGAffineTransform(scaleX: fit, y: -fit))
                .concatenating(CGAffineTransform(translationX: rect.midX, y: rect.midY)))
        }
    }
}
