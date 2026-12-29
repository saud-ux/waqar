import Foundation
import WaqarWords

/// «أسماء الله الحسنى» (D266): the file `waqar_names.json`, the same one Android reads. One name a day, in the
/// file's order, around and around. D282: the list says the book it is from (`listSource`), and each text where it was
/// published, which the owner takes as its review (`reviewed`); a list that is not reviewed shows only in builds that are not from
/// the App Store.
public struct WaqarNamesOfAllah: Decodable, Sendable {
    /// A verse with the name in it. Only its place is stored: the words come from the official mushaf.
    public struct Verse: Decodable, Hashable, Sendable {
        public let surah: Int
        public let ayah: Int
        public let tafsir: String
    }

    /// `verses` is empty for a name from the Sunnah, which has its hadith.
    public struct Name: Decodable, Hashable, Identifiable, Sendable {
        public let id: Int
        public let name: String
        /// The name with its vowel marks, as published; `name` is the plain one, to look up and for small places.
        public let nameFull: String?
        /// How the name is said, in Latin letters, for people who do not read Arabic (D268).
        public let latin: String?
        public let verses: [Verse]
        /// A few words quoted from the tafsir of `meaningSurah`:`meaningAyah`.
        public let meaning: String?
        public let meaningSurah: Int?
        public let meaningAyah: Int?
        /// Where the meaning is from when it is not a verse of the list, as the owner wrote it (D267).
        public let meaningSource: String?
        /// The app's own photo, `<photo>.webp`; empty for a name added on the panel.
        public let photo: String
        /// D267: the owner's photo in the bucket `panel-files`, in place of `photo`.
        public let image: String?
        /// The page's colour under the photo, taken from the photo itself: `#rrggbb`.
        public let tint: String
        /// How dark the veil over the photo is, so the name reads on it.
        public let veil: Double
        /// The evidence of a name from the Sunnah, whole as published, and its attribution, grade and source.
        public let hadith: String?
        public let hadithSource: String?
        /// The hadith's grade, as HadeethEnc gives it (D282).
        public let hadithGrade: String?
        public let hadithUrl: String?
        /// D282: the published explanation of the name, with the site it is from and its page there. A `meaning` whose
        /// `source` is written is this one; without it, it is the few words of the tafsir above.
        public let explanation: String?
        public let source: String?
        public let url: String?
        /// The other names the source explains together with this one, in the same text.
        public let meaningSharedWith: [String]
        public var link: URL? { WaqarEncItem.link(url ?? "") }
        public var hadithLink: URL? { WaqarEncItem.link(hadithUrl ?? "") }
        /// The grade, unless the lines of `hadithSource` say it already.
        public var gradeToShow: String? { hadithGrade.flatMap { hadithSource?.contains($0) == true ? nil : $0 } }
        let hidden: Bool

        public var tintRGB: UInt32 {
            let digits = tint.hasPrefix("#") ? tint.dropFirst() : Substring(tint)
            return digits.count == 6 ? UInt32(digits, radix: 16) ?? 0x0D1A15 : 0x0D1A15
        }

        private enum Key: String, CodingKey {
            case id, name, nameFull, latin, verses, meaning, meaningSurah, meaningAyah, meaningSource, photo, image, tint, veil, hadith, hadithSource, hadithGrade, hadithUrl,
                 source, url, meaningSharedWith, hidden
        }

