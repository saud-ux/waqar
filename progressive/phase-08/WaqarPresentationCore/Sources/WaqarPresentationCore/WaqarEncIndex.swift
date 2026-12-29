import Foundation

/// D282: what can be downloaded from the owner's bucket: the meanings of the Quran, the tafsirs, the meanings of the
/// adhkar and of the names of Allah, from the IslamHouse sites as published. The list is `index.json`; each file is
/// gzip whose size and SHA-256 are in the list. Android reads the same files.
public enum WaqarEncKind: String, Codable, CaseIterable, Sendable {
    case meanings, tafsirs, adhkar, names
}

/// One file of the list.
public struct WaqarEncItem: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    /// The site's own code of the language.
    public let language: String
    public let native: String
    public let english: String
    public let dir: String
    public let title: String
    public let version: String
    public let lastUpdate: Int?
    public let publisher: String
    public let source: String
    public let url: String
    /// Under the base address: `meanings/<key>-<version>.json.gz`.
    public let file: String
    public let bytes: Int
    public let sha256: String
    public let isDefault: Bool

    private enum Key: String, CodingKey {
        case id, language, native, english, dir, title, version, lastUpdate, publisher, source, url, file, bytes, sha256
        case isDefault = "default"
    }

    public init(id: String, language: String, native: String = "", english: String = "", dir: String = "ltr", title: String = "",
                version: String, lastUpdate: Int? = nil, publisher: String = "", source: String = "", url: String = "",
                file: String, bytes: Int, sha256: String, isDefault: Bool = false) {
        self.id = id
        self.language = language
        self.native = native
        self.english = english
        self.dir = dir
        self.title = title
        self.version = version
        self.lastUpdate = lastUpdate
        self.publisher = publisher
        self.source = source
        self.url = url
        self.file = file
        self.bytes = bytes
        self.sha256 = sha256
        self.isDefault = isDefault
    }

    /// Only what the app cannot do without is asked for; the rest may be missing.
    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Key.self)
        func text(_ key: Key) -> String { ((try? fields.decodeIfPresent(String.self, forKey: key)) ?? nil) ?? "" }
        id = try fields.decode(String.self, forKey: .id)
        language = try fields.decode(String.self, forKey: .language)
        native = text(.native)
        english = text(.english)
        dir = text(.dir)
        title = text(.title)
        version = try fields.decode(String.self, forKey: .version)
        lastUpdate = (try? fields.decodeIfPresent(Int.self, forKey: .lastUpdate)) ?? nil
        publisher = text(.publisher)
        source = text(.source)
        url = text(.url)
        file = try fields.decode(String.self, forKey: .file)
        bytes = try fields.decode(Int.self, forKey: .bytes)
        sha256 = try fields.decode(String.self, forKey: .sha256)
        isDefault = ((try? fields.decodeIfPresent(Bool.self, forKey: .isDefault)) ?? nil) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: Key.self)
        try fields.encode(id, forKey: .id)
        try fields.encode(language, forKey: .language)
        try fields.encode(native, forKey: .native)
        try fields.encode(english, forKey: .english)
        try fields.encode(dir, forKey: .dir)
        try fields.encode(title, forKey: .title)
        try fields.encode(version, forKey: .version)
        try fields.encodeIfPresent(lastUpdate, forKey: .lastUpdate)
        try fields.encode(publisher, forKey: .publisher)
        try fields.encode(source, forKey: .source)
        try fields.encode(url, forKey: .url)
        try fields.encode(file, forKey: .file)
        try fields.encode(bytes, forKey: .bytes)
        try fields.encode(sha256, forKey: .sha256)
        try fields.encode(isDefault, forKey: .isDefault)
    }

    public var isRightToLeft: Bool { dir == "rtl" }
    /// The page of the source, only over https.
    public var link: URL? { WaqarEncItem.link(url) }

    static func link(_ text: String) -> URL? {
        guard text.hasPrefix("https://"), let url = URL(string: text), url.host?.isEmpty == false else { return nil }
        return url
    }

    public static let maxBytes = 16 * 1024 * 1024

    /// A row the app can fetch and check: its file is in its kind's folder and nowhere else.
    func isSafe(_ kind: WaqarEncKind) -> Bool {
        id.range(of: "^[A-Za-z0-9._-]{1,80}$", options: .regularExpression) != nil && !id.contains("..")
            && !language.isEmpty && !version.isEmpty
            && file.range(of: "^\(kind.rawValue)/[A-Za-z0-9._-]{1,110}\\.json\\.gz$", options: .regularExpression) != nil
            && !file.contains("..") && (1...Self.maxBytes).contains(bytes)
            && sha256.range(of: "^[0-9a-fA-F]{64}$", options: .regularExpression) != nil
    }

    /// The downloaded bytes are the ones listed: the size, then the SHA-256 (`digest` gives it in hex).
    public func isGenuine(_ data: Data, digest: (Data) -> String) -> Bool {
        data.count == bytes && digest(data).lowercased() == sha256.lowercased()
    }

    /// Another version of the same thing, or the same version made again.
    public func isNewer(than old: WaqarEncItem) -> Bool {
        id == old.id && (version != old.version || sha256.lowercased() != old.sha256.lowercased())
    }

    /// «1.4», in megabytes of 1,000,000 bytes, never below 0.1.
    public static func megabytes(_ bytes: Int) -> String {
        let tenths = max(1, Int((Double(bytes) / 100_000).rounded()))
        return tenths % 10 == 0 ? "\(tenths / 10)" : "\(tenths / 10).\(tenths % 10)"
    }
}

