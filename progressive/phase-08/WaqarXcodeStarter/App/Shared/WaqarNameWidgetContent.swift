import Foundation
import WaqarPresentationCore

/// D268: what the app hands the «اسم اليوم» widget through the shared App Group: the names of the coming days, each with
/// its shortest verse and its photo made small, so the widget changes by itself at midnight. Nil while the names are hidden.
struct WaqarNameWidgetContent: Codable, Equatable {
    struct Day: Codable, Equatable {
        /// The local day, "yyyy-MM-dd".
        var day: String
        var name: String
        /// How it is said, for the languages read from the left.
        var latin: String?
        var verse: String?
        /// «الملك 14»
        var place: String?
        var tint: UInt32
        /// The photo's file in the shared folder; nil until it is there.
        var photo: String?
    }

    var days: [Day]
    /// The names' size, as chosen on the panel (D267).
    var size: Double

    static let kind = "waqar.widget.nameOfDay"
    static let storeKey = "waqar.names.widget"

    static func key(_ date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    func on(_ date: Date, timeZone: TimeZone = .current) -> Day? {
        let wanted = Self.key(date, timeZone: timeZone)
        return days.first { $0.day == wanted }
    }

    static func load(from defaults: UserDefaults?) -> WaqarNameWidgetContent? {
        defaults?.data(forKey: storeKey).flatMap { try? JSONDecoder().decode(WaqarNameWidgetContent.self, from: $0) }
    }

    /// True when the stored content changed.
    static func save(_ content: WaqarNameWidgetContent?, to defaults: UserDefaults?) -> Bool {
        guard let defaults, load(from: defaults) != content else { return false }
        if let content, let data = try? JSONEncoder().encode(content) { defaults.set(data, forKey: storeKey) }
        else { defaults.removeObject(forKey: storeKey) }
        return true
    }

    static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WaqarWidgetStorage.appGroup)?
            .appendingPathComponent("NameWidget", isDirectory: true)
    }
}
