import Foundation

/// The mushaf page that fits its space without scrolling (owner, 2026-12-19, look «أ»). Whole words only, spread
/// evenly over each block; the lines follow the space, so they are not the printed page's fifteen. Every length is
/// in points, and Android's `MushafPage.kt` does the same sums.
public enum WaqarMushaf {
    public struct Key: Hashable, Sendable {
        public let surah: Int
        public let ayah: Int
        public init(surah: Int, ayah: Int) { self.surah = surah; self.ayah = ayah }
    }

    /// What the font says, at size 1: the width of a word or of a verse's mark, and of the space between words.
    public struct Font {
        public let space: Double
        public let width: (String) -> Double
        public init(space: Double, width: @escaping (String) -> Double) { self.space = space; self.width = width }
    }

    /// A word or a verse's end mark in its place. `middle` is the middle of its line.
    public struct Piece: Equatable, Sendable {
        public let key: Key
        public let text: String
        public let isMark: Bool
        public let isVerseStart: Bool
        public let left: Double
        public let right: Double
        public let middle: Double
        /// How much of its width it keeps (D299).
        public var squeeze: Double = 1
    }

    public struct Box: Equatable, Sendable {
        public let left: Double
        public let top: Double
        public let right: Double
        public let bottom: Double
    }

    /// The plaque with the surah's name.
    public struct Heading: Equatable, Sendable {
        public let surah: Int
        public let middle: Double
        public let height: Double
    }

    /// One screenful. `start` is the number its first word has on the page, and `pitch` is from line to line.
    public struct Screen: Equatable, Sendable {
        public let start: Int
        public let pieces: [Piece]
        public let headings: [Heading]
        public let basmalas: [Double]
        public let pitch: Double

        /// One box for each line the verse is on, as high as `height`.
        public func boxes(for key: Key, height: Double) -> [Box] {
            var lines: [[Piece]] = []
            for piece in pieces where piece.key == key {
                if lines.last?.last?.middle == piece.middle { lines[lines.count - 1].append(piece) } else { lines.append([piece]) }
            }
            return lines.map { line in
                Box(left: line.map(\.left).min() ?? 0, top: line[0].middle - height / 2,
                    right: line.map(\.right).max() ?? 0, bottom: line[0].middle + height / 2)
            }
        }
    }

    public struct Sheet: Equatable, Sendable {
        public let size: Double
        public let screens: [Screen]
        /// Has the 1421 print's lines (D299).
        public var isPrinted = false
    }

    /// A line of the 1421 print: what it is, and the verse of each of its words.
    public struct PrintedLine: Equatable, Sendable {
        public enum Kind: Equatable, Sendable { case ayah, heading(Int), basmala }
        public let kind: Kind
        public let isCentred: Bool
        public let words: [Key]
        public init(kind: Kind, isCentred: Bool, words: [Key]) { self.kind = kind; self.isCentred = isCentred; self.words = words }
    }

    /// From one line's middle to the next, in sizes of the text. The font's tallest marks never meet.
    private static let linePitch = 1.86
    /// A surah's heading takes a little more than a line.
    private static let headingLines = 1.22
    private static let step = 0.25
    private static let rub = "\u{06DE} "

    /// `index` counts the words of the page; the end mark belongs to its verse's last word.
    private struct Word {
        let key: Key
        let index: Int
        let isVerseStart: Bool
        let text: String
        let width: Double
        let mark: String?
        let markWidth: Double
    }

    private enum Row {
        case heading(Int)
        case basmala
        case line([Word], isLast: Bool)

        var isLine: Bool { if case .line = self { return true } else { return false } }
        var lines: Double { if case .heading = self { return headingLines } else { return 1 } }
    }

    /// The text as stored, cut only at its spaces: «۞» stays with the word it comes before. The last part is the end
    /// mark. Cut by scalars, since a mark after a space joins it into one `Character`.
    static func parts(of verse: String) -> [String] {
        var parts = verse.unicodeScalars.split(separator: " ", omittingEmptySubsequences: false).map { String(String.UnicodeScalarView($0)) }
        if parts.count > 1, parts[0] + " " == rub { parts[1] = rub + parts[1]; parts.removeFirst() }
        return parts
    }

    private static func words(_ page: [WaqarVerse], font: Font) -> [Word] {
        var words: [Word] = []
        for verse in page {
            let cut = parts(of: verse.uthmaniText)
            for index in 0..<max(0, cut.count - 1) {
                let mark = index == cut.count - 2 ? cut[cut.count - 1] : nil
                words.append(Word(key: Key(surah: verse.surah, ayah: verse.ayah), index: words.count, isVerseStart: index == 0,
                                  text: cut[index], width: font.width(cut[index]), mark: mark, markWidth: mark.map(font.width) ?? 0))
            }
        }
        return words
    }

