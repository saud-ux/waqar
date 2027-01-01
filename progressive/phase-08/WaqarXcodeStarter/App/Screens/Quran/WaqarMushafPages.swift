import UIKit
import WaqarPresentationCore
import WaqarQuranCore

/// The reader's pages laid out for one size of screen (owner, 2026-12-19, look «أ», D212): the whole page on the
/// screen, its words spread over lines that follow the screen. `width` and `height` are in points and include the
/// margins; Android's `MushafPages` does the same.
@MainActor
final class WaqarMushafPages {
    /// Beside the text, and above and below it: the surah and the juz above, the page's number below.
    nonisolated static let margin: CGFloat = WaqarMushafPrinter.margin
    nonisolated static let band: CGFloat = WaqarMushafPrinter.band

    let library: WaqarQuranLibrary
    let width: CGFloat
    let height: CGFloat
    /// The reader's text size, 1 when the page is as large as one screen allows.
    let scale: Double
    /// D299: the 1421 print whose lines and size the pages keep, for «مصحف المدينة» with the tajweed colours, and its words'
    /// places on each page whose font is here.
    let book: WaqarMadinah1421?
    private let fonts: WaqarPageFonts
    /// The fonts' revision the pages were laid out with.
    private var revision: Int
    private var sheets: [Int: WaqarMushaf.Sheet] = [:]
    private let images: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 6
        return cache
    }()

    private static var kept: WaqarMushafPages?

    /// The layout for this size, made once while the size stays.
    static func of(library: WaqarQuranLibrary, width: CGFloat, height: CGFloat, scale: Double, book: WaqarMadinah1421? = nil) -> WaqarMushafPages {
        if let pages = kept, pages.library === library, pages.width == width, pages.height == height, pages.scale == scale, pages.book === book {
            return pages
        }
        let pages = WaqarMushafPages(library: library, width: width, height: height, scale: scale, book: book)
        kept = pages
        return pages
    }

    init(library: WaqarQuranLibrary, width: CGFloat, height: CGFloat, scale: Double, book: WaqarMadinah1421? = nil,
         fonts: WaqarPageFonts? = nil) {
        self.library = library
        self.width = width
        self.height = height
        self.scale = scale
        self.book = book
        // Not a default value: those are made outside the main actor.
        let fonts = fonts ?? WaqarPageFonts.shared
        self.fonts = fonts
        revision = fonts.revision
    }

    func sheet(_ page: Int) -> WaqarMushaf.Sheet {
        if book != nil, revision != fonts.revision {
            revision = fonts.revision
            sheets.removeAll()
            images.removeAllObjects()
        }
        if let laidOut = sheets[page] { return laidOut }
        if sheets.count > 12 { sheets.removeAll() }
        let library = self.library
        let laidOut = printed(page) ?? WaqarMushaf.sheet(library.page(page), font: WaqarMushafPrinter.font,
                                        hasBasmala: { library.shouldShowBasmalaHeading(beforeSurah: $0) },
                                        width: Double(max(width - 2 * Self.margin, 1)),
                                        height: Double(max(height - 2 * Self.band, 1)), scale: scale)
        sheets[page] = laidOut
        return laidOut
    }

    private func printed(_ page: Int) -> WaqarMushaf.Sheet? {
        guard let lines = book?.page(page), !lines.isEmpty else { return nil }
        let paper = fonts.font(page: page, size: 100).map { font in
            lines.map { $0.words.map { Double(WaqarMadinahPrint.wide($0.glyphs, font: font)) / 100 } }
        }
        let inside = Double(max(width - 2 * Self.margin, 1)), tall = Double(max(height - 2 * Self.band, 1))
        return WaqarMushaf.printed(library.page(page), lines: lines.map { line in
            let kind: WaqarMushaf.PrintedLine.Kind
            switch line.kind {
            case .ayah: kind = .ayah
            case .surahName(let surah): kind = .heading(surah)
            case .basmala: kind = .basmala
            }
            return WaqarMushaf.PrintedLine(kind: kind, isCentred: line.isCentred,
                                           words: line.words.map { WaqarMushaf.Key(surah: $0.key.surah, ayah: $0.key.ayah) })
        }, font: WaqarMushafPrinter.font, width: inside, height: tall, size: WaqarMadinahLayout.size(width: inside, height: tall), paper: paper)
    }

    /// The screen a leaf shows; nil only when the mushaf could not be read.
    func screen(_ leaf: WaqarLeaf) -> WaqarMushaf.Screen? {
        let laidOut = sheet(leaf.page)
        guard !laidOut.screens.isEmpty else { return nil }
        return laidOut.screens[laidOut.screen(at: leaf.start)]
    }

    /// The number under a page; «42 · 1/2» when the page takes more than one screen.
    func label(_ leaf: WaqarLeaf) -> String {
        let laidOut = sheet(leaf.page)
        let page = WaqarArabic.digits(leaf.page)
        guard laidOut.screens.count > 1 else { return page }
        return "\(page) · \(WaqarArabic.digits(laidOut.screen(at: leaf.start) + 1))/\(WaqarArabic.digits(laidOut.screens.count))"
    }

    /// The screen after this one or before it, on this page or the next; nil at the mushaf's ends.
    func beside(_ leaf: WaqarLeaf, forward: Bool) -> WaqarLeaf? {
        let laidOut = sheet(leaf.page)
        let index = laidOut.screen(at: leaf.start) + (forward ? 1 : -1)
        if laidOut.screens.indices.contains(index) { return WaqarLeaf(page: leaf.page, start: laidOut.screens[index].start) }
        let page = leaf.page + (forward ? 1 : -1)
        guard (1...604).contains(page) else { return nil }
        return WaqarLeaf(page: page, start: forward ? 0 : (sheet(page).screens.last?.start ?? 0))
    }

    /// The leaf with the verse's first word.
    func leaf(page: Int, showing key: WaqarVerseKey?) -> WaqarLeaf {
        let verses = library.page(page)
        guard let key, verses.contains(where: { $0.surah == key.surah && $0.ayah == key.ayah }) else { return WaqarLeaf(page: page) }
        return WaqarLeaf(page: page, start: WaqarMushaf.start(of: WaqarMushaf.Key(surah: key.surah, ayah: key.ayah), in: verses))
    }

    /// The first verse that begins on the leaf, or the one that fills it.
    func firstVerse(_ leaf: WaqarLeaf) -> WaqarVerseKey? {
        screen(leaf)?.firstVerse.map { WaqarVerseKey(surah: $0.surah, ayah: $0.ayah) }
    }

    /// The name a drawn leaf is kept under. The look is part of it (D256): a page drawn in one look is never shown
    /// in another.
    static func imageKey(_ leaf: WaqarLeaf, focus: WaqarVerseKey?, displayScale: CGFloat, colours: WaqarReaderInk, tajweed: Bool = false) -> String {
        "\(leaf.page)-\(leaf.start)-\(focus?.anchorID ?? "")-\(displayScale)-\(colours.look.rawValue)\(tajweed ? "-tajweed" : "")"
    }

    /// The leaf as the look's page with its words (D256), as large as the screen. The text is the official one,
    /// word by word.
    func image(_ leaf: WaqarLeaf, focus: WaqarVerseKey?, displayScale: CGFloat, colours: WaqarReaderInk = .paper,
               tajweed: Bool = false) -> UIImage {
        // First, since a font that arrived lays the page out again.
        let laidOut = sheet(leaf.page)
        let key = Self.imageKey(leaf, focus: focus, displayScale: displayScale, colours: colours, tajweed: tajweed) as NSString
        if let image = images.object(forKey: key) { return image }
        guard width >= 1, height >= 1 else { return UIImage() }
        let format = UIGraphicsImageRendererFormat()
        format.scale = max(displayScale, 1)
        format.opaque = true
        let size = laidOut.size, isPrinted = laidOut.isPrinted
        let shown = screen(leaf)
        let inside = width - 2 * Self.margin
        let library = self.library
        let image = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { canvas in
            colours.ui(\.page).setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: width, height: height))
            guard let shown else { return }
            canvas.cgContext.translateBy(x: Self.margin, y: Self.band)
            WaqarMushafPrinter.draw(shown, size: size, focus: focus, width: inside, library: library,
                                    colours: colours, tajweedPage: tajweed ? leaf.page : nil, isPrinted: isPrinted, in: canvas.cgContext)
        }
        if library.isAvailable { images.setObject(image, forKey: key) }
        return image
    }
}
