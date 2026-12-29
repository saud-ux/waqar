import Foundation

/// A language of the app's own words (D215). Quran text and adhkar are Arabic in every language.
/// To add one to the app: add it to `builtIn` and `title`, its file `waqar_words_<code>.json`, its code in both
/// Info.plist files, and its `<code>.lproj` folders (tools/build_language_strings.py).
/// D243: the control panel adds more (`languages`): their files are downloaded, then they are `register`ed.
public struct WaqarLanguage: Hashable, Identifiable, Sendable {
    public let code: String
    /// Its name in itself, so whoever speaks it finds it.
    public let ownName: String
    public let isRightToLeft: Bool

    public init(code: String, ownName: String, isRightToLeft: Bool) {
        self.code = code
        self.ownName = ownName
        self.isRightToLeft = isRightToLeft
    }

    public static let arabic = WaqarLanguage(code: "ar", ownName: "العربية", isRightToLeft: true)
    public static let english = WaqarLanguage(code: "en", ownName: "English", isRightToLeft: false)
    /// The languages inside the app. D282 (owner, 2026-12-29: ten more for the buttons).
    public static let builtIn = [
        arabic, english,
        WaqarLanguage(code: "ur", ownName: "اردو", isRightToLeft: true),
        WaqarLanguage(code: "id", ownName: "Bahasa Indonesia", isRightToLeft: false),
        WaqarLanguage(code: "tr", ownName: "Türkçe", isRightToLeft: false),
        WaqarLanguage(code: "fr", ownName: "Français", isRightToLeft: false),
        WaqarLanguage(code: "bn", ownName: "বাংলা", isRightToLeft: false),
        WaqarLanguage(code: "hi", ownName: "हिन्दी", isRightToLeft: false),
        WaqarLanguage(code: "fa", ownName: "فارسی", isRightToLeft: true),
        WaqarLanguage(code: "ru", ownName: "Русский", isRightToLeft: false),
        WaqarLanguage(code: "es", ownName: "Español", isRightToLeft: false),
        WaqarLanguage(code: "de", ownName: "Deutsch", isRightToLeft: false),
    ]

    /// The built-in languages, then the panel's that are on the phone.
    public static var allCases: [WaqarLanguage] { builtIn + WaqarWords.downloadedLanguages }

    public var id: String { code }
    public var rawValue: String { code }
    public var isBuiltIn: Bool { Self.builtIn.contains(self) }

    public init?(rawValue: String) {
        guard let found = Self.allCases.first(where: { $0.code == rawValue }) else { return nil }
        self = found
    }

    /// One language is one code, whatever the panel says about its name.
    public static func == (lhs: WaqarLanguage, rhs: WaqarLanguage) -> Bool { lhs.code == rhs.code }
    public func hash(into hasher: inout Hasher) { hasher.combine(code) }

    /// Its name in the language on screen now (a downloaded one by its own name).
    public var title: String {
        switch code {
        case "ar": return tr("العربية")
        case "en": return tr("الإنجليزية")
        case "ur": return tr("الأردية")
        case "id": return tr("الإندونيسية")
        case "tr": return tr("التركية")
        case "fr": return tr("الفرنسية")
        case "bn": return tr("البنغالية")
        case "hi": return tr("الهندية")
        case "fa": return tr("الفارسية")
        case "ru": return tr("الروسية")
        case "es": return tr("الإسبانية")
        case "de": return tr("الألمانية")
        default: return ownName
        }
    }

    /// "en-GB" → English; nil for a language the app does not have.
    public static func of(_ identifier: String?) -> WaqarLanguage? {
        guard let identifier else { return nil }
        if let exact = allCases.first(where: { $0.code.lowercased() == identifier.lowercased() }) { return exact }
        guard let first = identifier.split(whereSeparator: { $0 == "-" || $0 == "_" }).first else { return nil }
        return WaqarLanguage(rawValue: first.lowercased())
    }
}