    /// The page in a box of `width` by `height`. At `scale` 1 it is as large as one screen allows; a larger scale may
    /// need more screens.
    public static func sheet(_ verses: [WaqarVerse], font: Font, hasBasmala: (Int) -> Bool,
                             width: Double, height: Double, scale: Double = 1) -> Sheet {
        // A surah's first verse starts a new block, under its heading.
        var blocks: [(heading: Int?, words: [Word])] = []
        for word in words(verses, font: font) {
            if blocks.last?.words.last?.key.surah == word.key.surah {
                blocks[blocks.count - 1].words.append(word)
            } else {
                blocks.append((word.key.ayah == 1 ? word.key.surah : nil, [word]))
            }
        }
        guard !blocks.isEmpty else { return Sheet(size: 1, screens: []) }
        let paragraphs = blocks.map { Paragraph($0.words, space: font.space) }
        func rows(_ size: Double) -> [Row] {
            var rows: [Row] = []
            for (block, paragraph) in zip(blocks, paragraphs) {
                if let surah = block.heading {
                    rows.append(.heading(surah))
                    if hasBasmala(surah) { rows.append(.basmala) }
                }
                rows += paragraph.lines(width / size)
            }
            return rows
        }
        /// The largest size that shows the whole page at once, or `smallest` when none does.
        func largest(from top: Double, smallest: Double, pitch: Double) -> Double {
            var size = top
            while size > smallest, tall(rows(size)) * size * pitch > height { size -= step }
            return max(size, smallest)
        }
        let top = max(27, width * 0.07)
        var pitch = linePitch
        var size = largest(from: top, smallest: 16.5, pitch: pitch)
        if tall(rows(size)) * size * pitch > height {
            pitch *= 0.9
            size = largest(from: top, smallest: 13, pitch: pitch)
        }
        // However large, the longest word still fits between the edges.
        size = min(size * scale, width / (paragraphs.map(\.widest).max() ?? 1))
        let line = size * pitch
        let screens = split(rows(size), room: height / line)
        // What is left of the height goes between the lines, up to a fifth more.
        let spread = screens.map { height / (tall($0) * line) }.min() ?? 1
        let stretched = line * min(max(spread, 1), 1.2)
        return Sheet(size: size, screens: screens.map { place($0, size: size, pitch: stretched, width: width, height: height, space: font.space) })
    }

    /// D299: the 1421 print's page in the Hafs font, for the tajweed colours: the print's own lines with the words of each,
    /// at `size`, the print's. With `paper`, the width of each printed word of each line at size 1, a word stands where the
    /// print has it, or as near as its neighbours let it; without it the words of a line are evenly spaced. A line the Hafs
    /// font makes wider than the page is drawn narrower, never smaller. Nil when the lines do not hold exactly the page's verses. Android's
    /// `PrintedLayout.hafs` does the same sums.
    public static func printed(_ verses: [WaqarVerse], lines: [PrintedLine], font: Font, width: Double, height: Double, size: Double,
                               paper: [[Double]]? = nil) -> Sheet? {
        struct Part { let key: Key; let text: String; let isMark: Bool; let isStart: Bool }
        let slots = 15.0, least = 0.075
        let pitch = height / slots
        var places: [Key: [Int]] = [:]
        for (index, line) in lines.enumerated() { for key in line.words { places[key, default: []].append(index) } }
        guard !verses.isEmpty, Set(places.keys) == Set(verses.map { Key(surah: $0.surah, ayah: $0.ayah) }) else { return nil }
        var parts = [[Part]](repeating: [], count: lines.count)
        for verse in verses {
            let key = Key(surah: verse.surah, ayah: verse.ayah)
            let cut = Self.parts(of: verse.uthmaniText), lineOf = places[key] ?? []
            // Two verses (15:7 and 37:130) have a space more or less than the print: counted from their end.
            for (at, text) in cut.enumerated() {
                parts[lineOf[max(0, at + lineOf.count - cut.count)]].append(Part(key: key, text: text, isMark: at == cut.count - 1, isStart: at == 0))
            }
        }
        var pieces: [Piece] = []
        var headings: [Heading] = []
        var basmalas: [Double] = []
        let top = max(0, slots - Double(lines.count)) / 2 * pitch
        for (index, line) in lines.enumerated() {
            let middle = top + (Double(index) + 0.5) * pitch
            switch line.kind {
            case .heading(let surah): headings.append(Heading(surah: surah, middle: middle, height: pitch * 0.86))
            case .basmala: basmalas.append(middle)
            case .ayah:
                let words = parts[index]
                let widths = words.map { font.width($0.text) * size }
                let natural = widths.reduce(0, +), gaps = Double(words.count - 1)
                guard natural > 0 else { continue }
                let squeeze = min(1, (width - gaps * least * size) / natural)
                let slack = width - natural * squeeze
                let isCentred = gaps == 0 || (line.isCentred && slack >= gaps * font.space * size)
                let gap = isCentred ? font.space * size : slack / gaps
                var right = isCentred ? width - (slack - gaps * gap) / 2 : width
                // The two verses cut differently have no word for word places in the print.
                let printed = paper.flatMap { $0.indices.contains(index) && $0[index].count == words.count ? $0[index] : nil }
                let places = printed.map { near($0, widths.map { $0 * squeeze }, isCentred: line.isCentred, width: width, size: size) }
                for (at, (word, wide)) in zip(words, widths).enumerated() {
                    if let places { right = places[at] + wide * squeeze / 2 }
                    pieces.append(Piece(key: word.key, text: word.text, isMark: word.isMark, isVerseStart: word.isStart,
                                        left: right - wide * squeeze, right: right, middle: middle, squeeze: squeeze))
                    right -= wide * squeeze + gap
                }
            }
        }
        return Sheet(size: size, screens: [Screen(start: 0, pieces: pieces, headings: headings, basmalas: basmalas, pitch: pitch)], isPrinted: true)
    }

