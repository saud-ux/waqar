import Foundation
import WaqarWords

/// Routes of the `waqar://` URL scheme (widgets and external links).
///
///     waqar://home | quran | adhkar | prayer | more   → that tab
///     waqar://adhkar/<morning|afterPrayer|evening|sleep> → that adhkar section (D185)
///     waqar://qibla                                   → prayer tab (qibla lives there)
///     waqar://quran/resume                            → reader at the saved reading position
///     waqar://quran/page/<1…604>                      → reader at that Mushaf page
///     https://waqarapp.com/d/<ID>                     → that dhikr and its counter (D230, Universal Link)
///
/// Parsing is strict and never crashes: foreign schemes return nil (the app ignores them); any
/// malformed `waqar://` URL (unknown host, credentials, port, page out of range, non-ASCII digits,
/// oversized input) degrades to a plain tab, never to a guessed page.
public enum WaqarDeepLink: Equatable, Sendable {
    case tab(WaqarTab)
    case qibla
    case quranResume
    case quranPage(Int)
    /// Open the full prayer timetable from the Lock Screen / Home widget.
    case prayerTimes
    /// Open the exact daily dua shown for this local day in the widget snapshot.
    case dailyDua(day: String)
    /// D268: «اسم اليوم», for the name of the day's widget; Home itself while the names are hidden.
    case nameOfDay
    /// D293: «حديث اليوم», for its widget; Home itself while the hadiths are hidden.
    case hadithOfDay
    /// D185: the adhkar section the Lock Screen circle, card or control showed.
    case adhkarSection(WaqarLockAdhkarSection)
    /// D272: «التسبيح», the quick counter, from its control.
    case tasbih
    /// D230: a dhikr someone shared, `https://waqarapp.com/d/<ID>`. An id the app does not know opens the adhkar tab.
    case dhikr(id: String)

    public static let maximumLength = 256
    /// The site whose `/d/<ID>` pages open in the app (applinks:waqarapp.com in the entitlements).
    public static let webHost = "waqarapp.com"

    public static func parse(_ url: URL) -> WaqarDeepLink? {
        if url.scheme?.lowercased() == "https" { return dhikrID(in: url).map { .dhikr(id: $0) } }
        guard url.scheme?.lowercased() == "waqar" else { return nil }
        let text = url.absoluteString
        guard text.count <= maximumLength,
              url.user == nil, url.password == nil, url.port == nil else { return .tab(.home) }
        let parts = url.pathComponents.filter { $0 != "/" }
        switch url.host?.lowercased() {
        case "quran":
            if parts == ["resume"] { return .quranResume }
            if parts.count == 2, parts[0] == "page", let page = asciiNumber(parts[1]), (1...604).contains(page) {
                return .quranPage(page)
            }
            return .tab(.quran)
        case "adhkar":
            if parts == ["tasbih"] { return .tasbih }
            if parts.count == 1, let section = WaqarLockAdhkarSection(rawValue: parts[0]) { return .adhkarSection(section) }
            return .tab(.adhkar)
        case "prayer": return parts == ["times"] ? .prayerTimes : .tab(.home)
        case "dua":
            guard parts.count == 1, isLocalDay(parts[0]) else { return .tab(.home) }
            return .dailyDua(day: parts[0])
        case "name": return parts.isEmpty ? .nameOfDay : .tab(.home)
        case "hadith": return parts.isEmpty ? .hadithOfDay : .tab(.home)
        case "qibla": return .qibla
        case "more": return .tab(.more)
        default: return .tab(.home)
        }
    }

    /// The dhikr id of `https://waqarapp.com/d/<ID>` (or www.), checked for shape only: an uppercase ASCII
    /// letter, then up to 47 uppercase ASCII letters, digits or «_». Anything else gives nil.
    private static func dhikrID(in url: URL) -> String? {
        guard url.absoluteString.count <= maximumLength, url.user == nil, url.password == nil,
              url.port == nil || url.port == 443,
              let host = url.host?.lowercased(), host == webHost || host == "www." + webHost else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        guard parts.count == 2, parts[0] == "d" else { return nil }
        let scalars = Array(parts[1].unicodeScalars)
        guard (1...48).contains(scalars.count), (65...90).contains(scalars[0].value) else { return nil }
        let allowed = scalars.allSatisfy { (65...90).contains($0.value) || (48...57).contains($0.value) || $0.value == 95 }
        return allowed ? parts[1] : nil
    }

    /// Strict YYYY-MM-DD key from the app-generated widget snapshot; never accept arbitrary paths.
    private static func isLocalDay(_ value: String) -> Bool {
        let chars = Array(value.unicodeScalars)
        guard chars.count == 10, chars[4].value == 45, chars[7].value == 45 else { return false }
        for (index, char) in chars.enumerated() where index != 4 && index != 7 {
            guard (48...57).contains(char.value) else { return false }
        }
        guard let month = Int(value.dropFirst(5).prefix(2)), let day = Int(value.suffix(2)) else { return false }
        return (1...12).contains(month) && (1...31).contains(day)
    }

