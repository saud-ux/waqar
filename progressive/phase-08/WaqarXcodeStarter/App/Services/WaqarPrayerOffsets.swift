import Foundation
import WaqarPrayerCore

/// D243 `prayer_offsets`: whole minutes, −3…3, the control panel adds on top of the calculation (after its own
/// rounding and Ramadan's Isha +30). The shown times, the notices and the widgets all read the moved day.
/// A missing key or a bad value is 0; each prayer alone.
struct WaqarPrayerOffsets: Equatable {
    static let key = "prayer_offsets"
    static let range = -3...3

    var minutes: [WaqarPrayer: Int] = [:]
    var sunrise = 0

    var isEmpty: Bool { sunrise == 0 && minutes.values.allSatisfy { $0 == 0 } }

    static func decode(_ value: Any?) -> WaqarPrayerOffsets {
        var result = WaqarPrayerOffsets()
        guard let fields = value as? [String: Any] else { return result }
        func whole(_ name: String) -> Int {
            guard let number = fields[name] as? NSNumber, WaqarRemoteConfig.flag(number) == nil,
                  let value = Int(exactly: number.doubleValue), range.contains(value) else { return 0 }
            return value
        }
        for prayer in WaqarPrayer.allCases {
            let value = whole(prayer.rawValue)
            if value != 0 { result.minutes[prayer] = value }
        }
        result.sunrise = whole("sunrise")
        return result
    }

    /// The day with each time moved; the day as it was if the moved times would not be a valid day.
    func apply(_ day: WaqarPrayerDay) -> WaqarPrayerDay {
        guard !isEmpty else { return day }
        var times = day.times
        for (prayer, value) in minutes { times[prayer] = times[prayer]?.addingTimeInterval(TimeInterval(value * 60)) }
        let sunriseTime = day.sunrise?.addingTimeInterval(TimeInterval(sunrise * 60))
        return WaqarPrayerDay(localDay: day.localDay, timeZoneIdentifier: day.timeZoneIdentifier, cityName: day.cityName,
                              times: times, sunrise: sunriseTime) ?? day
    }

    @MainActor private static var cache: (data: Data?, value: WaqarPrayerOffsets) = (nil, WaqarPrayerOffsets())

    /// What the panel says now (read again only when the key changed).
    @MainActor static var current: WaqarPrayerOffsets {
        let data = WaqarPanel.shared.config.raw[key]
        if data != cache.data { cache = (data, decode(WaqarPanel.shared.config.value(key))) }
        return cache.value
    }
}
