import Foundation
import WaqarWords

/// D234: the meanings of the Quran in one language, from QuranEnc.com exactly as published: no word changed,
/// added or left out. They are shown with the Quran, never in its place; the Arabic text stays the Complex's own.
/// The file is `quran_meanings_<code>.json` (App/Resources/Meanings), the same one Android reads.
struct WaqarQuranMeanings: Sendable {
    /// A verse's meaning: the translation, and its footnotes («[1] …») when it has any.
    struct Meaning: Equatable, Sendable {
        let text: String
        let notes: String
    }

    let language: String
    let version: String
    let publisher: String
    let source: String
    let url: String
    /// QuranEnc's last update, in seconds since 1970.
    let lastUpdate: Int
    private let suras: [[Meaning]]

    var count: Int { suras.reduce(0) { $0 + $1.count } }

    func meaning(surah: Int, ayah: Int) -> Meaning? {
        guard suras.indices.contains(surah - 1), suras[surah - 1].indices.contains(ayah - 1) else { return nil }
        return suras[surah - 1][ayah - 1]
    }

    /// The line under a meaning: who translated it, where it is from, and which version.
    var credit: String { "\(publisher) · \(source) · v\(version)" }

    private struct File: Decodable {
        let language: String
        let version: String
        let publisher: String
        let source: String
        let url: String
        let lastUpdate: Int
        /// Each verse is [translation] or [translation, footnotes].
        let suras: [[[String]]]
    }

    static func resourceName(_ language: WaqarLanguage) -> String { "quran_meanings_\(language.code)" }

    static func parse(_ data: Data) throws -> WaqarQuranMeanings {
        let file = try JSONDecoder().decode(File.self, from: data)
        return WaqarQuranMeanings(
            language: file.language, version: file.version, publisher: file.publisher, source: file.source,
            url: file.url, lastUpdate: file.lastUpdate,
            suras: file.suras.map { sura in
                sura.map { Meaning(text: $0.first ?? "", notes: $0.count > 1 ? $0[1] : "") }
            })
    }

    /// The meanings bundled for `language`; nil in Arabic, which has the Quran itself, and for a language without a file.
    static func load(_ language: WaqarLanguage, bundle: Bundle = .main) -> WaqarQuranMeanings? {
        guard language != .arabic,
              let url = bundle.url(forResource: resourceName(language), withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? parse(data)
    }
}

/// Reads each language's meanings once, off the main thread.
actor WaqarMeaningsCache {
    static let shared = WaqarMeaningsCache()

    private var read: [WaqarLanguage: WaqarQuranMeanings?] = [:]

    func meanings(_ language: WaqarLanguage) -> WaqarQuranMeanings? {
        if let known = read[language] { return known }
        let loaded = WaqarQuranMeanings.load(language)
        read[language] = .some(loaded)
        return loaded
    }
}
