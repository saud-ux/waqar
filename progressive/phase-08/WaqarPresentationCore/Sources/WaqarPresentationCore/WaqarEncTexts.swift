import Foundation

/// D282: the published meanings of the adhkar in one language, by the app's own id of the dhikr. A dhikr that is only
/// Quran says which verses, and their meaning comes from the chosen meanings of the Quran.
public struct WaqarDhikrMeanings: Sendable {
    public struct Book: Decodable, Equatable, Sendable {
        public let id: String
        public let title: String
        public let version: String
        public let source: String
        public let url: String
        public var link: URL? { WaqarEncItem.link(url) }
        /// «<title> · v2 · Source: IslamHouse.com»; a book may have no version.
        public var credit: String { title + (version.isEmpty ? "" : " · v" + version) + " · Source: " + source }

        private enum Key: String, CodingKey { case id, title, version, source, url }

        public init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy: Key.self)
            title = try fields.decode(String.self, forKey: .title)
            source = try fields.decodeIfPresent(String.self, forKey: .source) ?? "IslamHouse.com"
            url = try fields.decodeIfPresent(String.self, forKey: .url) ?? ""
            // A number or a text, as the site gives it.
            func either(_ key: Key) -> String {
                (try? fields.decode(String.self, forKey: key)) ?? (try? fields.decode(Int.self, forKey: key)).map { String($0) } ?? ""
            }
            id = either(.id)
            version = either(.version)
        }
    }

    /// Verses of one surah: `2:255`, `112:1-4`.
    public struct Passage: Equatable, Sendable {
        public let surah: Int
        public let ayat: ClosedRange<Int>

        /// «s:a» or «s:a-b», several with commas between them; nil when any part is not that.
        public static func all(_ text: String) -> [Passage]? {
            var result: [Passage] = []
            for part in text.split(separator: ",") {
                let halves = part.trimmingCharacters(in: .whitespaces).split(separator: ":", omittingEmptySubsequences: false)
                guard halves.count == 2, let surah = Int(halves[0]), (1...114).contains(surah) else { return nil }
                let ends = halves[1].split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
                guard (1...2).contains(ends.count), let first = ends[0], let last = ends[ends.count - 1],
                      first >= 1, first <= last, last <= 286 else { return nil }
                result.append(Passage(surah: surah, ayat: first...last))
            }
            return result.isEmpty ? nil : result
        }
    }

    public enum Entry: Equatable, Sendable {
        /// `evening` is what the book says of the words said in the evening.
        case text(String, book: Int, evening: String)
        case quran([Passage])
    }

    public let language: String
    public let isRightToLeft: Bool
    public let books: [Book]
    private let items: [String: Entry]

    public var count: Int { items.count }
    public subscript(id: String) -> Entry? { items[id] }

    private struct Item: Decodable {
        let text: String?
        let book: Int?
        let quran: String?
        let notes: [String]?
    }

    private struct Lenient: Decodable {
        let item: Item?
        init(from decoder: Decoder) throws { item = try? Item(from: decoder) }
    }

    private struct File: Decodable {
        let language: String
        let dir: String?
        let books: [Book]
        let items: [String: Lenient]
    }

    /// An item with no text, or whose book is not in the list, is left out: a text is never shown without its source.
    public init(data: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: data)
        language = file.language
        isRightToLeft = file.dir == "rtl"
        books = file.books
        var items: [String: Entry] = [:]
        for (id, lenient) in file.items {
            guard let item = lenient.item else { continue }
            if let text = item.text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let book = item.book ?? 0
                if file.books.indices.contains(book) { items[id] = .text(text, book: book, evening: (item.notes ?? []).joined(separator: "\n")) }
            } else if let passages = item.quran.flatMap(Passage.all) {
                items[id] = .quran(passages)
            }
        }
        self.items = items
    }

    /// What stands under a dhikr.
    public struct Shown: Equatable, Sendable {
        public let text: String
        public let credit: String
        public let isRightToLeft: Bool
        public let link: URL?
    }

    /// The dhikr's own meaning, or that of its verses in `quran`; nil when there is none, or when a verse has none.
    public func shown(_ id: String, quran: WaqarQuranMeanings?) -> Shown? {
        switch items[id] {
        case .text(let text, let book, let evening)?:
            // The book writes the morning's words; those of the evening are said with the evening's dhikr only.
            let whole = id.hasPrefix("EVENING_") && !evening.isEmpty ? text + "\n" + evening : text
            return Shown(text: whole, credit: books[book].credit, isRightToLeft: isRightToLeft, link: books[book].link)
        case .quran(let passages)?:
            guard let quran else { return nil }
            var texts: [String] = []
            for passage in passages {
                for ayah in passage.ayat {
                    guard let meaning = quran.meaning(surah: passage.surah, ayah: ayah), !meaning.text.isEmpty else { return nil }
                    texts.append(meaning.text)
                }
            }
            return Shown(text: texts.joined(separator: " "), credit: quran.credit, isRightToLeft: quran.isRightToLeft, link: quran.link)
        case nil:
            return nil
        }
    }
}

/// D282: the names of Allah and their meanings in one language, by the name's id.
public struct WaqarNameMeanings: Sendable {
    public struct Entry: Decodable, Equatable, Sendable {
        public let name: String?
        public let meaning: String?
        /// The name's own source and page, when they are not the file's.
        public let source: String?
        public let url: String?
        /// The other names explained in the same text.
        public let sharedWith: [String]?
    }

    public let language: String
    public let isRightToLeft: Bool
    public let source: String
    public let url: String
    public let version: String
    private let items: [String: Entry]

    public var count: Int { items.count }
    public subscript(id: Int) -> Entry? { items[String(id)] }
    public func credit(_ id: Int) -> String { "Source: " + (items[String(id)]?.source ?? source) }
    public func link(_ id: Int) -> URL? { WaqarEncItem.link(items[String(id)]?.url ?? "") ?? WaqarEncItem.link(url) }

    private struct File: Decodable {
        let language: String
        let dir: String?
        let source: String
        let url: String?
        let version: String?
        let items: [String: Entry]
    }

    public init(data: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: data)
        language = file.language
        isRightToLeft = file.dir == "rtl"
        source = file.source
        url = file.url ?? ""
        version = file.version ?? ""
        items = file.items.filter { !($0.value.meaning ?? $0.value.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

extension WaqarEncKind {
    /// The unpacked file can be read and is whole, so that it may take the place of the one before it.
    public func canRead(_ json: Data) -> Bool {
        switch self {
        case .meanings, .tafsirs: return (try? WaqarQuranMeanings(data: json, isRightToLeft: false))?.isComplete == true
        case .adhkar: return ((try? WaqarDhikrMeanings(data: json))?.count ?? 0) > 0
        case .names: return ((try? WaqarNameMeanings(data: json))?.count ?? 0) > 0
        }
    }
}
