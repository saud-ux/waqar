import Foundation
import WaqarPresentationCore
import WidgetKit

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
        /// The photo's files in the shared folder, one for each `Shape`; nil until they are there.
        var photo: String?
    }

    /// The photo is cut and made small by the app, once for each size: a widget has about 30 MB for everything, and three
    /// or four days of one tall photo (6.5 MB each when drawn) ended it before the small and large sizes were made.
    enum Shape: String, CaseIterable {
        case small, medium, large

        init?(_ family: WidgetFamily) {
            switch family {
            case .systemSmall: self = .small
            case .systemMedium: self = .medium
            case .systemLarge: self = .large
            default: return nil
            }
        }

        var pixels: CGSize {
            switch self {
            case .small: return CGSize(width: 480, height: 480)
            case .medium: return CGSize(width: 1000, height: 470)
            case .large: return CGSize(width: 800, height: 838)
            }
        }

        func file(_ photo: String) -> String { photo + "." + rawValue + ".jpg" }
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

    /// A name with its verse and photo inside the widget (Widgets/NameSample, made by tools/build_name_sample.py): what the
    /// phone's list of widgets shows before the app has been opened. Nil in the app, which has no need of it.
    static let sample: Day? = Bundle.main.url(forResource: "waqar_name_sample", withExtension: "json")
        .flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Day.self, from: $0) }

    /// Where a photo of `day` is for `shape`.
    static func photo(_ day: Day, _ shape: Shape) -> URL? {
        guard let photo = day.photo else { return nil }
        if photo == sample?.photo { return Bundle.main.url(forResource: photo + "." + shape.rawValue, withExtension: "jpg") }
        return folder?.appendingPathComponent(shape.file(photo))
    }

    static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WaqarWidgetStorage.appGroup)?
            .appendingPathComponent("NameWidget", isDirectory: true)
    }
}
