import Foundation

/// D243 (section B): what the adhkar, share texts, daily lists, occasions, reciters and languages read from
/// the control panel. Each area reads its own key from `WaqarPanel.shared.config.raw`; a missing or bad key
/// leaves the app as it is.
enum WaqarPanelContent {
    /// The keys of section B. WaqarApp redraws the open pages and the widgets when one of them changes.
    static let keys: Set<String> = ["adhkar", "share_texts", "daily", "occasions", "reciters", "languages"]

    /// D243: one key's JSON as the panel shows it now. Read on the main thread (pages, the session); off it
    /// the app's own is used.
    static func raw(_ key: String) -> Data? {
        guard Thread.isMainThread else { return nil }
        return MainActor.assumeIsolated { WaqarPanel.shared.config.raw[key] }
    }

    static func json(_ data: Data?) -> Any? {
        data.flatMap { try? JSONSerialization.jsonObject(with: $0, options: [.fragmentsAllowed]) }
    }

    /// A panel text: trimmed, not empty, at most `limit` letters; else nil.
    static func text(_ value: Any?, limit: Int) -> String? {
        guard let raw = value as? String else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || text.count > limit ? nil : text
    }

    /// A whole number in `range` (not a Bool); else nil.
    static func number(_ value: Any?, in range: ClosedRange<Int>) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number as CFTypeRef) != CFBooleanGetTypeID() else { return nil }
        let double = number.doubleValue
        guard double.rounded() == double, double >= Double(range.lowerBound), double <= Double(range.upperBound) else { return nil }
        return Int(double)
    }

    /// The number of ayat of each surah in the Hafs mushaf (6236 in all).
    static let ayahCounts = [7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
                             112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53,
                             89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12,
                             12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26,
                             30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6]

    /// "2:255" → (2, 255), only for a verse that is in the mushaf; its text is always read from the mushaf.
    static func verse(_ value: Any?) -> (surah: Int, ayah: Int)? {
        guard let text = value as? String,
              text.range(of: "^[0-9]{1,3}:[0-9]{1,3}$", options: .regularExpression) != nil else { return nil }
        let parts = text.split(separator: ":")
        guard let surah = Int(parts[0]), let ayah = Int(parts[1]), (1...114).contains(surah),
              (1...ayahCounts[surah - 1]).contains(ayah) else { return nil }
        return (surah, ayah)
    }

    /// A file in the bucket `panel-files` (the shared rule, WaqarPanelFiles).
    static func isSafePath(_ path: String) -> Bool { WaqarPanelFiles.isPath(path) }

    static func fileURL(_ path: String) -> URL? { WaqarPanelFiles.url(path) }
}

/// D243: one key's value, worked out again only when the key's JSON changes.
final class WaqarPanelCache<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var filled = false
    private var key: Data?
    private var value: Value?

    func value(for data: Data?, make: (Data?) -> Value) -> Value {
        lock.lock()
        defer { lock.unlock() }
        if filled, key == data, let value { return value }
        let made = make(data)
        filled = true
        key = data
        value = made
        return made
    }
}
