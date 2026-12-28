import Foundation
import WaqarWords

/// «أسماء الله الحسنى» (D266): the file `waqar_names.json`, the same one Android reads. One name a day, in the
/// file's order, around and around. `reviewed` is false until a scholar has read the list: until then only builds
/// that are not from the App Store show any of it.
public struct WaqarNamesOfAllah: Decodable, Sendable {
    /// A verse with the name in it. Only its place is stored: the words come from the official mushaf.
    public struct Verse: Decodable, Hashable, Sendable {
        public let surah: Int
        public let ayah: Int
        public let tafsir: String
    }

    /// `verses` is empty for a name from the Sunnah, whose hadith waits for the scholar.
    public struct Name: Decodable, Hashable, Identifiable, Sendable {
        public let id: Int
        public let name: String
        public let verses: [Verse]
        /// A few words quoted from the tafsir of `meaningSurah`:`meaningAyah`.
        public let meaning: String?
        public let meaningSurah: Int?
        public let meaningAyah: Int?
        public let photo: String
        /// The page's colour under the photo, taken from the photo itself: `#rrggbb`.
        public let tint: String
        /// How dark the veil over the photo is, so the name reads on it.
        public let veil: Double

        public var tintRGB: UInt32 { UInt32(tint.dropFirst(), radix: 16) ?? 0x0D1A15 }
    }

    /// What a name's share card says under the name.
    public enum CardText: String, CaseIterable, Identifiable, Sendable {
        case ayah, tafsir, both, none
        public var id: String { rawValue }
        public var title: String {
            switch self {
            case .ayah: return tr("الآية")
            case .tafsir: return tr("الشرح")
            case .both: return tr("الآية والشرح")
            case .none: return tr("بدون")
            }
        }
        public var hasAyah: Bool { self == .ayah || self == .both }
        public var hasTafsir: Bool { self == .tafsir || self == .both }

        /// A name with no verse yet has only itself to show.
        public static func choices(for name: Name) -> [CardText] { name.verses.isEmpty ? [.none] : allCases }
    }

    public let reviewed: Bool
    public let tafsirName: String
    public let firstDay: String
    public let firstName: Int
    public let names: [Name]

    public init(data: Data) throws {
        self = try JSONDecoder().decode(WaqarNamesOfAllah.self, from: data)
        guard Set(names.map(\.id)).count == names.count, names.contains(where: { $0.id == firstName }),
              Self.dayNumber(firstDay) != nil else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "names"))
        }
    }

    // MARK: - The name of the day

    /// The local day of `date` in `timeZone`, as whole days that do not depend on the clock or summer time.
    private static func dayNumber(_ date: Date, _ timeZone: TimeZone) -> Int {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = timeZone
        let parts = local.dateComponents([.year, .month, .day], from: date)
        return dayNumber(parts)
    }

    private static func dayNumber(_ text: String) -> Int? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return dayNumber(DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    private static func dayNumber(_ parts: DateComponents) -> Int {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return utc.date(from: parts).map { Int(($0.timeIntervalSince1970 / 86_400).rounded()) } ?? 0
    }

    private func index(on date: Date, _ timeZone: TimeZone) -> Int {
        let start = names.firstIndex { $0.id == firstName } ?? 0
        let days = Self.dayNumber(date, timeZone) - (Self.dayNumber(firstDay) ?? 0)
        let place = (start + days) % names.count
        return place < 0 ? place + names.count : place
    }

    public func ofDay(_ date: Date, timeZone: TimeZone) -> Name { names[index(on: date, timeZone)] }

    /// From today's name on, then around to the one before it.
    public func fromToday(_ date: Date, timeZone: TimeZone) -> [Name] {
        let at = index(on: date, timeZone)
        return Array(names[at...] + names[..<at])
    }

    public func daysUntil(_ name: Name, from date: Date, timeZone: TimeZone) -> Int {
        let place = names.firstIndex { $0.id == name.id } ?? 0
        return (place - index(on: date, timeZone) + names.count) % names.count
    }

    /// «اسم اليوم · الاثنين 19 رجب», or when it comes: «سيكون اسم اليوم الخميس 22 رجب، بعد 3 أيام».
    public func dayText(_ name: Name, from date: Date, timeZone: TimeZone) -> String {
        let days = daysUntil(name, from: date, timeZone: timeZone)
        let day = Self.hijriDay(date, plus: days, timeZone: timeZone)
        switch days {
        case 0: return tr("اسم اليوم · {}", day)
        case 1: return tr("سيكون اسم اليوم غدًا، {}", day)
        default: return tr("سيكون اسم اليوم {}، بعد {}", day, WaqarArabic.days(days))
        }
    }

    /// «الاثنين 19 رجب», by the Umm al-Qura calendar like every Hijri date in the app (D72).
    private static func hijriDay(_ date: Date, plus days: Int, timeZone: TimeZone) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        let day = gregorian.date(byAdding: .day, value: days, to: date) ?? date
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = timeZone
        let parts = hijri.dateComponents([.day, .month], from: day)
        let weekdays = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
        let weekday = tr(weekdays[(gregorian.component(.weekday, from: day) - 1) % 7])
        return "\(weekday) \(parts.day ?? 1) \(WaqarArabic.hijriMonthName(parts.month ?? 1))"
    }

    // MARK: - Search

    /// Names with `text` in them; the forms of alif, ya, waw and ta marbuta count as one letter.
    public func search(_ text: String) -> [Name] {
        let wanted = Self.plain(text)
        return wanted.isEmpty ? names : names.filter { Self.plain($0.name).contains(wanted) }
    }

    static func plain(_ text: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in text.trimmingCharacters(in: .whitespaces).unicodeScalars {
            switch scalar {
            case "\u{064B}"..."\u{0652}": continue
            case "أ", "إ", "آ", "ٱ": result.append("ا")
            case "ى", "ئ": result.append("ي")
            case "ؤ": result.append("و")
            case "ة": result.append("ه")
            default: result.append(scalar)
            }
        }
        return String(result)
    }
}
