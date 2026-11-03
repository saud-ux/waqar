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

/// The largest Home element: next prayer, countdown and its entry time — never invented.
struct WaqarNextPrayerCard: View {
    let next: (prayer: WaqarPrayer, time: Date)?
    let timeZone: TimeZone
    /// Why no time is shown (no place, no method chosen, polar day); never an invented time.
    var emptyMessage: String = "حدّد موقعك أو اختر مدينتك لعرض المواقيت الفعلية."
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: "bell.fill")
                .font(.title2)
                .foregroundStyle(WaqarPalette.forest)
                .frame(width: 52, height: 52)
                .background(WaqarPalette.sageSoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("الصلاة القادمة")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WaqarPalette.muted)
                if let next {
                    Text(next.prayer.arabicName)
                        .font(.largeTitle.weight(.bold))
                        .accessibilityIdentifier("next.prayerName")
                    // Counts down by itself; the session moves to the next prayer when this one enters.
                    Text(next.time, style: .timer)
                        .font(.title.monospacedDigit().weight(.semibold))
                        .accessibilityLabel("الوقت المتبقي")
                        .accessibilityIdentifier("next.countdown")
                    Text("متبقٍّ على الصلاة · تدخل \(WaqarDates.time(next.time, timeZone: timeZone))")
                        .font(.footnote)
                        .foregroundStyle(WaqarPalette.muted)
                } else {
                    Text("لم تُحدّد المواقيت بعد")
                        .font(.title3.weight(.bold))
                    Text(emptyMessage)
                        .font(.footnote)
                        .foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(WaqarPalette.ink)
            Spacer(minLength: 0)
            if !typeSize.isAccessibilitySize {
                WaqarMosqueSilhouette(minaretHeights: [64], trailingMinaretHeights: [52],
                                      domeWidth: 40, domeHeight: 40, spacing: 4)
                    .foregroundStyle(WaqarPalette.sage.opacity(0.45))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(WaqarPalette.sage.opacity(0.14)))
        .shadow(color: WaqarPalette.forest.opacity(0.08), radius: 10, y: 4)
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