    /// The middle of each word as near as it can be to where the print has it: the line's first and last words keep to its
    /// edges, the others move only where two would touch. Least squares with a smallest gap (pool adjacent violators).
    private static func near(_ paper: [Double], _ widths: [Double], isCentred: Bool, width: Double, size: Double) -> [Double] {
        let least = 0.075 * size
        let printed = paper.map { $0 * size }, last = printed.count - 1
        let slack = width - printed.reduce(0, +)
        let centred = last == 0 || (isCentred && slack >= Double(last) * least)
        let gap = centred ? least : slack / Double(last)
        var right = centred ? width - (slack - Double(last) * gap) / 2 : width
        var goal = printed.map { wide -> Double in
            defer { right -= wide + gap }
            return right - wide / 2
        }
        if !centred { goal[0] = width - widths[0] / 2; goal[last] = widths[last] / 2 }
        // In the words' own order, from the right: what each must stay away from the first one.
        var away = [0.0]
        for at in widths.indices.dropFirst() { away.append(away[at - 1] + (widths[at - 1] + widths[at]) / 2 + least) }
        var blocks: [(sum: Double, weight: Double, count: Int)] = []
        for (at, place) in goal.enumerated() {
            let pull = !centred && (at == 0 || at == last) ? 1e5 : 1
            blocks.append((sum: (-place - away[at]) * pull, weight: pull, count: 1))
            while blocks.count > 1, blocks[blocks.count - 2].sum / blocks[blocks.count - 2].weight > blocks[blocks.count - 1].sum / blocks[blocks.count - 1].weight {
                let top = blocks.removeLast()
                blocks[blocks.count - 1].sum += top.sum
                blocks[blocks.count - 1].weight += top.weight
                blocks[blocks.count - 1].count += top.count
            }
        }
        let means = blocks.flatMap { [Double](repeating: $0.sum / $0.weight, count: $0.count) }
        return zip(means, away).map { -($0 + $1) }
    }

    /// In lines.
    private static func tall(_ rows: some Sequence<Row>) -> Double { rows.reduce(0) { $0 + $1.lines } }

    /// Screens about as full as each other; a heading never ends one. `room` is in lines.
    private static func split(_ rows: [Row], room: Double) -> [[Row]] {
        let count = max(1, Int((tall(rows) / room - 0.001).rounded(.up)))
        var screens: [[Row]] = []
        var start = 0
        for left in stride(from: count, through: 1, by: -1) where start < rows.count {
            let goal = tall(rows[start...]) / Double(left)
            var filled = 0.0
            var end = start
            while end < rows.count {
                let next = rows[end].lines
                if end > start, filled + next > room + 0.01 || (left > 1 && filled + next / 2 > goal) { break }
                filled += next
                end += 1
            }
            while end > start + 1, end < rows.count, !rows[end - 1].isLine { end -= 1 }
            screens.append(Array(rows[start..<end]))
            start = end
        }
        if start < rows.count { screens += split(Array(rows[start...]), room: room) }
        return screens
    }

