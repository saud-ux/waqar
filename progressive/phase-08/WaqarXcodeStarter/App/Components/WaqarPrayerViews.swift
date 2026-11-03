import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// One entry of the approved daily strip: the five prayers plus sunrise (الشروق).
struct WaqarDayTimeEntry: Identifiable {
    let id: String
    let name: String
    let symbol: String
    let time: Date?
    /// nil for sunrise, which is not a prayer and cannot be recorded as performed.
    let prayer: WaqarPrayer?
    let isNext: Bool
    let isPerformed: Bool

    static func entries(day: WaqarPrayerDay?, next: WaqarPrayer?, performed: (WaqarPrayer) -> Bool) -> [WaqarDayTimeEntry] {
        func entry(_ prayer: WaqarPrayer, _ symbol: String) -> WaqarDayTimeEntry {
            WaqarDayTimeEntry(id: prayer.rawValue, name: prayer.arabicName, symbol: symbol,
                              time: day?.times[prayer], prayer: prayer,
                              isNext: prayer == next, isPerformed: performed(prayer))
        }
        return [
            entry(.fajr, "sun.horizon.fill"),
            WaqarDayTimeEntry(id: "sunrise", name: "الشروق", symbol: "sunrise.fill", time: day?.sunrise,
                              prayer: nil, isNext: false, isPerformed: false),
            entry(.dhuhr, "sun.max.fill"),
            entry(.asr, "sun.min.fill"),
            entry(.maghrib, "sunset.fill"),
            entry(.isha, "moon.stars.fill"),
        ]
    }
}

enum WaqarDates {
    /// Today's Umm al-Qura Hijri date with weekday, e.g. "الاثنين ٥ جمادى الأولى ١٤٤٨ هـ".
    /// Computed by iOS (Calendar.islamicUmmAlQura), corrected by the user's day offset (D29).
    static func hijriToday(timeZone: TimeZone, now: Date = .now) -> String {
        let shifted = now.addingTimeInterval(Double(WaqarHijriCalendar.savedOffset) * 86_400)
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .islamicUmmAlQura)
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = timeZone
        formatter.dateFormat = "EEEE"
        let weekday = formatter.string(from: now)          // the real day of the week
        formatter.dateFormat = "d MMMM y"
        return weekday + " " + formatter.string(from: shifted) + " هـ"
    }

    /// Clock time in Saudi Arabic with Arabic-Indic digits, e.g. "١٢:١٠ م".
    static func time(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = timeZone
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }
}

/// Approved horizontal strip: Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha with the next prayer highlighted.
/// Performed prayers show a check mark (local tracker); at accessibility text sizes it wraps to a grid.
struct WaqarDayTimesStrip: View {
    let entries: [WaqarDayTimeEntry]
    let timeZone: TimeZone
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        WaqarSurface(padding: 8) {
            if typeSize.isAccessibilitySize {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 2), spacing: 6) { cells }
            } else {
                HStack(spacing: 4) { cells }
            }
        }
    }

    @ViewBuilder private var cells: some View {
        ForEach(entries) { entry in
            VStack(spacing: 5) {
                Image(systemName: entry.symbol)
                    .font(.callout)
                    .foregroundStyle(entry.isNext ? WaqarPalette.forest : WaqarPalette.sage)
                Text(entry.name)
                    .font(.caption.weight(entry.isNext ? .bold : .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(entry.time.map { WaqarDates.time($0, timeZone: timeZone) } ?? "—")
                    .font(.caption2.monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: "checkmark.circle.fill")
                    .font(.caption2)
                    .foregroundStyle(WaqarPalette.forest)
                    .opacity(entry.isPerformed ? 1 : 0)
            }
            .foregroundStyle(WaqarPalette.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(entry.isNext ? WaqarPalette.sageSoft : .clear, in: RoundedRectangle(cornerRadius: 14))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.name)
            .accessibilityValue(accessibilityValue(entry))
        }
    }

    private func accessibilityValue(_ entry: WaqarDayTimeEntry) -> String {
        var parts = [entry.time.map { WaqarDates.time($0, timeZone: timeZone) } ?? "غير متاح"]
        if entry.isNext { parts.append("الصلاة القادمة") }
        if entry.isPerformed { parts.append("أُدّيت") }
        return parts.joined(separator: "، ")
    }
}
