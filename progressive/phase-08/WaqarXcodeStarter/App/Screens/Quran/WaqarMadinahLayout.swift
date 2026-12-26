import Foundation

/// D261: where the words of a 1421 page stand. Fifteen equal slots fill the page's height, one for each printed line.
/// A printed line reaches both edges: each word is drawn on its own and what is left of the width is shared evenly
/// between the words, as in QUL's own example; a centred line keeps its words at their natural spacing in the middle.
/// One text size for every page, from the widest printed line of the whole mushaf, so turning a page never changes
/// the size; a page is made smaller only if its own font is wider than that. Lengths are in points from the top left
/// of the text's box, and a word's width comes in ems of its page's font. Foundation only; Android's
/// `MadinahLayout` does the same sums.
enum WaqarMadinahLayout {
    /// One slot for each printed line.
    static let slots = 15
    /// The widest printed line of the 604 pages, in ems of its page's font (page 254 is 16.148, measured from the
    /// 604 QPC V2 fonts with each word's advance).
    static let widestLine = 16.15
    /// Between the words of a centred line, in ems: what a justified line has in the middle of the mushaf (0.03 to
    /// 0.13, 0.07 most often), the fonts' words carrying their own side room.
    static let naturalGap = 0.07
    /// How much of its slot a line needs, in ems: the fonts rise about 1.2 above the line and fall 0.6 below it, and
    /// the tallest marks may reach a little into the next line, as on paper.
    static let lineHeight = 1.75

    /// What a line of the print is.
    enum Kind: Equatable {
        case ayah
        /// The surah's name, drawn on the reader's plaque.
        case surahName(Int)
        /// «بسم الله الرحمن الرحيم» above a surah, in the Hafs font.
        case basmala
    }

    struct Word: Equatable {
        let key: WaqarVerseKey
        /// At size 1.
        let width: Double
    }

    struct Line: Equatable {
        let kind: Kind
        let isCentred: Bool
        let words: [Word]

        /// Reaches both edges: a printed line of verses with more than one word that is not centred.
        var justifies: Bool { kind == .ayah && !isCentred && words.count > 1 }

        /// In ems: a justified line's words side by side, a centred line's with their natural gaps.
        var natural: Double {
            let words = self.words.reduce(0) { $0 + $1.width }
            return justifies ? words : words + WaqarMadinahLayout.naturalGap * Double(max(self.words.count - 1, 0))
        }
    }

    /// A word in its place: from `left` to `right`, on its row's middle.
    struct Placed: Equatable {
        let key: WaqarVerseKey
        let left: Double
        let right: Double
    }

    struct Row: Equatable {
        let kind: Kind
        let middle: Double
        /// The line's words in reading order, the first one on the right.
        let words: [Placed]
    }

    struct Box: Equatable {
        let left: Double
        let top: Double
        let right: Double
        let bottom: Double
    }

    struct Page: Equatable {
        /// The text's size in points.
        let size: Double
        /// One line's height.
        let slot: Double
        let rows: [Row]

        /// The verses on the page, in order.
        var keys: [WaqarVerseKey] {
            var seen = Set<WaqarVerseKey>()
            return rows.flatMap(\.words).compactMap { seen.insert($0.key).inserted ? $0.key : nil }
        }

        /// The verse under a finger, or nil when it is further than `reach` from any word of its line.
        func verse(atX x: Double, y: Double, reach: Double) -> WaqarVerseKey? {
            guard let row = rows.first(where: { abs($0.middle - y) <= slot / 2 }) else { return nil }
            func away(_ word: Placed) -> Double { max(0, max(word.left - x, x - word.right)) }
            guard let nearest = row.words.min(by: { away($0) < away($1) }), away(nearest) <= reach else { return nil }
            return nearest.key
        }

        /// One box for each line the verse is on, a slot high.
        func boxes(for key: WaqarVerseKey) -> [Box] {
            rows.compactMap { row in
                let mine = row.words.filter { $0.key == key }
                guard let left = mine.map(\.left).min(), let right = mine.map(\.right).max() else { return nil }
                return Box(left: left, top: row.middle - slot / 2, right: right, bottom: row.middle + slot / 2)
            }
        }
    }

    /// The size for a text box of `width` by `height`: the widest printed line fits the width, and a line its slot.
    static func size(width: Double, height: Double) -> Double {
        guard width > 0, height > 0 else { return 1 }
        return min(width / widestLine, height / Double(slots) / lineHeight)
    }

    /// The page in a text box of `width` by `height`, at `size` unless its own widest line needs less. A page with
    /// fewer lines than the slots (the first two) stands in the middle of the page.
    static func page(_ lines: [Line], width: Double, height: Double, size: Double) -> Page {
        let slot = height / Double(slots)
        let widest = lines.map(\.natural).max() ?? 0
        let fitted = widest > 0 ? min(size, width / widest) : size
        let first = Double(max(0, slots - lines.count)) / 2
        let rows = lines.enumerated().map { index, line in
            Row(kind: line.kind, middle: (first + Double(index) + 0.5) * slot, words: place(line, size: fitted, width: width))
        }
        return Page(size: fitted, slot: slot, rows: rows)
    }

    /// From the right edge, word by word.
    private static func place(_ line: Line, size: Double, width: Double) -> [Placed] {
        guard !line.words.isEmpty else { return [] }
        let words = line.words.reduce(0) { $0 + $1.width } * size
        let gap: Double
        var right: Double
        if line.justifies {
            gap = max(0, (width - words) / Double(line.words.count - 1))
            right = width
        } else {
            gap = naturalGap * size
            right = width - (width - line.natural * size) / 2
        }
        return line.words.map { word in
            let left = right - word.width * size
            defer { right = left - gap }
            return Placed(key: word.key, left: left, right: right)
        }
    }
}