    private static func place(_ rows: [Row], size: Double, pitch: Double, width: Double, height: Double, space: Double) -> Screen {
        var pieces: [Piece] = []
        var headings: [Heading] = []
        var basmalas: [Double] = []
        var start: Int?
        var y = max(0, (height - tall(rows) * pitch) / 2)
        for row in rows {
            let tall = row.lines * pitch
            let middle = y + tall / 2
            switch row {
            case .heading(let surah):
                headings.append(Heading(surah: surah, middle: middle, height: min(tall - 6, size * 2.1)))
            case .basmala:
                basmalas.append(middle)
            case .line(let words, let isLast):
                start = start ?? words.first?.index
                let gaps = Double(words.count - 1 + words.filter { $0.mark != nil }.count)
                let natural = words.reduce(0) { $0 + $1.width + $1.markWidth } * size + gaps * space * size
                let slack = width - natural
                // A short last line is centred; the others reach both edges.
                let reaches = gaps > 0 && (slack < 0 || !isLast || slack / (gaps * space * size) < 1.5)
                let gap = space * size + (reaches ? slack / gaps : 0)
                var right = reaches ? width : width - slack / 2
                func put(_ word: Word, _ text: String, _ wide: Double, isMark: Bool) {
                    pieces.append(Piece(key: word.key, text: text, isMark: isMark, isVerseStart: word.isVerseStart && !isMark,
                                        left: right - wide * size, right: right, middle: middle))
                    right -= wide * size + gap
                }
                for word in words {
                    put(word, word.text, word.width, isMark: false)
                    if let mark = word.mark { put(word, mark, word.markWidth, isMark: true) }
                }
            }
            y += tall
        }
        return Screen(start: start ?? 0, pieces: pieces, headings: headings, basmalas: basmalas, pitch: pitch)
    }

    /// Breaks a block so that its lines are spread as evenly as they can be, not one by one.
    private struct Paragraph {
        private let words: [Word]
        private let space: Double
        private let wide: [Double]
        let widest: Double

        init(_ words: [Word], space: Double) {
            self.words = words
            self.space = space
            wide = words.map { $0.width + ($0.mark == nil ? 0 : space + $0.markWidth) }
            widest = wide.max() ?? 1
        }

        func lines(_ width: Double) -> [Row] {
            let count = words.count
            var best = [Double](repeating: .infinity, count: count + 1)
            var from = [Int](repeating: 0, count: count + 1)
            best[0] = 0
            for end in 1...count {
                var natural = -space
                var gaps = -1
                for start in stride(from: end - 1, through: 0, by: -1) {
                    natural += wide[start] + space
                    gaps += words[start].mark == nil ? 1 : 2
                    if natural > width * 1.02, start < end - 1 { break }
                    let ratio = (width - natural) / (Double(max(gaps, 1)) * space)
                    let cost: Double
                    if ratio < -0.22, start < end - 1 { cost = 1e7 }
                    else if end == count, ratio > 1.5 { cost = 1.5 + 6 * max(0, 0.6 - natural / width) }
                    else if ratio < 0 { cost = 16 * ratio * ratio }
                    else { cost = ratio * ratio }
                    if best[start] + cost + 0.35 < best[end] {
                        best[end] = best[start] + cost + 0.35
                        from[end] = start
                    }
                }
            }
            var ends = [count]
            while let start = ends.last.map({ from[$0] }), start > 0 { ends.append(start) }
            return ends.reversed().map { .line(Array(words[from[$0]..<$0]), isLast: $0 == count) }
        }
    }
}

extension WaqarMushaf {
    /// The number the first word of `key` has on its page: a verse opened from a list starts the screen it is on.
    public static func start(of key: Key, in page: [WaqarVerse]) -> Int {
        var count = 0
        for verse in page {
            if verse.surah == key.surah && verse.ayah == key.ayah { break }
            count += max(0, parts(of: verse.uthmaniText).count - 1)
        }
        return count
    }
}

extension WaqarMushaf.Sheet {
    /// The screen that has the word at `index`.
    public func screen(at index: Int) -> Int {
        screens.lastIndex { $0.start <= index } ?? 0
    }
}

extension WaqarMushaf.Screen {
    /// The verses on the screen, in order.
    public var keys: [WaqarMushaf.Key] {
        var seen = Set<WaqarMushaf.Key>()
        return pieces.compactMap { seen.insert($0.key).inserted ? $0.key : nil }
    }

    /// The first verse that begins here, or the one that fills the whole screen.
    public var firstVerse: WaqarMushaf.Key? {
        pieces.first { $0.isVerseStart }?.key ?? pieces.first?.key
    }

    /// The verse under a finger, or nil when it is further than `reach` from any word.
    public func verse(atX x: Double, y: Double, reach: Double) -> WaqarMushaf.Key? {
        func away(_ piece: WaqarMushaf.Piece) -> Double { max(0, max(piece.left - x, x - piece.right)) }
        let line = pieces.filter { abs($0.middle - y) <= pitch / 2 }
        guard let nearest = line.min(by: { away($0) < away($1) }), away(nearest) <= reach else { return nil }
        return nearest.key
    }
}
