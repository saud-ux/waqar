import Foundation

/// A language of the app's own words (D215). Quran text and adhkar are Arabic in every language.
/// To add one: add it here, its file `waqar_words_<code>.json`, and its `<code>.lproj`.
public enum WaqarLanguage: String, CaseIterable, Identifiable, Sendable {
    case arabic = "ar"
    case english = "en"

    public var id: String { rawValue }
    public var code: String { rawValue }
    public var isRightToLeft: Bool { self == .arabic }

    /// Its name in itself, so whoever speaks it finds it.
    public var ownName: String {
        switch self {
        case .arabic: return "العربية"
        case .english: return "English"
        }
    }

    /// Its name in the language on screen now.
    public var title: String {
        switch self {
        case .arabic: return tr("العربية")
        case .english: return tr("الإنجليزية")
        }
    }

    /// "en-GB" → English; nil for a language the app does not have.
    public static func of(_ identifier: String?) -> WaqarLanguage? {
        guard let first = identifier?.split(whereSeparator: { $0 == "-" || $0 == "_" }).first else { return nil }
        return WaqarLanguage(rawValue: first.lowercased())
    }
}

/// The words on screen. The Arabic in the source is the key, so Arabic needs no file, and a word that a
/// language lacks shows in Arabic rather than as a code.
public enum WaqarWords {
    private final class Chosen: @unchecked Sendable {
        let lock = NSLock()
        var language = WaqarLanguage.arabic
        var table: [String: String] = [:]
        /// D240: the owner's words from the control panel, by language code.
        var panelWords: [String: [String: String]] = [:]
    }
    private static let chosen = Chosen()

    private static func read<T>(_ body: (Chosen) -> T) -> T {
        chosen.lock.lock()
        defer { chosen.lock.unlock() }
        return body(chosen)
    }

    public static var language: WaqarLanguage { read { $0.language } }
    public static var isArabic: Bool { language == .arabic }
    public static var isRightToLeft: Bool { language.isRightToLeft }

    public static func use(_ language: WaqarLanguage, table: [String: String] = [:]) {
        read { $0.language = language; $0.table = table }
    }

    /// D240: the owner's words from the control panel, by language code («ar», «en»), each by its Arabic key.
    /// They come before the language's own file. Only words that `accepts` lets through are kept.
    public static func usePanelWords(_ words: [String: [String: String]]) {
        var kept: [String: [String: String]] = [:]
        for (code, table) in words {
            let accepted = table.filter { accepts(key: $0.key, word: $0.value) }
            if !accepted.isEmpty { kept[code] = accepted }
        }
        read { $0.panelWords = kept }
    }

    /// Never a surah name, never empty or long, and the same number of `{}` places as the app's own word.
    public static func accepts(key: String, word: String) -> Bool {
        !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !key.hasPrefix("surah.")
            && !word.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && word.count <= 300
            && slotCount(key) == slotCount(word)
    }

    /// How many places a word has, `{}` or `{2}`, read as `fill` reads them.
    static func slotCount(_ pattern: String) -> Int {
        var count = 0
        var rest = Substring(pattern)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            let inside = rest[rest.index(after: open)..<close]
            if inside.isEmpty || Int(inside) != nil { count += 1 }
            rest = rest[rest.index(after: close)...]
        }
        return count
    }

    /// The language with its words from `bundle`. A missing or broken file keeps Arabic.
    @discardableResult
    public static func use(_ language: WaqarLanguage, from bundle: Bundle) -> Bool {
        guard language != .arabic else { use(.arabic); return true }
        guard let url = bundle.url(forResource: "waqar_words_\(language.code)", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let table = try? JSONDecoder().decode([String: String].self, from: data) else { use(.arabic); return false }
        use(language, table: table)
        return true
    }

    /// A word that means two things says which after a bar: «ساعة|عدّاد» is an hour on the countdown.
    static func of(_ arabic: String) -> String {
        if let found = read({ $0.panelWords[$0.language.code]?[arabic] ?? $0.table[arabic] }) { return found }
        guard let bar = arabic.firstIndex(of: "|") else { return arabic }
        return String(arabic[..<bar])
    }

    /// The surah's name in the language on screen; nil in Arabic, which has the mushaf's own.
    public static func surah(_ number: Int) -> String? { read { $0.table["surah.\(number)"] } }

    /// Each `{}` takes the next argument; a translation that needs another order writes `{1}`, `{2}`.
    static func fill(_ pattern: String, _ arguments: [Any]) -> String {
        guard !arguments.isEmpty else { return pattern }
        var result = ""
        var next = 0
        var rest = Substring(pattern)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            let inside = rest[rest.index(after: open)..<close]
            result += rest[..<open]
            if inside.isEmpty || Int(inside) != nil {
                let place: Int
                if let number = Int(inside) { place = number - 1 } else { place = next; next += 1 }
                if arguments.indices.contains(place) { result += String(describing: arguments[place]) }
            } else {
                result += rest[open...close]
            }
            rest = rest[rest.index(after: close)...]
        }
        return result + rest
    }
}

/// `arabic` in the language on screen, with `arguments` in place of its `{}`.
public func tr(_ arabic: String, _ arguments: Any...) -> String {
    WaqarWords.fill(WaqarWords.of(arabic), arguments)
}