    /// Only "1"…"999" written with ASCII digits; anything else (signs, spaces, Arabic-Indic or
    /// full-width digits, leading zeros, overflow) is rejected.
    private static func asciiNumber(_ text: String) -> Int? {
        guard (1...3).contains(text.count), text.first != "0",
              text.unicodeScalars.allSatisfy({ (48...57).contains($0.value) }) else { return nil }
        return Int(text)
    }

    public var tab: WaqarTab {
        switch self {
        case .tab(let tab): return tab
        case .qibla: return .qibla
        case .quranResume, .quranPage: return .quran
        case .prayerTimes: return .more
        case .dailyDua, .nameOfDay, .hadithOfDay: return .home
        case .adhkarSection, .dhikr, .tasbih: return .adhkar
        }
    }

    public var url: URL {
        switch self {
        case .tab(let tab): return URL(string: "waqar://\(tab.rawValue)")!
        case .qibla: return URL(string: "waqar://qibla")!
        case .nameOfDay: return URL(string: "waqar://name")!
        case .hadithOfDay: return URL(string: "waqar://hadith")!
        case .quranResume: return URL(string: "waqar://quran/resume")!
        case .quranPage(let page): return URL(string: "waqar://quran/page/\(page)")!
        case .prayerTimes: return URL(string: "waqar://prayer/times")!
        case .dailyDua(let day): return URL(string: "waqar://dua/\(day)")!
        case .tasbih: return URL(string: "waqar://adhkar/tasbih")!
        case .adhkarSection(let section): return URL(string: "waqar://adhkar/\(section.rawValue)")!
        case .dhikr(let id): return URL(string: "https://\(Self.webHost)/d/\(id)") ?? URL(string: "https://\(Self.webHost)")!
        }
    }
}

/// Pure timeline logic shared by every widget (tested in the package): which prayer is next at a
/// given moment, today's list in the PRAYER LOCATION's zone, and when entries must change.
public enum WaqarWidgetTimeline {
    public static let maximumEntries = 48
    /// D121: the ring widget's sun and sky follow the clock, so the timeline also steps every
    /// 20 minutes across the next six hours (the timeline is reloaded at least every six hours).
    public static let skyStep: TimeInterval = 20 * 60

    public static func timeZone(of snapshot: WaqarWidgetSnapshot) -> TimeZone? {
        snapshot.timeZoneIdentifier.flatMap { TimeZone(identifier: $0) }
    }