/// `index.json`. A row that is not right is left out; a list of another format is refused whole.
public struct WaqarEncIndex: Decodable, Equatable, Sendable {
    public static let fileName = "index.json"
    public static let maxBytes = 2 * 1024 * 1024
    public let made: String
    private let lists: [WaqarEncKind: [WaqarEncItem]]

    private struct Lenient: Decodable {
        let item: WaqarEncItem?
        init(from decoder: Decoder) throws { item = try? WaqarEncItem(from: decoder) }
    }

    private enum Key: String, CodingKey { case format, made, meanings, tafsirs, adhkar, names }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Key.self)
        guard try fields.decode(Int.self, forKey: .format) == 1 else {
            throw DecodingError.dataCorruptedError(forKey: .format, in: fields, debugDescription: "format")
        }
        made = try fields.decodeIfPresent(String.self, forKey: .made) ?? ""
        var lists: [WaqarEncKind: [WaqarEncItem]] = [:]
        for (key, kind) in [(Key.meanings, WaqarEncKind.meanings), (.tafsirs, .tafsirs), (.adhkar, .adhkar), (.names, .names)] {
            var seen: Set<String> = []
            lists[kind] = (try fields.decodeIfPresent([Lenient].self, forKey: key) ?? []).compactMap(\.item)
                .filter { $0.isSafe(kind) && seen.insert($0.id).inserted }
        }
        self.lists = lists
    }

    public init(data: Data) throws { self = try JSONDecoder().decode(WaqarEncIndex.self, from: data) }

    public func items(_ kind: WaqarEncKind) -> [WaqarEncItem] { lists[kind] ?? [] }
    public func item(_ kind: WaqarEncKind, id: String) -> WaqarEncItem? { items(kind).first { $0.id == id } }
    /// The language's own file: the one marked `default`, or its first.
    public func item(_ kind: WaqarEncKind, language: String) -> WaqarEncItem? { Self.pick(items(kind), language: language) }

    static func pick(_ items: [WaqarEncItem], language: String) -> WaqarEncItem? {
        let mine = items.filter { $0.language.lowercased() == language.lowercased() }
        return mine.first(where: \.isDefault) ?? mine.first
    }

    /// The languages whose native or English name, or title, has `text` in it.
    public static func search(_ items: [WaqarEncItem], _ text: String) -> [WaqarEncItem] {
        let wanted = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wanted.isEmpty else { return items }
        return items.filter { item in
            [item.native, item.english, item.title, item.language].contains {
                $0.range(of: wanted, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
    }
}

/// A file of a kind, wherever it is.
public struct WaqarEncRef: Hashable, Codable, Sendable {
    public let kind: WaqarEncKind
    public let id: String
    public init(_ kind: WaqarEncKind, _ id: String) {
        self.kind = kind
        self.id = id
    }
}

/// What is on the phone, as it was checked when it came. Kept beside the files as `installed.json`.
public struct WaqarEncInstalled: Codable, Equatable, Sendable {
    public struct Entry: Codable, Equatable, Sendable {
        public let kind: WaqarEncKind
        public let item: WaqarEncItem
        public var ref: WaqarEncRef { WaqarEncRef(kind, item.id) }
    }

    public private(set) var entries: [Entry]
    public init(entries: [Entry] = []) { self.entries = entries }

    /// The name of a file on the phone: `meanings~turkish_rwwad-1.0.2.json.gz`.
    public static func fileName(_ item: WaqarEncItem) -> String { item.file.replacingOccurrences(of: "/", with: "~") }

    public func item(_ ref: WaqarEncRef) -> WaqarEncItem? { entries.first { $0.ref == ref }?.item }
    public func items(_ kind: WaqarEncKind) -> [WaqarEncItem] { entries.filter { $0.kind == kind }.map(\.item) }
    public func item(_ kind: WaqarEncKind, language: String) -> WaqarEncItem? { WaqarEncIndex.pick(items(kind), language: language) }

    /// The new version takes the old one's place.
    public mutating func put(_ kind: WaqarEncKind, _ item: WaqarEncItem) {
        let entry = Entry(kind: kind, item: item)
        if let at = entries.firstIndex(where: { $0.ref == entry.ref }) { entries[at] = entry } else { entries.append(entry) }
    }

    public mutating func remove(_ ref: WaqarEncRef) { entries.removeAll { $0.ref == ref } }

    /// Only what still has its file, with its size; the folder may have been emptied.
    public func kept(sizeOf: (String) -> Int?) -> WaqarEncInstalled {
        WaqarEncInstalled(entries: entries.filter { $0.item.isSafe($0.kind) && sizeOf(Self.fileName($0.item)) == $0.item.bytes })
    }

    /// Files no entry speaks of: an old version, or one whose download stopped half way.
    public func strays(in names: [String]) -> [String] {
        let known = Set(entries.map { Self.fileName($0.item) })
        return names.filter { $0.hasSuffix(".json.gz") && !known.contains($0) }
    }

    /// The newer file of what is on the phone.
    public func update(_ ref: WaqarEncRef, in index: WaqarEncIndex?) -> WaqarEncItem? {
        guard let mine = item(ref), let listed = index?.item(ref.kind, id: ref.id), listed.isNewer(than: mine) else { return nil }
        return listed
    }
}

/// The two files inside the app: they are read without the network, and a newer one can be downloaded over them.
public enum WaqarEncBundled {
    public static let english = WaqarEncItem(
        id: "english_rwwad", language: "en", native: "English", english: "English", dir: "ltr",
        title: "English Translation - Rowwad Translation Center", version: "1.0.22", publisher: "Rowwad Translation Center",
        source: "QuranEnc.com", url: "https://quranenc.com/en/browse/english_rwwad", file: "", bytes: 0, sha256: "", isDefault: true)
}

/// «لغة معاني القرآن» as saved, and what it shows.
public enum WaqarMeaningChoice {
    /// Saved for «بدون»; nothing saved follows the language of the app.
    public static let none = "none"

    /// The meanings to show among those on the phone. The person's own choice comes first; a choice whose file is gone,
    /// and no choice, follow the app's language, which has none in Arabic.
    public static func shown(saved: String?, language: String, onPhone: [WaqarEncItem]) -> WaqarEncItem? {
        if saved == none { return nil }
        if let saved, let item = onPhone.first(where: { $0.id == saved }) { return item }
        return language == "ar" ? nil : WaqarEncIndex.pick(onPhone, language: language)
    }

    /// The bundled English, unless its newer version came, then the downloaded ones.
    public static func onPhone(_ installed: WaqarEncInstalled) -> [WaqarEncItem] {
        let downloaded = installed.items(.meanings)
        return downloaded.contains { $0.id == WaqarEncBundled.english.id } ? downloaded : [WaqarEncBundled.english] + downloaded
    }

    /// The file that says the names' meanings in a language: its own, or the English one when the source has none in it
    /// (French, Spanish and German); the page then says which language it is.
    public static func own(_ kind: WaqarEncKind, language: String, in items: [WaqarEncItem]) -> WaqarEncItem? {
        guard language != "ar" else { return nil }
        return WaqarEncIndex.pick(items, language: language) ?? (kind == .names ? WaqarEncIndex.pick(items, language: "en") : nil)
    }

    /// What the one question offers a language: its meanings of the Quran, the adhkar and the names that are not on the
    /// phone yet. Empty for Arabic.
    public static func offer(language: String, index: WaqarEncIndex, installed: WaqarEncInstalled) -> [WaqarEncInstalled.Entry] {
        guard language != "ar" else { return [] }
        return [WaqarEncKind.meanings, .adhkar, .names].compactMap { kind in
            guard let item = own(kind, language: language, in: index.items(kind)) else { return nil }
            let here = own(kind, language: language, in: kind == .meanings ? onPhone(installed) : installed.items(kind))
            return here == nil ? WaqarEncInstalled.Entry(kind: kind, item: item) : nil
        }
    }
}

extension WaqarEncBundled {
    /// At-Tafsir Al-Muyassar in the app (`tafsir_arabic_moyassar.json.gz`), so it is there without the network.
    public static let moyassarVersion = "1.0.1"

    /// The version inside the app; nil for what is only downloaded.
    public static func version(_ ref: WaqarEncRef) -> String? {
        switch ref {
        case WaqarEncRef(.meanings, english.id): return english.version
        case WaqarEncRef(.tafsirs, WaqarTafsirKey.moyassar.rawValue): return moyassarVersion
        default: return nil
        }
    }
}

/// The person's choice of the meanings, and one tapped before it was on the phone. The last tap is the one that counts:
/// a language that arrives after another was chosen does not take its place.
public struct WaqarMeaningPick: Equatable, Sendable {
    /// As `WaqarMeaningChoice.shown` reads it.
    public private(set) var saved: String?
    public private(set) var awaited: String?

    public init(saved: String?) { self.saved = saved }

    /// A choice that needs no download: a file on the phone, «بدون ترجمة», or nil for the app's language.
    public mutating func choose(_ id: String?) {
        saved = id
        awaited = nil
    }

    /// A row was tapped; true when it must be downloaded first.
    public mutating func tap(_ id: String, isOnPhone: Bool) -> Bool {
        if isOnPhone { choose(id) } else { awaited = id }
        return !isOnPhone
    }

    /// Its download was cancelled.
    public mutating func drop(_ id: String) { if awaited == id { awaited = nil } }

    /// Files came or went; true when the one waited for is here and is now the choice.
    public mutating func arrived(isOnPhone: (String) -> Bool) -> Bool {
        guard let id = awaited, isOnPhone(id) else { return false }
        choose(id)
        return true
    }
}

/// Why a download did not end well, so that the person is told what helps.
public enum WaqarEncFailure: Equatable, Sendable {
    case noSpace
    case other

    /// The phone's «no space» is said by the file system, by Foundation and by the network loader, one inside the other.
    public static func of(_ error: Error) -> WaqarEncFailure {
        var next: NSError? = error as NSError
        for _ in 0..<8 {
            guard let now = next else { break }
            switch (now.domain, now.code) {
            // NSFileWriteOutOfSpaceError; ENOSPC and EDQUOT; NSURLErrorCannotWriteToFile.
            case (NSCocoaErrorDomain, 640), (NSPOSIXErrorDomain, 28), (NSPOSIXErrorDomain, 69), (NSURLErrorDomain, -3003): return .noSpace
            default: next = now.userInfo[NSUnderlyingErrorKey] as? NSError
            }
        }
        return .other
    }
}
