import Foundation
import UIKit
import WaqarPresentationCore
import WaqarQuranCore

/// D273 (2026-12-29): the tajweed colours are the King Fahd Complex's «QPC Hafs Tajweed», laid letter by letter over the
/// app's own mushaf text by `progressive/phase-08/tools/build_tajweed.py`; no colour is decided here. Android's `Tajweed`
/// reads the same file.
enum WaqarTajweedColours {
    /// A word's colours: a code for each UTF-16 unit. `apart` has the Name of Allah coloured in part: the font has it as
    /// one glyph, so it is drawn with its ligatures off and only its silent «ٱل» takes the colour.
    struct Word: Equatable {
        let letters: [UInt8]
        let apart: Bool
    }

    /// The app's bundle, or the tests' own.
    private final class Own {}

    static let none = UInt8(ascii: ".")

    /// A line for each coloured ayah, read once; its words are read when their page is drawn.
    private static let lines: [Substring: Substring] = {
        guard let url = Bundle(for: Own.self).url(forResource: "waqar_tajweed", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        var lines: [Substring: Substring] = [:]
        for line in text.split(separator: "\n") {
            guard let space = line.firstIndex(of: " ") else { continue }
            lines[line[..<space]] = line[line.index(after: space)...]
        }
        return lines
    }()

    static var isEmpty: Bool { lines.isEmpty }
    /// How many ayat have a colour.
    static var count: Int { lines.count }

    /// The coloured words of an ayah, by their place among the reader's parts of it.
    static func words(surah: Int, ayah: Int) -> [Int: Word] {
        guard let line = lines[Substring("\(surah):\(ayah)")] else { return [:] }
        var words: [Int: Word] = [:]
        for word in line.split(separator: " ") {
            let fields = word.split(separator: ":")
            guard fields.count == 3, let index = Int(fields[0]) else { continue }
            words[index] = Word(letters: Array(fields[1].utf8), apart: fields[2].hasSuffix("!"))
        }
        return words
    }

    /// Each piece of the screen with its colours, or nil when it has none.
    static func each(_ screen: WaqarMushaf.Screen, page: [WaqarVerse], _ draw: (WaqarMushaf.Piece, Word?) -> Void) {
        var key: WaqarMushaf.Key?
        var first = 0
        var words: [Int: Word] = [:]
        var index = screen.start
        for piece in screen.pieces {
            if piece.key != key {
                key = piece.key
                first = WaqarMushaf.start(of: piece.key, in: page)
                words = self.words(surah: piece.key.surah, ayah: piece.key.ayah)
            }
            guard !piece.isMark else { draw(piece, nil); continue }
            let word = words[index - first]
            index += 1
            draw(piece, word?.letters.count == piece.text.utf16.count ? word : nil)
        }
    }

    /// The colours of the Complex's tajweed mushaf, as on the review page; lighter ones of the same hues on the two dark
    /// pages. Nil is the page's ink.
    static func hex(_ code: UInt8, look: WaqarReaderInk.Look) -> UInt32? {
        let paper = look == .paper
        switch Character(UnicodeScalar(code)) {
        case "L": return paper ? 0x8E1616 : 0xD9534F
        case "W": return paper ? 0xD7262C : 0xFF7B73
        case "J": return paper ? 0xEB7A12 : 0xFFAE57
        case "q": return paper ? 0x1B9AD8 : 0x62C1F0
        case "n", "k", "d", "b", "m", "S": return paper ? 0x14964A : 0x55C985
        case "x", "g": return paper ? 0xA2A6AA : 0x7D8288
        default: return nil
        }
    }

    static func color(_ code: UInt8, colours: WaqarReaderInk) -> UIColor {
        guard let hex = hex(code, look: colours.look) else { return colours.ui(\.verse) }
        return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
