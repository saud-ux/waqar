import Foundation

/// D293: what the app hands the «حديث اليوم» widget through the shared App Group: the words of the coming days' hadiths, so the
/// widget changes by itself at midnight. Nothing there while the hadiths are hidden.
struct WaqarHadithWidgetContent: Codable, Equatable {
    struct Day: Codable, Equatable {
        /// The local day, "yyyy-MM-dd".
        var day: String
        var text: String
    }

    var days: [Day]

    static let kind = "waqar.widget.hadithOfDay"
    static let storeKey = "waqar.hadiths.widget"

    func on(_ date: Date, timeZone: TimeZone = .current) -> Day? {
        let wanted = WaqarNameWidgetContent.key(date, timeZone: timeZone)
        return days.first { $0.day == wanted }
    }

    static func load(from defaults: UserDefaults?) -> WaqarHadithWidgetContent? {
        defaults?.data(forKey: storeKey).flatMap { try? JSONDecoder().decode(WaqarHadithWidgetContent.self, from: $0) }
    }

    /// True when the stored content changed.
    static func save(_ content: WaqarHadithWidgetContent?, to defaults: UserDefaults?) -> Bool {
        guard let defaults, load(from: defaults) != content else { return false }
        if let content, let data = try? JSONEncoder().encode(content) { defaults.set(data, forKey: storeKey) }
        else { defaults.removeObject(forKey: storeKey) }
        return true
    }

    /// A hadith of the bundled list inside the widget (Widgets/DayPhotos, made by tools/build_day_photos.py), for the phone's
    /// list of widgets before the app has been opened. Nil in the app.
    static let sample: Day? = Bundle.main.url(forResource: "waqar_hadith_sample", withExtension: "json")
        .flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Day.self, from: $0) }
}