/// The words on screen. The Arabic in the source is the key, so Arabic needs no file, and a word that a
/// language lacks shows in English (D282), or in Arabic when English lacks it too, rather than as a code.
public enum WaqarWords {
    private final class Chosen: @unchecked Sendable {
        let lock = NSLock()
        var language = WaqarLanguage.arabic
        var table: [String: String] = [:]
        /// D282: English, for the words another language lacks.
        var english: [String: String] = [:]
        /// D240: the owner's words from the control panel, by language code.
        var panelWords: [String: [String: String]] = [:]
        /// D243: the panel's languages whose files are on the phone.
        var downloaded: [WaqarLanguage] = []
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

    /// `english` is the English file, for the words that `table` lacks.
    public static func use(_ language: WaqarLanguage, table: [String: String] = [:], english: [String: String] = [:]) {
        read { $0.language = language; $0.table = table; $0.english = english }
    }

    /// D243: the panel's languages whose files are on the phone, in its order (never one inside the app).
    public static var downloadedLanguages: [WaqarLanguage] { read { $0.downloaded } }

    public static func register(_ languages: [WaqarLanguage]) {
        var kept: [WaqarLanguage] = []
        for language in languages where !language.isBuiltIn && !kept.contains(language) { kept.append(language) }
        read { $0.downloaded = kept }
    }

    /// D243: the words of a downloaded language, `{"Arabic key": "word"}`, minus those that lose or add a `{}`
    /// (the D240 rule). Nil when the file is not that.
    public static func table(fromFile data: Data) -> [String: String]? {
        guard let table = try? JSONDecoder().decode([String: String].self, from: data) else { return nil }
        return table.filter {
            !$0.key.isEmpty && !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && slotCount($0.key) == slotCount($0.value)
        }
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
        guard let table = table(of: language, in: bundle) else { use(.arabic); return false }
        use(language, table: table, english: language == .english ? [:] : self.table(of: .english, in: bundle) ?? [:])
        return true
    }

    /// A language's own file in `bundle`.
    public static func table(of language: WaqarLanguage, in bundle: Bundle) -> [String: String]? {
        guard let url = bundle.url(forResource: "waqar_words_\(language.code)", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([String: String].self, from: data)
    }

    /// A word that means two things says which after a bar: «ساعة|عدّاد» is an hour on the countdown.
    static func of(_ arabic: String) -> String {
        let found = read { words -> String? in
            if let own = words.panelWords[words.language.code]?[arabic] ?? words.table[arabic] { return own }
            guard words.language != .arabic, words.language != .english else { return nil }
            return words.panelWords["en"]?[arabic] ?? words.english[arabic]
        }
        if let found { return found }
        guard let bar = arabic.firstIndex(of: "|") else { return arabic }
        return String(arabic[..<bar])
    }

    /// Which form of a counted word goes with a number.
    enum CountForm { case one, few, other }

    /// Russian counts in three forms (1 аят, 2 аята, 5 аятов, but 11 аятов); in French, Hindi, Bengali and Persian
    /// nothing is singular too; the other languages have the singular for one alone.
    static func form(_ value: Int, language: String) -> CountForm {
        let n = abs(value)
        switch language {
        case "ru":
            if (11...14).contains(n % 100) { return .other }
            return n % 10 == 1 ? .one : (2...4).contains(n % 10) ? .few : .other
        case "fr", "hi", "bn", "fa": return n < 2 ? .one : .other
        default: return n == 1 ? .one : .other
        }
    }

    /// The word beside a number in another language, by its Arabic singular and plural. The form for 2–4 is written in
    /// the language's file after the plural's key, «آيات|few»; without it the plural serves.
    public static func counted(_ value: Int, singular: String, plural: String) -> String {
        switch form(value, language: language.code) {
        case .one: return of(singular)
        case .other: return of(plural)
        case .few:
            let key = plural + "|few"
            return read { $0.panelWords[$0.language.code]?[key] ?? $0.table[key] } ?? of(plural)
        }
    }

    /// The surah's name in the language on screen; nil in Arabic, which has the mushaf's own.
    public static func surah(_ number: Int) -> String? { read { $0.table["surah.\(number)"] ?? $0.english["surah.\(number)"] } }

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
