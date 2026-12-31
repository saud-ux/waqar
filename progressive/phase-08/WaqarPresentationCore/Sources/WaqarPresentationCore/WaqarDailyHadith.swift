import Foundation
import WaqarWords

/// «حديث اليوم» (D289): the file `waqar_hadiths.json`, the same one Android reads. A day of the Hijri year with its own hadith
/// has it, then Fridays take theirs in turn, and every other day the general list, around and around. The texts are HadeethEnc's,
/// as published: `intro` + `quote` + `after` is the whole hadith, and nothing here shortens one.
public struct WaqarDailyHadith: Decodable, Sendable {
    public struct Hadith: Decodable, Hashable, Identifiable, Sendable {
        public let id: Int
        public let title: String
        /// The narrator's words before the quotation; empty when the hadith is not one quotation.
        public let intro: String
        public let quote: String
        public let after: String
        /// «متفق عليه»
        public let attribution: String
        public let grade: String
        public let explanation: String
        public let hints: [String]
        public let reference: String
        /// Places in the file's `topics`.
        public let topics: [Int]

        public var link: URL? { URL(string: "https://hadeethenc.com/ar/browse/hadith/\(id)") }
        /// Whether a card on Home has the room for all of it; a longer one is opened to be read, never cut.
        public var fitsCard: Bool { quote.unicodeScalars.count <= 330 }
        /// The size of its letters on the card.
        public var cardSize: Double {
            switch quote.unicodeScalars.count {
            case ...110: return 23
            case ...190: return 21
            case ...260: return 19
            default: return 17.5
            }
        }
    }

    public let reviewed: Bool
    public let topics: [String]
    public let hadiths: [Hadith]
    let firstDay: String
    let general: [Int]
    let friday: [Int]
    /// Hijri "month-day" to the hadith's id.
    let days: [String: Int]

    public static let fileName = "waqar_hadiths"
    /// The panel's row: `{"visible": true, "home": true}`.
    public static let panelKey = "hadith_of_the_day"

    public init(data: Data) throws {
        self = try JSONDecoder().decode(WaqarDailyHadith.self, from: data)
        let known = Set(hadiths.map(\.id))
        guard known.count == hadiths.count, !general.isEmpty, !friday.isEmpty, known.isSuperset(of: general),
              known.isSuperset(of: friday), known.isSuperset(of: days.values), Self.day(firstDay) != nil else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "hadiths"))
        }
    }

    public func hadith(_ id: Int) -> Hadith? { hadiths.first { $0.id == id } }

    public func ofDay(_ date: Date, timeZone: TimeZone) -> Hadith {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = timeZone
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = timeZone
        let parts = hijri.dateComponents([.month, .day], from: date)
        let number = Self.number(local.dateComponents([.year, .month, .day], from: date)) - (Self.day(firstDay) ?? 0)
        let id: Int
        if let own = days["\(parts.month ?? 0)-\(parts.day ?? 0)"] {
            id = own
        } else if local.component(.weekday, from: date) == 6 {
            id = friday[Self.turn(Int((Double(number) / 7).rounded(.down)), friday.count)]
        } else {
            id = general[Self.turn(number, general.count)]
        }
        return hadith(id) ?? hadiths[0]
    }

    /// «حديث اليوم · الاثنين 19 رجب»
    public static func dayText(_ date: Date, timeZone: TimeZone) -> String {
        tr("حديث اليوم · {}", WaqarNamesOfAllah.hijriDay(date, plus: 0, timeZone: timeZone))
    }

    /// Those of one topic, or all of them, that have `text` in their words or title; marks and the forms of letters do not count.
    public func search(_ text: String, topic: Int?) -> [Hadith] {
        let wanted = WaqarNamesOfAllah.plain(text)
        return hadiths.filter { item in
            (topic.map(item.topics.contains) ?? true)
                && (wanted.isEmpty || WaqarNamesOfAllah.plain(item.title).contains(wanted) || WaqarNamesOfAllah.plain(item.quote).contains(wanted))
        }
    }

    private static func turn(_ number: Int, _ count: Int) -> Int { (number % count + count) % count }

    private static func day(_ text: String) -> Int? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        return parts.count == 3 ? number(DateComponents(year: parts[0], month: parts[1], day: parts[2])) : nil
    }

    private static func number(_ parts: DateComponents) -> Int {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return utc.date(from: parts).map { Int(($0.timeIntervalSince1970 / 86_400).rounded()) } ?? 0
    }
}
