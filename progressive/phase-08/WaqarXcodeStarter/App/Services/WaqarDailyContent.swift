import Foundation
import WaqarAdhkarCore
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// «آية اليوم» (Home and widget) and «دعاء اليوم» (widget), 2026-11-03. Both rotate by the day in the
/// prayer location's time zone. Every text is read from approved content at run time: ayat from the
/// bundled official mushaf, and Hisn al-Muslim duas only once they pass the release gate (D9).
/// Nothing is typed here except the ayah numbers, and the lists need the owner's review.
@MainActor
enum WaqarDailyContent {
    /// D243: the panel's list (`daily.verses`) when it has one, else the app's own.
    static var verses: [WaqarVerseKey] { WaqarPanelDaily.current.verses ?? builtInVerses }

    static let builtInVerses: [WaqarVerseKey] = [
        WaqarVerseKey(surah: 13, ayah: 28), WaqarVerseKey(surah: 2, ayah: 152), WaqarVerseKey(surah: 94, ayah: 5),
        WaqarVerseKey(surah: 3, ayah: 139), WaqarVerseKey(surah: 51, ayah: 56), WaqarVerseKey(surah: 29, ayah: 69),
        WaqarVerseKey(surah: 16, ayah: 128),
    ]

    /// Ayat that are a dua from start to end (no narration before the dua), short enough for a widget.
    static let quranDuas: [WaqarVerseKey] = [
        WaqarVerseKey(surah: 37, ayah: 100),   // رب هب لي من الصالحين
        WaqarVerseKey(surah: 14, ayah: 41),    // ربنا اغفر لي ولوالدي
        WaqarVerseKey(surah: 3, ayah: 8),      // ربنا لا تزغ قلوبنا
        WaqarVerseKey(surah: 26, ayah: 83),    // رب هب لي حكما
        WaqarVerseKey(surah: 14, ayah: 40),    // رب اجعلني مقيم الصلاة
        WaqarVerseKey(surah: 3, ayah: 53),     // ربنا آمنا بما أنزلت
        WaqarVerseKey(surah: 60, ayah: 5),     // ربنا لا تجعلنا فتنة
        WaqarVerseKey(surah: 3, ayah: 194),    // ربنا وآتنا ما وعدتنا
    ]

    /// Lock Screen rectangular widgets cannot expand: rotate only short, COMPLETE and verified
    /// supplications that can fit without cutting a sentence. Longer texts stay available elsewhere.
    static let maxDuaLength = 58

