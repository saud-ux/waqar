import CoreText
import SwiftUI
import UIKit
import WaqarPresentationCore
import WaqarQuranCore

/// Draws a page word by word with the official font. No word is ever stretched, so every mark stays on its letter.
enum WaqarMushafPrinter {
    /// The page all small ones are scaled from, with its margins.
    static let size = CGSize(width: 400, height: 587)
    static let margin: CGFloat = 17
    static let band: CGFloat = 34

    @MainActor private static let images: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 24
        return cache
    }()

    /// The small page's own paper and frame; its words and marks are `WaqarReaderInk.paper` in every look.
    private static let paper = color(0xFBF6E9)
    private static let paperEdge = color(0xE3D2A6)

    /// Widths at size 1, measured at 100.
    static let font = WaqarMushaf.Font(space: wide(" ")) { wide($0) }

    private static func wide(_ text: String) -> Double {
        CTLineGetTypographicBounds(line(text, size: 100, color: .black), nil, nil, nil) / 100
    }

    @MainActor static func sheet(page: Int, library: WaqarQuranLibrary) -> WaqarMushaf.Sheet {
        WaqarMushaf.sheet(library.page(page), font: font, hasBasmala: { library.shouldShowBasmalaHeading(beforeSurah: $0) },
                          width: size.width - 2 * margin, height: size.height - 2 * band)
    }

    @MainActor static func image(page: Int, focus: WaqarVerseKey?, width: CGFloat, scale: CGFloat, library: WaqarQuranLibrary) -> UIImage {
        let key = "\(page)-\(focus?.anchorID ?? "")-\(width)-\(scale)" as NSString
        if let image = images.object(forKey: key) { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = max(scale, 1)
        format.opaque = true
        let small = width / size.width
        let image = UIGraphicsImageRenderer(size: CGSize(width: width, height: size.height * small), format: format).image { canvas in
            canvas.cgContext.scaleBy(x: small, y: small)
            draw(page: page, focus: focus, library: library, in: canvas.cgContext)
        }
        if library.isAvailable { images.setObject(image, forKey: key) }
        return image
    }

    @MainActor private static func draw(page: Int, focus: WaqarVerseKey?, library: WaqarQuranLibrary, in context: CGContext) {
        paper.setFill()
        UIRectFill(CGRect(origin: .zero, size: size))
        let frame = UIBezierPath(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 9.5, dy: 9.5), cornerRadius: 12)
        frame.lineWidth = 1.5
        paperEdge.setStroke()
        frame.stroke()
        let number = NSAttributedString(string: WaqarArabic.digits(page), attributes: [
            .font: UIFont.systemFont(ofSize: 13.5, weight: .medium), .foregroundColor: color(0x8A7A58),
        ])
        let numberSize = number.size()
        number.draw(at: CGPoint(x: (size.width - numberSize.width) / 2, y: size.height - 14 - numberSize.height))

        let laidOut = sheet(page: page, library: library)
        guard let screen = laidOut.screens.first else { return }
        context.translateBy(x: margin, y: band)
        draw(screen, size: laidOut.size, focus: focus, width: size.width - 2 * margin, library: library, in: context)
    }

    /// One screenful of a page, `width` wide without its margins, from the context's origin: the same marks in the
    /// reader, on the shelf and in the khatma. Needs a UIKit context, as in an image renderer. `colours` are the
    /// reader's for its look (D256); the small pages give none and stay cream paper.
    /// With `isPrinted` (D299) the surah's name and the basmala fit the print's line, as `WaqarMadinahPrint` draws them.
    @MainActor static func draw(_ screen: WaqarMushaf.Screen, size: Double, focus: WaqarVerseKey?, width inside: CGFloat,
                                library: WaqarQuranLibrary, colours: WaqarReaderInk = .paper, tajweedPage: Int? = nil, isPrinted: Bool = false,
                                in context: CGContext) {
        let text = CGFloat(size)
        let ink = colours.ui(\.verse)
        // On the print's lines the marks have the verses' ink, as in the print (D299).
        let markGold = isPrinted ? ink : colours.ui(\.mark)
        if let focus {
            colours.ui(\.highlight).withAlphaComponent(colours.highlightAlpha).setFill()
            let key = WaqarMushaf.Key(surah: focus.surah, ayah: focus.ayah)
            let pad = size * 0.13
            marked(screen.boxes(for: key, height: screen.pitch).map {
                CGRect(x: $0.left - pad, y: $0.top, width: $0.right - $0.left + 2 * pad, height: $0.bottom - $0.top)
            }, radius: text * 0.35).fill()
        }
        for heading in screen.headings {
            surahPlaque(library.mushafTitle(heading.surah), middle: heading.middle, width: inside, height: heading.height,
                        text: isPrinted ? CGFloat(heading.height) * 0.47 : text * 0.98,
                        colours: colours, in: context)
        }
        for middle in screen.basmalas {
            centred(library.basmalaHeading ?? "", width: inside, middle: middle, size: isPrinted ? min(CGFloat(screen.pitch) / 1.95, text * 1.1) : text,
                    room: isPrinted ? inside * 0.8 : inside, color: ink, in: context)
        }
        if let tajweedPage {
            WaqarTajweedColours.each(screen, page: library.page(tajweedPage)) { piece, word in
                let squeeze = CGFloat(piece.squeeze)
                if let word {
                    put(piece.text, word, left: piece.left, middle: piece.middle, size: text, squeeze: squeeze, colours: colours, in: context)
                } else {
                    put(piece.text, left: piece.left, middle: piece.middle, size: text, squeeze: squeeze, color: piece.isMark ? markGold : ink, in: context)
                }
            }
            return
        }
        for piece in screen.pieces {
            put(piece.text, left: piece.left, middle: piece.middle, size: text, color: piece.isMark ? markGold : ink, in: context)
        }
    }

    // MARK: - Words

    private static func line(_ text: String, size: CGFloat, color: UIColor) -> CTLine {
        let paragraph = NSMutableParagraphStyle()
        paragraph.baseWritingDirection = .rightToLeft
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            .font: UIFont(name: WaqarQuranLibrary.fontName, size: size) ?? UIFont.systemFont(ofSize: size),
            .paragraphStyle: paragraph,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color.cgColor,
        ]))
    }

    /// `middle` is the middle of the line; the script rises more above its baseline than it falls below it.
    /// The drawing space is turned upright around the word's baseline and the text matrix is left as it is, as when
    /// UIKit draws text (owner, 2026-12-23, page 282: words at different heights). With a flipped text matrix the
    /// font's joined letters, which climb from the last one, were placed off their line; the older reader, a text
    /// view, never flipped it and was right.
    private static func put(_ text: String, left: CGFloat, middle: CGFloat, size: CGFloat, squeeze: CGFloat = 1, color: UIColor,
                            in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: left, y: middle + 0.267 * size)
        context.scaleBy(x: squeeze, y: -1)
        context.textMatrix = .identity
        context.textPosition = .zero
        CTLineDraw(line(text, size: size, color: color), context)
    }

    /// D273: the same word with its tajweed colours. It is shaped once, whole, so the letters join and climb as they always
    /// do, and each glyph is drawn in its own letter's colour, the ink first: a coloured mark may lie over its neighbour.
    private static func put(_ text: String, _ word: WaqarTajweedColours.Word, left: CGFloat, middle: CGFloat, size: CGFloat, squeeze: CGFloat = 1,
                            colours: WaqarReaderInk, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: left, y: middle + 0.267 * size)
        context.scaleBy(x: squeeze, y: -1)
        context.textMatrix = .identity
        let shaped = glyphs(text, apart: word.apart, size: size)
        for code in Set(word.letters).sorted(by: { ($0 == WaqarTajweedColours.none ? 0 : 1, $0) < ($1 == WaqarTajweedColours.none ? 0 : 1, $1) }) {
            context.setFillColor(WaqarTajweedColours.color(code, colours: colours).cgColor)
            for shape in shaped where word.letters[min(shape.letter, word.letters.count - 1)] == code {
                var glyph = shape.glyph, place = shape.place
                CTFontDrawGlyphs(shape.font, &glyph, &place, 1, context)
            }
        }
    }

    struct Shape {
        let font: CTFont
        let glyph: CGGlyph
        let place: CGPoint
        /// The UTF-16 unit it is drawn for.
        let letter: Int
    }

    /// A word's glyphs in their places. `apart` turns the font's ligatures off, for the Name of Allah.
    static func glyphs(_ text: String, apart: Bool, size: CGFloat) -> [Shape] {
        var font = (UIFont(name: WaqarQuranLibrary.fontName, size: size) ?? UIFont.systemFont(ofSize: size)) as CTFont
        if apart {
            let off = ["liga", "clig", "calt"].map { [kCTFontOpenTypeFeatureTag: $0, kCTFontOpenTypeFeatureValue: 0] as [CFString: Any] }
            let features = CTFontDescriptorCreateWithAttributes([kCTFontFeatureSettingsAttribute: off] as CFDictionary)
            font = CTFontCreateCopyWithAttributes(font, size, nil, features)
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.baseWritingDirection = .rightToLeft
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font, .paragraphStyle: paragraph,
        ]))
        var shapes: [Shape] = []
        for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var places = [CGPoint](repeating: .zero, count: count)
            var letters = [CFIndex](repeating: 0, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &places)
            CTRunGetStringIndices(run, CFRange(location: 0, length: 0), &letters)
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let used = attributes[kCTFontAttributeName as String].map { $0 as! CTFont } ?? font
            for index in 0..<count { shapes.append(Shape(font: used, glyph: glyphs[index], place: places[index], letter: letters[index])) }
        }
        return shapes
    }

    /// In the middle of `width`, and smaller when it would be wider than `room`.
    static func centred(_ text: String, width: CGFloat, middle: CGFloat, size: CGFloat, room: CGFloat, color: UIColor, in context: CGContext) {
        let natural = CGFloat(wide(text))
        guard natural > 0 else { return }
        let fitted = min(size, room / natural)
        put(text, left: (width - natural * fitted) / 2, middle: middle, size: fitted, color: color, in: context)
    }

    // MARK: - Marks

    /// One shape over a verse's lines: a corner is round only where the line above or below does not go on.
    static func marked(_ lines: [CGRect], radius: CGFloat) -> UIBezierPath {
        let path = UIBezierPath()
        for (index, line) in lines.enumerated() {
            func isRound(_ x: CGFloat, _ next: CGRect?) -> Bool { next.map { x < $0.minX - 1 || x > $0.maxX + 1 } ?? true }
            let above = index > 0 ? lines[index - 1] : nil
            let below = index + 1 < lines.count ? lines[index + 1] : nil
            var corners: UIRectCorner = []
            if isRound(line.minX, above) { corners.insert(.topLeft) }
            if isRound(line.maxX, above) { corners.insert(.topRight) }
            if isRound(line.minX, below) { corners.insert(.bottomLeft) }
            if isRound(line.maxX, below) { corners.insert(.bottomRight) }
            path.append(UIBezierPath(roundedRect: line, byRoundingCorners: corners, cornerRadii: CGSize(width: radius, height: radius)))
        }
        return path
    }

    /// The surah's name between two ornaments, as on mushaf headings.
    static func surahPlaque(_ title: String, middle: CGFloat, width: CGFloat, height: CGFloat, text: CGFloat,
                                    colours: WaqarReaderInk, in context: CGContext) {
        let plaque = colours.ui(\.plaque)
        let gold = colours.ui(\.gold)
        let forest = colours.ui(\.plaqueTitle)
        let box = CGRect(x: 0, y: middle - height / 2, width: width, height: height)
        let edge = UIBezierPath(cgPath: WaqarSurahPlaque(inset: 1).path(in: box).cgPath)
        plaque.setFill()
        edge.fill()
        gold.setStroke()
        edge.lineWidth = 1.5
        edge.stroke()
        let inner = UIBezierPath(cgPath: WaqarSurahPlaque(inset: 5).path(in: box).cgPath)
        forest.withAlphaComponent(0.7).setStroke()
        inner.lineWidth = 0.8
        inner.stroke()

        gold.setFill()
        gold.setStroke()
        for (x, way) in [(CGFloat(23), CGFloat(1)), (width - 23, -1)] {
            for angle in 0..<4 {
                context.saveGState()
                context.translateBy(x: x, y: middle)
                context.rotate(by: .pi / 2 * CGFloat(angle))
                let petal = UIBezierPath()
                petal.move(to: .zero)
                petal.addQuadCurve(to: CGPoint(x: 0, y: -9), controlPoint: CGPoint(x: 3.4, y: -3.6))
                petal.addQuadCurve(to: .zero, controlPoint: CGPoint(x: -3.4, y: -3.6))
                petal.fill()
                context.restoreGState()
            }
            let from = x + way * 14
            let drop = UIBezierPath()
            drop.move(to: CGPoint(x: from, y: middle))
            drop.addLine(to: CGPoint(x: from + way * 3, y: middle - 3))
            drop.addLine(to: CGPoint(x: from + way * 6, y: middle))
            drop.addLine(to: CGPoint(x: from + way * 3, y: middle + 3))
            drop.close()
            drop.fill()
            let line = UIBezierPath()
            line.move(to: CGPoint(x: from + way * 8, y: middle))
            line.addLine(to: CGPoint(x: from + way * (8 + max(6, width * 0.08)), y: middle))
            line.lineWidth = 1
            line.stroke()
        }
        centred(title, width: width, middle: middle, size: text, room: width * 0.62, color: forest, in: context)
    }

    private static func color(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// The surah-name plaque: a rectangle whose four corners are scooped inward, as on mushaf headings.
struct WaqarSurahPlaque: InsettableShape {
    var inset: CGFloat = 0

    func inset(by amount: CGFloat) -> WaqarSurahPlaque {
        WaqarSurahPlaque(inset: inset + amount)
    }

    func path(in rect: CGRect) -> Path {
        let box = rect.insetBy(dx: inset, dy: inset)
        let scoop = min(box.height * 0.3, 14)
        var path = Path()
        path.move(to: CGPoint(x: box.minX + scoop, y: box.minY))
        path.addLine(to: CGPoint(x: box.maxX - scoop, y: box.minY))
        path.addArc(center: CGPoint(x: box.maxX, y: box.minY), radius: scoop,
                    startAngle: .degrees(180), endAngle: .degrees(90), clockwise: true)
        path.addLine(to: CGPoint(x: box.maxX, y: box.maxY - scoop))
        path.addArc(center: CGPoint(x: box.maxX, y: box.maxY), radius: scoop,
                    startAngle: .degrees(270), endAngle: .degrees(180), clockwise: true)
        path.addLine(to: CGPoint(x: box.minX + scoop, y: box.maxY))
        path.addArc(center: CGPoint(x: box.minX, y: box.maxY), radius: scoop,
                    startAngle: .degrees(0), endAngle: .degrees(270), clockwise: true)
        path.addLine(to: CGPoint(x: box.minX, y: box.minY + scoop))
        path.addArc(center: CGPoint(x: box.minX, y: box.minY), radius: scoop,
                    startAngle: .degrees(90), endAngle: .degrees(0), clockwise: true)
        path.closeSubpath()
        return path
    }
}