    public static func dayString(_ date: Date, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// The earliest stored prayer strictly after `date`; nil when the stored schedule is exhausted
    /// (the widget then asks the user to open WAQAR instead of showing a stale time).
    public static func nextPrayer(in snapshot: WaqarWidgetSnapshot, at date: Date) -> WaqarPrayerWidgetTime? {
        if let days = snapshot.days, !days.isEmpty {
            return days.flatMap(\.prayers).filter { $0.time > date }.min { $0.time < $1.time }
        }
        // Snapshot written before Phase 07: only its single next prayer is known.
        guard snapshot.hasValidFuturePrayer(relativeTo: date), let name = snapshot.nextPrayerArabicName,
              let time = snapshot.nextPrayerDate else { return nil }
        return WaqarPrayerWidgetTime(name: name, time: time)
    }

    /// Today's schedule at `date`, judged in the location's zone; nil after the stored days run out.
    public static func today(in snapshot: WaqarWidgetSnapshot, at date: Date) -> WaqarWidgetPrayerDay? {
        guard let zone = timeZone(of: snapshot), let days = snapshot.days else { return nil }
        let key = dayString(date, timeZone: zone)
        return days.first { $0.localDay == key }
    }

    /// Prayers recorded as performed today; nil when the record is from another local day.
    public static func performedToday(in snapshot: WaqarWidgetSnapshot, at date: Date) -> [String]? {
        guard let zone = timeZone(of: snapshot), let day = snapshot.performedLocalDay,
              day == dayString(date, timeZone: zone) else { return nil }
        return snapshot.performedPrayerNames ?? []
    }

    /// Entry dates: now, every stored prayer time after now (the "next prayer" changes exactly
    /// then), 30 minutes before each (relevance), each local midnight, and a sky step every
    /// 20 minutes for six hours (D121). Sorted, unique, capped.
    public static func entryDates(for snapshot: WaqarWidgetSnapshot?, now: Date) -> [Date] {
        var dates: Set<Date> = [now]
        if let snapshot {
            for prayer in (snapshot.days ?? []).flatMap(\.prayers) {
                if prayer.time > now {
                    dates.insert(prayer.time)
                    let before = prayer.time.addingTimeInterval(-30 * 60)
                    if before > now { dates.insert(before) }
                }
                // Widget #17 must leave "صليتها؟" after the 30-minute window,
                // even if the app remains closed and a prayer already entered.
                let cutoff = prayer.time.addingTimeInterval(WaqarApprovedPrayerPolicy.confirmationWindow)
                if cutoff > now { dates.insert(cutoff) }
            }
            if snapshot.days?.isEmpty == false {
                var step = now.addingTimeInterval(skyStep)
                while step <= now.addingTimeInterval(6 * 3600) {
                    dates.insert(step)
                    step = step.addingTimeInterval(skyStep)
                }
            }
            if let zone = timeZone(of: snapshot) {
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = zone
                var cursor = now
                for _ in 0..<3 {
                    guard let midnight = calendar.nextDate(after: cursor, matching: DateComponents(hour: 0, minute: 0, second: 0),
                                                           matchingPolicy: .nextTime) else { break }
                    dates.insert(midnight)
                    cursor = midnight
                }
            }
        }
        return Array(dates.sorted().prefix(maximumEntries))
    }

    /// Relevance for Smart Stacks: high during the 30 minutes before a prayer, low otherwise.
    public static func relevance(for snapshot: WaqarWidgetSnapshot?, at date: Date) -> Float {
        guard let snapshot, let next = nextPrayer(in: snapshot, at: date) else { return 0 }
        return next.time.timeIntervalSince(date) <= 30 * 60 ? 80 : 5
    }

    /// When WidgetKit should ask again: soon after the last entry, and at least every 6 hours so a
    /// newer snapshot from the app is picked up even if the app forgot to reload timelines.
    public static func refreshDate(for entries: [Date], now: Date) -> Date {
        min(max(entries.last ?? now, now).addingTimeInterval(60), now.addingTimeInterval(6 * 3600))
    }

    /// A clearly-labelled SAMPLE for the widget gallery and Xcode previews only, never shown as
    /// the user's data. Every view displays a "معاينة" badge when `isSample` is set on the entry.
    /// The dua and verse stored for the local day of `date`; nil when the app has not written that day.
    public static func dailyText(in snapshot: WaqarWidgetSnapshot, at date: Date) -> WaqarWidgetDailyText? {
        guard let zone = timeZone(of: snapshot) else { return nil }
        let day = dayString(date, timeZone: zone)
        return snapshot.dailyTexts?.first { $0.localDay == day }
    }

    /// The prayer time just before the next one, for the progress ring (nil before the first known time).
    public static func previousPrayer(in snapshot: WaqarWidgetSnapshot, at date: Date) -> WaqarPrayerWidgetTime? {
        let all = (snapshot.days ?? []).flatMap(\.prayers) + snapshot.prayerTimes
        return all.filter { $0.time <= date }.max { $0.time < $1.time }
    }

    public static func sampleSnapshot(now: Date) -> WaqarWidgetSnapshot {
        let zone = TimeZone(identifier: "Asia/Riyadh")!
        let names = ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"]
        let offsets: [TimeInterval] = [-7 * 3600, -2 * 3600, 42 * 60, 3 * 3600, 4.5 * 3600]
        let prayers = zip(names, offsets).map { WaqarPrayerWidgetTime(name: $0.0, time: now.addingTimeInterval($0.1)) }
        let today = WaqarWidgetPrayerDay(localDay: dayString(now, timeZone: zone), prayers: prayers,
                                         sunrise: now.addingTimeInterval(-6 * 3600))
        return WaqarWidgetSnapshot(savedAt: now, city: tr("مثال"), nextPrayerArabicName: "العصر",
                                   nextPrayerDate: now.addingTimeInterval(42 * 60), prayerTimes: prayers,
                                   quranPage: 50, khatmaPagesConfirmed: 49, timeZoneIdentifier: zone.identifier,
                                   days: [today], performedLocalDay: today.localDay,
                                   performedPrayerNames: ["الفجر", "الظهر"], quranSurahName: WaqarWords.surah(3) ?? "آلِ عِمۡرَانَ",
                                   quranAyah: 1, adhkarReleased: false,
                                   dailyTexts: [WaqarWidgetDailyText(localDay: today.localDay,
                                                                     dua: "رَبِّ هَبۡ لِي مِنَ ٱلصَّٰلِحِينَ", duaReference: (WaqarWords.surah(37) ?? "الصافات") + " 100",
                                                                     duaIsQuran: true,
                                                                     verse: "إِنَّ مَعَ ٱلۡعُسۡرِ يُسۡرٗا", verseReference: (WaqarWords.surah(94) ?? "الشرح") + " 6")],
                                   hijriDayOffset: 0, quranAyahText: "الٓمٓ \u{06DD}١")
    }
}

public extension WaqarArabic {
    /// Clock time in the PRAYER LOCATION's zone with Western digits, e.g. "3:25 م" or "3:25 PM". In another language the
    /// half of the day is that language's own word («ÖS» in Turkish), from its file (D282).
    static func time(_ date: Date, timeZone: TimeZone) -> String {
        guard WaqarWords.isArabic else {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            let hour = parts.hour ?? 0, minute = parts.minute ?? 0
            return "\((hour + 11) % 12 + 1):\(minute < 10 ? "0" : "")\(minute) " + half(hour: hour)
        }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