        /// Everything but the id and the name may be missing in a list from the panel.
        public init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy: Key.self)
            func text(_ key: Key) throws -> String? {
                guard let text = try fields.decodeIfPresent(String.self, forKey: key),
                      !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
                return text
            }
            id = try fields.decode(Int.self, forKey: .id)
            name = try fields.decode(String.self, forKey: .name)
            nameFull = try text(.nameFull)
            latin = try text(.latin)
            verses = (try fields.decodeIfPresent([Verse].self, forKey: .verses) ?? [])
                .filter { (1...114).contains($0.surah) && (1...286).contains($0.ayah) }
            source = try text(.source)
            url = try text(.url)
            meaningSharedWith = (try? fields.decodeIfPresent([String].self, forKey: .meaningSharedWith)) ?? []
            let written = try text(.meaning)
            meaning = source == nil ? written : nil
            explanation = source == nil ? nil : written
            meaningSurah = try fields.decodeIfPresent(Int.self, forKey: .meaningSurah)
            meaningAyah = try fields.decodeIfPresent(Int.self, forKey: .meaningAyah)
            meaningSource = try text(.meaningSource)
            photo = try fields.decodeIfPresent(String.self, forKey: .photo) ?? ""
            image = try text(.image).flatMap { WaqarPanelNames.isPath($0) ? $0 : nil }
            tint = try fields.decodeIfPresent(String.self, forKey: .tint) ?? "#0d1a15"
            veil = min(max(try fields.decodeIfPresent(Double.self, forKey: .veil) ?? 0.3, 0), 0.9)
            hadith = try text(.hadith)
            hadithSource = try text(.hadithSource)
            hadithGrade = try text(.hadithGrade)
            hadithUrl = try text(.hadithUrl)
            hidden = try fields.decodeIfPresent(Bool.self, forKey: .hidden) ?? false
        }
    }

    /// What a name's share card says under the name.
    public enum CardText: String, CaseIterable, Identifiable, Sendable {
        case ayah, tafsir, both, meaning, none
        public var id: String { rawValue }
        public var title: String {
            switch self {
            case .ayah: return tr("الآية")
            case .tafsir: return tr("الشرح")
            case .both: return tr("الآية والشرح")
            case .meaning: return tr("المعنى")
            case .none: return tr("بدون")
            }
        }
        public var hasAyah: Bool { self == .ayah || self == .both }
        public var hasTafsir: Bool { self == .tafsir || self == .both }

        public func title(for name: Name) -> String { self == .tafsir && name.verses.isEmpty ? tr("الحديث") : title }

        /// The longest hadith, with its attribution, that a card shows whole; a hadith is never shortened (D282).
        static let hadithRoom = 1000

        /// A name with no verse has its hadith when the card has the room for all of it. The published explanation is
        /// offered when the name has one.
        public static func choices(for name: Name) -> [CardText] {
            let meaning: [CardText] = name.explanation == nil ? [] : [.meaning]
            guard name.verses.isEmpty else { return [.ayah, .tafsir, .both] + meaning + [.none] }
            let fits = name.hadith.map { $0.count + (name.hadithSource?.count ?? 0) <= hadithRoom } ?? false
            return (fits ? [.tafsir] : []) + meaning + [.none]
        }
    }

    /// The tafsir's credit in the words of the permission (D282); another tafsir's name stays as the file has it.
    public var tafsirCredit: String { tafsirName == "التفسير الميسر" ? WaqarTafsirKey.moyassarCredit : tafsirName }

    /// The book the list itself is from.
    public struct ListSource: Decodable, Equatable, Sendable {
        public let title: String
        public let author: String?
        public let publisher: String?
        public let edition: String?
        public let pages: String?
        public let url: String?
        public var link: URL? { WaqarEncItem.link(url ?? "") }
        /// «القواعد المثلى… · محمد بن صالح العثيمين · الجامعة الإسلامية… · الطبعة الثالثة… · ص 15-16»
        public var line: String {
            ([title, author, publisher, edition].compactMap { $0 } + (pages.map { ["ص " + $0] } ?? [])).filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public let listSource: ListSource?
    public let reviewed: Bool
    public let tafsirName: String
    public let firstDay: String
    public let firstName: Int
    public let names: [Name]
    /// The list's own title, over «الكل».
    public let title: String

    public static let maxBytes = 2 * 1024 * 1024

    private enum Key: String, CodingKey { case reviewed, listSource, tafsirName, firstDay, firstName, names, title }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Key.self)
        listSource = (try? fields.decodeIfPresent(ListSource.self, forKey: .listSource)) ?? nil
        reviewed = try fields.decode(Bool.self, forKey: .reviewed)
        tafsirName = try fields.decode(String.self, forKey: .tafsirName)
        firstDay = try fields.decode(String.self, forKey: .firstDay)
        title = try fields.decodeIfPresent(String.self, forKey: .title) ?? "أسماء الله الحسنى"
        let all = try fields.decode([Name].self, forKey: .names)
        let shown = all.filter { !$0.hidden && !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        // The first name can be hidden on the panel; the turn then starts from the first one shown.
        let first = try fields.decode(Int.self, forKey: .firstName)
        guard Set(all.map(\.id)).count == all.count, shown.count >= 2, Self.dayNumber(firstDay) != nil else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "names"))
        }
        names = shown
        firstName = shown.contains { $0.id == first } ? first : shown[0].id
    }

    /// The bundled file, or one from the panel: hidden and empty names are left out, and a bad file is refused whole.
    public init(data: Data) throws { self = try JSONDecoder().decode(WaqarNamesOfAllah.self, from: data) }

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
