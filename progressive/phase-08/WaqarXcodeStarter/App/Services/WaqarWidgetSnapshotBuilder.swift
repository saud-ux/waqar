import Foundation
import WaqarLocalStateCore
import WaqarPrayerCore
import WaqarPresentationCore

/// Builds the App Group snapshot the widgets read (Phase 07). Only real, computed values go in:
/// no days → no prayer data; no reading position → no Quran position; adhkar stay gated until an
/// approved text exists. Times are absolute instants; widgets format them in `timeZone`.
enum WaqarWidgetSnapshotBuilder {
    static func build(now: Date, days: [WaqarPrayerDay], timeZone: TimeZone, city: String?,
                      performedToday: Set<WaqarPrayer>, readingPosition: WaqarQuranReadingPosition?,
                      surahName: String?, khatmaPagesConfirmed: Int, adhkarReleased: Bool,
                      dailyTexts: [WaqarWidgetDailyText] = [], hijriDayOffset: Int = 0,
                      ayahText: String? = nil, adhkarOpeners: [String: String] = [:],
                      widgetAdhkar: [String: WaqarWidgetAdhkarList] = [:]) -> WaqarWidgetSnapshot {
        let widgetDays = days.sorted { $0.localDay < $1.localDay }.map { day in
            WaqarWidgetPrayerDay(localDay: day.localDay,
                                 prayers: WaqarPrayer.allCases.compactMap { prayer in
                                     day.times[prayer].map { WaqarPrayerWidgetTime(name: prayer.arabicName, time: $0) }
                                 },
                                 sunrise: day.sunrise)
        }
        let next = WaqarPrayerTimeline.next(in: days, now: now)
        let today = WaqarPrayerTimeline.today(in: days, now: now)
        let todayTimes = WaqarPrayer.allCases.compactMap { prayer in
            today?.times[prayer].map { WaqarPrayerWidgetTime(name: prayer.arabicName, time: $0) }
        }
        return WaqarWidgetSnapshot(savedAt: now, city: city,
                                   nextPrayerArabicName: next?.prayer.arabicName, nextPrayerDate: next?.time,
                                   prayerTimes: todayTimes,
                                   quranPage: readingPosition?.pageNumber,
                                   khatmaPagesConfirmed: khatmaPagesConfirmed,
                                   timeZoneIdentifier: timeZone.identifier,
                                   days: widgetDays.isEmpty ? nil : widgetDays,
                                   performedLocalDay: WaqarPrayerDay.dayString(for: now, timeZone: timeZone),
                                   performedPrayerNames: WaqarPrayer.allCases.filter { performedToday.contains($0) }.map(\.arabicName),
                                   quranSurahName: readingPosition == nil ? nil : surahName,
                                   quranAyah: readingPosition?.ayahNumber,
                                   adhkarReleased: adhkarReleased,
                                   dailyTexts: dailyTexts.isEmpty ? nil : dailyTexts,
                                   hijriDayOffset: hijriDayOffset,
                                   quranAyahText: readingPosition == nil ? nil : ayahText,
                                   adhkarOpeners: adhkarOpeners,
                                   widgetAdhkar: widgetAdhkar)
    }

    /// Two snapshots with the same content (ignoring when they were written) need no widget reload.
    static func sameContent(_ a: WaqarWidgetSnapshot?, _ b: WaqarWidgetSnapshot) -> Bool {
        guard var a else { return false }
        var b = b
        a.savedAt = .distantPast
        b.savedAt = .distantPast
        return a == b
    }
}