    /// Days since a fixed origin in `timeZone`, so every screen and widget picks the same item.
    static func dayIndex(_ date: Date, timeZone: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        // `ordinality` counts GMT's days whatever the calendar's zone, which kept yesterday's item until 3 am in Riyadh:
        // count the local day, as noon of the same date in GMT.
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        calendar.timeZone = .gmt
        return calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 12))
            .flatMap { calendar.ordinality(of: .day, in: .era, for: $0) } ?? 0
    }

    /// D263: `verse` is the ayah a Quran dua is, so «دعاء اليوم» can name and recite it; nil for Hisn al-Muslim.
    struct Dua: Equatable { let text: String; let reference: String; let isQuran: Bool; var verse: WaqarVerseKey? = nil }

    /// The rotation: Quran duas, then released Hisn al-Muslim duas (none until the gate opens).
    static func duas(verse: @MainActor (WaqarVerseKey) -> WaqarVerse?, surahName: @MainActor (Int) -> String?,
                     adhkar: AdhkarCatalog?) -> [Dua] {
        // D243: the panel's list (`daily.duas`, ayat only) takes the place of the whole rotation; the length
        // rule stays, and a list with nothing short enough keeps the app's own.
        if let panel = WaqarPanelDaily.current.duas {
            let shown = panel.compactMap { key -> Dua? in
                guard let ayah = verse(key), let name = surahName(key.surah) else { return nil }
                let fullText = WaqarQuranLibrary.displayText(ayah.uthmaniText)
                guard fullText.count <= maxDuaLength else { return nil }
                return Dua(text: fullText, reference: "\(name) \(WaqarArabic.digits(key.ayah))", isQuran: true, verse: key)
            }
            if !shown.isEmpty { return shown }
        }
        let quran = quranDuas.compactMap { key -> Dua? in
            guard let ayah = verse(key), let name = surahName(key.surah) else { return nil }
            let fullText = WaqarQuranLibrary.displayText(ayah.uthmaniText)
            guard fullText.count <= maxDuaLength else { return nil }
            return Dua(text: fullText,
                       reference: "\(name) \(WaqarArabic.digits(key.ayah))", isQuran: true, verse: key)
        }
        let hisn = (adhkar?.releasedItems(in: .variousDuas, verifiedQuranCorpus: false) ?? []).compactMap { item -> Dua? in
            guard let body = item.bodyAr?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !body.isEmpty, body.count <= maxDuaLength else { return nil }
            return Dua(text: body, reference: tr("حصن المسلم"), isQuran: false)
        }
        return quran + hisn
    }

    /// D263: one day of the «دعاء اليوم» sheet; `date` is noon of that day in the prayer location's time zone.
    struct WeekDay: Equatable {
        let date: Date
        let localDay: String
        let dua: Dua?
    }

    /// D263: the sheet's days, oldest first, ending at `localDay` (the tapped widget day; today when it cannot be
    /// read). Each day has the dua the rotation gave it, by the same day index as `widgetTexts`, so a past day
    /// shows the dua it really had.
    static func week(endingAt localDay: String?, now: Date, timeZone: TimeZone, duas: [Dua], days: Int = 7) -> [WeekDay] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = calendar.dateComponents([.year, .month, .day], from: now)
        guard let end = localDay.flatMap({ noon(of: $0, calendar: calendar) })
                ?? calendar.date(from: DateComponents(year: today.year, month: today.month, day: today.day, hour: 12))
        else { return [] }
        return (0..<max(0, days)).compactMap { step in
            guard let date = calendar.date(byAdding: .day, value: step - (days - 1), to: end) else { return nil }
            let index = dayIndex(date, timeZone: timeZone)
            return WeekDay(date: date, localDay: WaqarWidgetTimeline.dayString(date, timeZone: timeZone),
                           dua: duas.isEmpty ? nil : duas[index % duas.count])
        }
    }

    /// "2026-12-24" → noon of that day; nil for anything that is not a real day.
    private static func noon(of localDay: String, calendar: Calendar) -> Date? {
        let parts = localDay.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)),
              WaqarWidgetTimeline.dayString(date, timeZone: calendar.timeZone) == localDay else { return nil }
        return date
    }

    /// D263: «سورة آل عمران · 53» under an ayah; a Hisn al-Muslim dua keeps «حصن المسلم».
    static func sheetReference(_ dua: Dua, surahName: @MainActor (Int) -> String?) -> String {
        guard let key = dua.verse, let name = surahName(key.surah) else { return dua.reference }
        return tr("سورة {}", name) + " · " + WaqarArabic.digits(key.ayah)
    }

    /// D263: what «انسخ» and «شارك» give: the dua as stored (without the display-only word joiner) and its reference.
    static func sheetShareText(_ dua: Dua, reference: String) -> String {
        String(String.UnicodeScalarView(dua.text.unicodeScalars.filter { $0 != "\u{2060}" })) + "\n" + reference
    }

    /// D185: «بطاقة أول ذكر» on the Lock Screen shows how the current list opens. Per section, the
    /// first released dhikr that has its own text (a Quran passage read from the mushaf has none here),
    /// exactly as the adhkar page lists it. After prayer, only a dhikr said after every prayer
    /// qualifies, so the card never names one meant for Fajr and Maghrib alone. The card cuts the
    /// text with «…» and the tap opens the whole dhikr.
    static func adhkarOpeners(adhkar: AdhkarCatalog?, verifiedQuranCorpus: Bool) -> [String: String] {
        guard let adhkar else { return [:] }
        let sections: [(WaqarLockAdhkarSection, WaqarAdhkarSection)] = [
            (.morning, .morning), (.afterPrayer, .afterPrayer), (.evening, .evening), (.sleep, .sleepAndWaking),
        ]
        var openers: [String: String] = [:]
        for (lock, section) in sections {
            var items = adhkar.releasedItems(in: section, verifiedQuranCorpus: verifiedQuranCorpus)
            if section == .afterPrayer {
                items = items.filter { item in
                    WaqarAfterPrayerContext.allCases.allSatisfy { WaqarDhikrPresentation.isSuitableAfterPrayer(item, prayer: $0) }
                }
            }
            let body = items.lazy.compactMap { $0.bodyAr?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
            if let body { openers[lock.rawValue] = String(body.prefix(200)) }
        }
        return openers
    }

    /// D238: the five adhkar the counting widget («ذكر ذكر») counts, in the approved design's order. Only the
    /// released ones are sent, each with the whole of its words as the adhkar page shows them (never cut); one
    /// that holds a Quran passage is left to the app.
    static let widgetAdhkarIDs: [(WaqarWidgetAdhkarSection, WaqarAdhkarSection, [String])] = [
        (.morning, .morning, ["MORNING_H83", "MORNING_H86", "MORNING_H87", "MORNING_H98", "MORNING_H91"]),
        (.evening, .evening, ["EVENING_H83", "EVENING_H86", "EVENING_H97", "EVENING_H98", "EVENING_H91"]),
    ]

    static func widgetAdhkar(adhkar: AdhkarCatalog?, verifiedQuranCorpus: Bool) -> [String: WaqarWidgetAdhkarList] {
        guard let adhkar else { return [:] }
        var lists: [String: WaqarWidgetAdhkarList] = [:]
        for (widget, section, own) in widgetAdhkarIDs {
            let ids = WaqarLook.ids(widget == .morning ? .widgetMorning : .widgetEvening, own: own)
            let released = adhkar.releasedItems(in: section, verifiedQuranCorpus: verifiedQuranCorpus)
            let items = ids.compactMap { id -> WaqarWidgetDhikr? in
                guard let item = released.first(where: { $0.id == id }), item.quranRef == nil else { return nil }
                let raw: [String]
                if let segments = item.segments {
                    guard segments.allSatisfy({ $0.text != nil && $0.quran == nil }) else { return nil }
                    raw = segments.compactMap(\.text)
                } else if let body = item.bodyAr {
                    raw = [body]
                } else {
                    return nil
                }
                let text = raw.map { WaqarDhikrPresentation.recitation(from: $0, itemID: item.id, section: section) }
                    .filter { !$0.isEmpty }
                    .joined(separator: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                return text.isEmpty ? nil : WaqarWidgetDhikr(id: item.id, text: text, count: item.repeatCount)
            }
            if !items.isEmpty { lists[widget.rawValue] = WaqarWidgetAdhkarList(items: items, total: released.count) }
        }
        return lists
    }

    /// One entry per day from `now` for `days` days, written into the widget snapshot.
    static func widgetTexts(now: Date, days: Int = 7, timeZone: TimeZone,
                            verse: @MainActor (WaqarVerseKey) -> WaqarVerse?, surahName: @MainActor (Int) -> String?,
                            adhkar: AdhkarCatalog?) -> [WaqarWidgetDailyText] {
        let duaList = duas(verse: verse, surahName: surahName, adhkar: adhkar)
        let verseList = verses.compactMap { key -> (String, String)? in
            guard let ayah = verse(key), let name = surahName(key.surah) else { return nil }
            return (WaqarQuranLibrary.displayText(ayah.uthmaniText), "\(name) \(WaqarArabic.digits(key.ayah))")
        }
        guard !duaList.isEmpty || !verseList.isEmpty else { return [] }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return (0..<days).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: now) else { return nil }
            let index = dayIndex(date, timeZone: timeZone)
            let dua = duaList.isEmpty ? nil : duaList[index % duaList.count]
            let ayah = verseList.isEmpty ? nil : verseList[index % verseList.count]
            return WaqarWidgetDailyText(localDay: WaqarWidgetTimeline.dayString(date, timeZone: timeZone),
                                        dua: dua?.text, duaReference: dua?.reference, duaIsQuran: dua?.isQuran ?? false,
                                        verse: ayah?.0, verseReference: ayah?.1)
        }
    }
}
