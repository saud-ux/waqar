import Foundation

/// D234, D282: the meanings of the Quran in one language, or a tafsir, exactly as published: no word changed, added or
/// left out. They are shown with the Quran, never in its place; the Arabic text stays the Complex's own. The bundled
/// file and the downloaded ones have one shape, the same Android reads.
public struct WaqarQuranMeanings: Sendable {
    /// A verse's meaning: the translation, and its footnotes («[1] …») when it has any.
    public struct Meaning: Equatable, Sendable {
        public let text: String
        public let notes: String
    }

    public let key: String
    public let language: String
    public let title: String
    public let version: String
    public let publisher: String
    public let source: String
    public let url: String
    /// The source's last update, in seconds since 1970.
    public let lastUpdate: Int
    public let isRightToLeft: Bool
    private let suras: [[Meaning]]
    /// Each surah's passages, `[first, last]`, in a tafsir that explains some verses together (As-Sa'di).
    private let passages: [[ClosedRange<Int>]]
    /// Only a tafsir explains verses together; two verses of a translation may simply say the same (94:5-6).
    private let isTafsir: Bool

    public var count: Int { suras.reduce(0) { $0 + $1.count } }
    public var link: URL? { WaqarEncItem.link(url) }
    /// 114 surahs and the 6236 verses of the Hafs mushaf.
    public var isComplete: Bool { suras.count == 114 && count == 6236 }

    public func meaning(surah: Int, ayah: Int) -> Meaning? {
        guard suras.indices.contains(surah - 1), suras[surah - 1].indices.contains(ayah - 1) else { return nil }
        return suras[surah - 1][ayah - 1]
    }

    /// The line under a meaning: the translation's name, its version and its source, as the permission asks.
    public var credit: String { "\(title.isEmpty ? publisher : title) · v\(version) · Source: \(source)" }

    /// The verses around `ayah` that carry the very same text, one after the other: a tafsir may explain several together.
    public func sameText(surah: Int, ayah: Int) -> ClosedRange<Int> {
        guard let text = meaning(surah: surah, ayah: ayah)?.text, !text.isEmpty else { return ayah...ayah }
        var first = ayah, last = ayah
        while meaning(surah: surah, ayah: first - 1)?.text == text { first -= 1 }
        while meaning(surah: surah, ayah: last + 1)?.text == text { last += 1 }
        return first...last
    }

    /// What is said of a verse, and of which verses it is said.
    public struct Explained: Equatable, Sendable {
        public let text: String
        public let notes: String
        public let ayat: ClosedRange<Int>
    }

    /// What is said of a verse. In a tafsir: with the verses beside it that carry the same text, or, where the tafsir goes
    /// by passages, with the verses its words also explain. A verse with no words of its own inside a passage has the
    /// passage's text whole, each part as published on its own line.
    public func explained(surah: Int, ayah: Int) -> Explained? {
        guard let own = meaning(surah: surah, ayah: ayah) else { return nil }
        let passage = passages.indices.contains(surah - 1) ? passages[surah - 1].first { $0.contains(ayah) } : nil
        guard own.text.isEmpty else {
            let ayat = !isTafsir ? ayah...ayah : passage.map { said(of: ayah, in: $0, surah: surah) } ?? sameText(surah: surah, ayah: ayah)
            return Explained(text: own.text, notes: own.notes, ayat: ayat)
        }
        guard let passage else { return nil }
        let parts = passage.compactMap { meaning(surah: surah, ayah: $0) }
        let text = parts.map(\.text).filter { !$0.isEmpty }.joined(separator: "\n")
        guard !text.isEmpty else { return nil }
        return Explained(text: text, notes: parts.map(\.notes).filter { !$0.isEmpty }.joined(separator: "\n"), ayat: passage)
    }

    /// The verses the words of `ayah` explain: the whole passage when they are its only words, else its own and the silent
    /// ones after it.
    private func said(of ayah: Int, in passage: ClosedRange<Int>, surah: Int) -> ClosedRange<Int> {
        func isSilent(_ other: Int) -> Bool { meaning(surah: surah, ayah: other)?.text.isEmpty ?? true }
        if passage.allSatisfy({ $0 == ayah || isSilent($0) }) { return passage }
        var last = ayah
        while last < passage.upperBound, isSilent(last + 1) { last += 1 }
        return ayah...last
    }

    private struct File: Decodable {
        let key: String?
        let language: String
        let title: String?
        let version: String
        let publisher: String?
        let source: String
        let url: String?
        let lastUpdate: Int?
        /// Each verse is [translation] or [translation, footnotes].
        let suras: [[[String]]]
        let passages: [[[Int]]]?
    }

    public init(data: Data, isRightToLeft: Bool) throws {
        let file = try JSONDecoder().decode(File.self, from: data)
        key = file.key ?? ""
        isTafsir = file.passages != nil || WaqarTafsirKey(rawValue: file.key ?? "") != nil
        language = file.language
        title = file.title ?? ""
        version = file.version
        publisher = file.publisher ?? ""
        source = file.source
        url = file.url ?? ""
        lastUpdate = file.lastUpdate ?? 0
        self.isRightToLeft = isRightToLeft
        passages = (file.passages ?? []).map { sura in
            sura.compactMap { $0.count == 2 && $0[0] >= 1 && $0[0] <= $0[1] ? $0[0]...$0[1] : nil }
        }
        suras = file.suras.map { sura in
            sura.map { Meaning(text: $0.first ?? "", notes: $0.count > 1 ? $0[1] : "") }
        }
    }
}

/// D282: the Arabic tafsirs a verse's card offers, by the key of their file.
public enum WaqarTafsirKey: String, CaseIterable, Identifiable, Sendable {
    case moyassar = "arabic_moyassar"
    case saadi = "arabic_saadi"
    case yaseer = "arabic_yaseer"

    public var id: String { rawValue }

    /// The line under the text, in the words of the permission. A tafsir is Arabic in every language, and so is this.
    public var credit: String {
        switch self {
        case .moyassar: return Self.moyassarCredit
        case .saadi: return "تفسير السعدي · عبد الرحمن بن ناصر السعدي"
        case .yaseer: return "بيان معاني القرآن الكريم · المصدر: QuranEnc.com"
        }
    }

    public static let moyassarCredit = "التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف"
}

/// What the switch at the top of a verse's card offers: the chosen meanings first when there are any, then the tafsirs.
public enum WaqarVerseCardChoice: Hashable, Sendable {
    case meaning
    case tafsir(WaqarTafsirKey)

    public static let storageKey = "waqar.quran.tafsir"

    public var saved: String {
        switch self {
        case .meaning: return "meaning"
        case .tafsir(let key): return key.rawValue
        }
    }

    public static func choices(hasMeaning: Bool) -> [WaqarVerseCardChoice] {
        (hasMeaning ? [.meaning] : []) + WaqarTafsirKey.allCases.map { .tafsir($0) }
    }

    /// The last choice, while it is still offered; before any, the meanings in another language and al-Muyassar in Arabic.
    public static func shown(saved: String, hasMeaning: Bool, isArabic: Bool) -> WaqarVerseCardChoice {
        let choices = choices(hasMeaning: hasMeaning)
        return choices.first { $0.saved == saved } ?? (hasMeaning && !isArabic ? .meaning : .tafsir(.moyassar))
    }
}
