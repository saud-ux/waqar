import CoreText
import UIKit

/// D261: the reader's «مصحف المدينة» pages as the 1421 print has them, for one size of screen: fifteen lines in the
/// text's box (inside the reader's margins, between the line above the page and its number), each word in its page's
/// QPC V2 font and in the look's verse ink (D256), the marks at the verses' ends too: the fonts have one colour. The
/// surah's name is on the reader's plaque and the basmala is in the Hafs font, as stored for 1:1, each in one line's
/// slot. A page whose font is not on the phone has no print: the reader draws it as before (D253).
@MainActor
final class WaqarMadinahPrint {
    let width: CGFloat
    let height: CGFloat
    let book: WaqarMadinah1421
    let fonts: WaqarPageFonts
    private var layouts: [Int: WaqarMadinahLayout.Page] = [:]
    /// The fonts' revision the pages above were laid out with.
    private var revision: Int
    private let images: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 4
        return cache
    }()

    private static var kept: WaqarMadinahPrint?

    /// The pages for this size, made once while the size stays.
    static func of(width: CGFloat, height: CGFloat, book: WaqarMadinah1421 = .shared,
                   fonts: WaqarPageFonts? = nil) -> WaqarMadinahPrint {
        // Not a default value: those are made outside the main actor.
        let fonts = fonts ?? WaqarPageFonts.shared
        if let print = kept, print.width == width, print.height == height, print.book === book, print.fonts === fonts {
            return print
        }
        let print = WaqarMadinahPrint(width: width, height: height, book: book, fonts: fonts)
        kept = print
        return print
    }

    init(width: CGFloat, height: CGFloat, book: WaqarMadinah1421, fonts: WaqarPageFonts) {
        self.width = width
        self.height = height
        self.book = book
        self.fonts = fonts
        revision = fonts.revision
    }

    /// The text's box: the reader's margins beside it, its bands above and below.
    var inside: CGFloat { max(width - 2 * WaqarMushafPages.margin, 1) }
    var tall: CGFloat { max(height - 2 * WaqarMushafPages.band, 1) }

    /// The page as printed, or nil while its font is not on the phone (or the page data could not be read).
    func page(_ number: Int) -> WaqarMadinahLayout.Page? {
        refresh()
        if let laidOut = layouts[number] { return laidOut }
        let lines = book.page(number)
        guard !lines.isEmpty, let font = fonts.font(page: number, size: 100) else { return nil }
        let measured = lines.map { line in
            WaqarMadinahLayout.Line(kind: line.kind, isCentred: line.isCentred, words: line.words.map {
                WaqarMadinahLayout.Word(key: $0.key, width: Double(Self.wide($0.glyphs, font: font)) / 100)
            })
        }
        let laidOut = WaqarMadinahLayout.page(measured, width: Double(inside), height: Double(tall),
                                              size: WaqarMadinahLayout.size(width: Double(inside), height: Double(tall)))
        if layouts.count > 12 { layouts.removeAll() }
        layouts[number] = laidOut
        return laidOut
    }

    /// The page drawn as large as the screen, in the look's colours, or nil when it has no print yet.
    func image(_ number: Int, focus: WaqarVerseKey?, displayScale: CGFloat, colours: WaqarReaderInk,
               library: WaqarQuranLibrary) -> UIImage? {
        guard let laidOut = page(number), let font = fonts.font(page: number, size: CGFloat(laidOut.size)) else { return nil }
        let key = "\(number)-\(focus?.anchorID ?? "")-\(displayScale)-\(colours.look.rawValue)-\(revision)" as NSString
        if let image = images.object(forKey: key) { return image }
        let lines = book.page(number)
        let format = UIGraphicsImageRendererFormat()
        format.scale = max(displayScale, 1)
        format.opaque = true
        let inside = self.inside
        let image = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { canvas in
            colours.ui(\.page).setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: width, height: height))
            canvas.cgContext.translateBy(x: WaqarMushafPages.margin, y: WaqarMushafPages.band)
            Self.draw(laidOut, lines: lines, font: font, focus: focus, width: inside, library: library, colours: colours,
                      in: canvas.cgContext)
        }
        if library.isAvailable { images.setObject(image, forKey: key) }
        return image
    }

    /// Fonts came or went: what was laid out or drawn before is made again.
    private func refresh() {
        guard revision != fonts.revision else { return }
        revision = fonts.revision
        layouts.removeAll()
        images.removeAllObjects()
    }

    // MARK: - Drawing

    private static func draw(_ page: WaqarMadinahLayout.Page, lines: [WaqarMadinah1421.Line], font: CTFont,
                             focus: WaqarVerseKey?, width inside: CGFloat, library: WaqarQuranLibrary,
                             colours: WaqarReaderInk, in context: CGContext) {
        let size = CGFloat(page.size)
        let slot = CGFloat(page.slot)
        let ink = colours.ui(\.verse)
        if let focus {
            colours.ui(\.highlight).withAlphaComponent(colours.highlightAlpha).setFill()
            let pad = size * 0.1
            WaqarMushafPrinter.marked(page.boxes(for: focus).map {
                CGRect(x: $0.left - pad, y: $0.top, width: $0.right - $0.left + 2 * pad, height: $0.bottom - $0.top)
            }, radius: size * 0.35).fill()
        }
        // The fonts' words sit as high above their line as they fall below it, in the middle of the slot.
        let lift = (CTFontGetAscent(font) - CTFontGetDescent(font)) / 2
        for (row, line) in zip(page.rows, lines) {
            let middle = CGFloat(row.middle)
            switch row.kind {
            case .surahName(let surah):
                let plaque = slot * 0.86
                WaqarMushafPrinter.surahPlaque(library.mushafTitle(surah), middle: middle, width: inside, height: plaque,
                                               text: plaque * 0.47, colours: colours, in: context)
            case .basmala:
                WaqarMushafPrinter.centred(library.basmalaHeading ?? "", width: inside, middle: middle,
                                           size: min(slot / 1.95, size * 1.1), room: inside * 0.8, color: ink, in: context)
            case .ayah:
                for (placed, word) in zip(row.words, line.words) {
                    put(word.glyphs, font: font, left: CGFloat(placed.left), baseline: middle + lift, color: ink, in: context)
                }
            }
        }
    }

    private static func line(_ glyphs: String, font: CTFont, color: UIColor? = nil) -> CTLine {
        let paragraph = NSMutableParagraphStyle()
        paragraph.baseWritingDirection = .rightToLeft
        var attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            .paragraphStyle: paragraph,
        ]
        if let color { attributes[NSAttributedString.Key(kCTForegroundColorAttributeName as String)] = color.cgColor }
        return CTLineCreateWithAttributedString(NSAttributedString(string: glyphs, attributes: attributes))
    }

    /// A word's width with its own font, its marks placed by the font as on paper.
    static func wide(_ glyphs: String, font: CTFont) -> CGFloat {
        CGFloat(CTLineGetTypographicBounds(line(glyphs, font: font), nil, nil, nil))
    }

    /// Upright around the word's baseline, as the printer draws its words (owner, 2026-12-23).
    private static func put(_ glyphs: String, font: CTFont, left: CGFloat, baseline: CGFloat, color: UIColor,
                            in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: left, y: baseline)
        context.scaleBy(x: 1, y: -1)
        context.textMatrix = .identity
        context.textPosition = .zero
        CTLineDraw(line(glyphs, font: font, color: color), context)
    }
}
