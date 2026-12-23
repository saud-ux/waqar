import Foundation
import WaqarPrayerCore

/// D243 `quick_cities` and `extra_cities` (docs/backend/app-config/D243-apps.md, C). Missing or bad: the app's own
/// quick cities and no extra places; inside a list a bad item is skipped.
enum WaqarPanelCities {
    static let quickKey = "quick_cities"
    static let extraKey = "extra_cities"
    static let maxExtra = 50
    static let quickRange = 2...16
    /// Riyadh, Makkah, Madinah, Jeddah, Dammam, Abha, Tabuk and Hail, by their numbers in the city list.
    static let ownQuick = [108410, 104515, 109223, 105343, 110336, 110690, 101628, 106281]

    /// An extra place's "x-…" as the number the city list keeps it by: below zero, so never a GeoNames id,
    /// and the same on every opening (FNV-1a of the id).
    static func number(for id: String) -> Int {
        var hash: UInt32 = 2_166_136_261
        for byte in id.utf8 {
            hash ^= UInt32(byte)
            hash = hash &* 16_777_619
        }
        return -Int(hash) - 1
    }

    static func isExtraID(_ text: String) -> Bool {
        text.range(of: "^x-[a-z0-9-]{1,40}$", options: .regularExpression) != nil
    }

    /// The panel's extra places. `country` gives the names of a country code from the bundled list.
    static func extra(_ value: Any?, country: (String) -> (arabic: String, english: String)?) -> [WaqarCity] {
        guard let list = value as? [Any] else { return [] }
        var result: [WaqarCity] = []
        var seen = Set<String>()
        for item in list where result.count < maxExtra {
            guard let fields = item as? [String: Any],
                  let id = (fields["id"] as? String)?.trimmingCharacters(in: .whitespaces), isExtraID(id), !seen.contains(id),
                  let english = name(fields["name_en"]),
                  let code = (fields["country"] as? String)?.trimmingCharacters(in: .whitespaces).uppercased(),
                  code.range(of: "^[A-Z]{2}$", options: .regularExpression) != nil,
                  let lat = number(fields["lat"]), let lon = number(fields["lon"]),
                  WaqarCoordinates(latitude: lat, longitude: lon) != nil,
                  let zone = (fields["zone"] as? String)?.trimmingCharacters(in: .whitespaces),
                  TimeZone(identifier: zone) != nil else { continue }
            seen.insert(id)
            let names = country(code)
            result.append(WaqarCity(id: number(for: id), nameArabic: name(fields["name_ar"]) ?? "", nameEnglish: english,
                                    countryCode: code, countryArabic: names?.arabic ?? "", countryEnglish: names?.english ?? code,
                                    regionArabic: "", regionEnglish: "", latitude: lat, longitude: lon,
                                    timeZoneIdentifier: zone, population: 0))
        }
        return result
    }

    /// The quick cities in the panel's order: GeoNames numbers or extra "x-…" ids that `exists` knows.
    /// The app's own when the list is not 2–16 items or fewer than 2 are known.
    static func quick(_ value: Any?, exists: (Int) -> Bool) -> [Int] {
        guard let list = value as? [Any], quickRange.contains(list.count) else { return ownQuick }
        var result: [Int] = []
        for item in list {
            let id: Int?
            if let text = item as? String {
                let trimmed = text.trimmingCharacters(in: .whitespaces)
                id = isExtraID(trimmed) ? number(for: trimmed) : nil
            } else if let value = item as? NSNumber, WaqarRemoteConfig.flag(value) == nil, let whole = Int(exactly: value.doubleValue), whole > 0 {
                id = whole
            } else {
                id = nil
            }
            if let id, exists(id), !result.contains(id) { result.append(id) }
        }
        return result.count >= quickRange.lowerBound ? result : ownQuick
    }

    private static func name(_ value: Any?) -> String? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty, text.count <= 60 else { return nil }
        return text
    }

    private static func number(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber, WaqarRemoteConfig.flag(number) == nil, number.doubleValue.isFinite else { return nil }
        return number.doubleValue
    }
}
