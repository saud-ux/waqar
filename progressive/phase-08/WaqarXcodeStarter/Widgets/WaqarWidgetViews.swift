import SwiftUI
import WidgetKit
import WaqarPresentationCore

/// Approved WAQAR palette (same values as the app's WaqarPalette).
enum WidgetColors {
    static let forest = Color(red: 41.0/255.0, green: 73.0/255.0, blue: 54.0/255.0)
    static let sage = Color(red: 121.0/255.0, green: 148.0/255.0, blue: 129.0/255.0)
    static let sageSoft = Color(red: 228.0/255.0, green: 237.0/255.0, blue: 229.0/255.0)
    static let ivory = Color(red: 248.0/255.0, green: 246.0/255.0, blue: 239.0/255.0)
    static let sand = Color(red: 217.0/255.0, green: 201.0/255.0, blue: 170.0/255.0)
    static let ink = Color(red: 36.0/255.0, green: 63.0/255.0, blue: 49.0/255.0)
    static let muted = Color(red: 113.0/255.0, green: 133.0/255.0, blue: 115.0/255.0)
}

/// Facts every widget view reads from one entry, so all ten agree at the same moment.
struct WaqarWidgetFacts {
    let entry: WaqarWidgetEntry
    var snapshot: WaqarWidgetSnapshot? { entry.snapshot }
    var zone: TimeZone? { snapshot.flatMap(WaqarWidgetTimeline.timeZone(of:)) }
    var next: WaqarPrayerWidgetTime? { snapshot.flatMap { WaqarWidgetTimeline.nextPrayer(in: $0, at: entry.date) } }
    /// The approved 17th widget's live arc needs the REAL prior prayer boundary.
    /// Reuse the shared, tested widget timeline instead of inventing a timestamp.
    var previous: WaqarPrayerWidgetTime? { snapshot.flatMap { WaqarWidgetTimeline.previousPrayer(in: $0, at: entry.date) } }
    var today: WaqarWidgetPrayerDay? { snapshot.flatMap { WaqarWidgetTimeline.today(in: $0, at: entry.date) } }
    var performed: [String]? { snapshot.flatMap { WaqarWidgetTimeline.performedToday(in: $0, at: entry.date) } }
    var city: String? { snapshot?.city }
    var adhkarReleased: Bool { snapshot?.adhkarReleased ?? false }

    /// A time in the prayer location's zone; without a stored zone (pre-Phase-07 data) no clock
    /// time is shown at all rather than one in the device's possibly different zone.
    func clock(_ date: Date) -> String? { zone.map { WaqarArabic.time(date, timeZone: $0) } }
}

// MARK: - Shared pieces

struct WidgetHeader: View {
    let title: String
    let symbol: String
    var body: some View {
        Label(title, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(WidgetColors.muted)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}

struct SampleBadge: View {
    var body: some View {
        Text("معاينة")
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(WidgetColors.sand.opacity(0.6), in: Capsule())
            .foregroundStyle(WidgetColors.ink)
            .accessibilityLabel("معاينة ببيانات توضيحية")
    }
}

struct EmptyHint: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(WidgetColors.muted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Countdown rendered by the system (no per-second refresh of our own).
struct Countdown: View {
    let to: Date
    var font: Font = .headline
    var body: some View {
        Text(to, style: .timer)
            .font(font.monospacedDigit())
            .multilineTextAlignment(.leading)
    }
}

// MARK: - Small widgets

struct NextPrayerSmallView: View {
    let facts: WaqarWidgetFacts
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack { WidgetHeader(title: "الصلاة القادمة", symbol: "bell.fill"); Spacer(minLength: 0); if facts.entry.isSample { SampleBadge() } }
            if let next = facts.next {
                Text(next.name)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(WidgetColors.forest)
                if let clock = facts.clock(next.time) {
                    Text(clock).font(.subheadline.weight(.semibold)).foregroundStyle(WidgetColors.ink)
                }
                Countdown(to: next.time, font: .footnote)
                    .foregroundStyle(WidgetColors.muted)
                Spacer(minLength: 0)
                if let city = facts.city {
                    Label(city, systemImage: "location.fill").font(.caption2).foregroundStyle(WidgetColors.muted).lineLimit(1)
                }
            } else {
                Spacer(minLength: 0)
                Text("المواقيت غير محدّثة").font(.subheadline.weight(.semibold))
                EmptyHint(text: "افتح وقار لتحديد مدينتك وتحديث المواقيت.")
            }
        }
    }
}

struct ResumeQuranSmallView: View {
    let facts: WaqarWidgetFacts
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack { WidgetHeader(title: "متابعة القرآن", symbol: "book.closed.fill"); Spacer(minLength: 0); if facts.entry.isSample { SampleBadge() } }
            if let page = facts.snapshot?.quranPage {
                Spacer(minLength: 0)
                if let surah = facts.snapshot?.quranSurahName {
                    Text("سورة " + surah).font(.headline).foregroundStyle(WidgetColors.forest).lineLimit(2).minimumScaleFactor(0.8)
                }
                Text(position(page: page)).font(.caption).foregroundStyle(WidgetColors.ink)
                KhatmaBar(pages: facts.snapshot?.khatmaPagesConfirmed ?? 0)
            } else {
                Spacer(minLength: 0)
                Text("لم تبدأ القراءة بعد").font(.subheadline.weight(.semibold))
                EmptyHint(text: "افتح القرآن في وقار لتبدأ.")
            }
        }
    }

    private func position(page: Int) -> String {
        if let ayah = facts.snapshot?.quranAyah {
            return "الآية " + WaqarArabic.digits(ayah) + " · الصفحة " + WaqarArabic.digits(page)
        }
        return "الصفحة " + WaqarArabic.digits(page)
    }
}

struct KhatmaBar: View {
    let pages: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ProgressView(value: Double(pages), total: 604).tint(WidgetColors.forest)
            Text("الختمة: " + WaqarArabic.digits(pages) + " من 604 · " + WaqarArabic.progressPercent(Double(pages) / 604))
                .font(.caption2).foregroundStyle(WidgetColors.muted).lineLimit(1).minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

/// «أذكار اليوم» (owner, 2026-11-19, D80): which adhkar fit now, morning or evening, by the clock of
/// the prayer location, and a tap opens the Adhkar tab. No count is shown: the app does not store one.
struct AdhkarSmallView: View {
    let facts: WaqarWidgetFacts
    var body: some View {
        let now = WaqarAdhkarMoment(date: facts.entry.date, zone: facts.zone)
        VStack(alignment: .leading, spacing: 6) {
            HStack { WidgetHeader(title: "أذكار اليوم", symbol: "hands.sparkles.fill"); Spacer(minLength: 0); if facts.entry.isSample { SampleBadge() } }
            Spacer(minLength: 0)
            Image(systemName: now.symbol)
                .font(.title)
                .foregroundStyle(WidgetColors.forest)
                .accessibilityHidden(true)
            Text(now.title)
                .font(.headline)
                .foregroundStyle(WidgetColors.forest)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(now.hint)
                .font(.caption)
                .foregroundStyle(WidgetColors.muted)
                .lineLimit(2)
        }
    }
}

/// Morning from midnight to noon, evening from 3 pm, both in between; in the prayer location's zone.
struct WaqarAdhkarMoment {
    let title: String
    let hint: String
    let symbol: String

    init(date: Date, zone: TimeZone?) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone ?? .current
        let hour = calendar.component(.hour, from: date)
        if hour < 12 {
            title = "أذكار الصباح"; hint = "اضغط لتبدأها في وقار"; symbol = "sun.horizon.fill"
        } else if hour >= 15 {
            title = "أذكار المساء"; hint = "اضغط لتبدأها في وقار"; symbol = "moon.stars.fill"
        } else {
            title = "أذكارك"; hint = "الصباح والمساء وبعد الصلاة"; symbol = "hands.sparkles.fill"
        }
    }
}

/// A shortcut only: no live compass and no direction is drawn in the widget.
struct QiblaSmallView: View {
    let facts: WaqarWidgetFacts
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack { WidgetHeader(title: "القبلة", symbol: "location.north.circle.fill"); Spacer(minLength: 0); if facts.entry.isSample { SampleBadge() } }
            Spacer(minLength: 0)
            Image(systemName: "safari")
                .font(.largeTitle)
                .foregroundStyle(WidgetColors.forest)
                .accessibilityHidden(true)
            Text("افتح القبلة في وقار").font(.subheadline.weight(.semibold)).foregroundStyle(WidgetColors.ink)
            EmptyHint(text: "الاتجاه يُعرض داخل التطبيق فقط.")
        }
    }
}

// MARK: - Medium widgets

struct PrayerTimesMediumView: View {
    let facts: WaqarWidgetFacts
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                WidgetHeader(title: "مواقيت الصلاة", symbol: "clock.fill")
                Spacer(minLength: 4)
                if facts.entry.isSample { SampleBadge() }
                if let city = facts.city { Text(city).font(.caption2).foregroundStyle(WidgetColors.muted).lineLimit(1) }
            }
            if let today = facts.today, facts.zone != nil {
                HStack(spacing: 4) {
                    ForEach(cells(today), id: \.name) { cell in
                        VStack(spacing: 3) {
                            Text(cell.name).font(.caption2.weight(cell.isNext ? .bold : .regular)).lineLimit(1).minimumScaleFactor(0.7)
                            Text(facts.clock(cell.time) ?? "—").font(.caption2.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(cell.isNext ? WidgetColors.sageSoft : .clear, in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(WidgetColors.ink)
                        .accessibilityElement(children: .combine)
                    }
                }
                if let next = facts.next {
                    HStack(spacing: 4) {
                        Text("القادمة: " + next.name).font(.caption.weight(.semibold))
                        Countdown(to: next.time, font: .caption)
                    }
                    .foregroundStyle(WidgetColors.forest)
                }
            } else {
                Spacer(minLength: 0)
                Text("المواقيت غير محدّثة").font(.subheadline.weight(.semibold))
                EmptyHint(text: "افتح وقار لتحديد مدينتك وتحديث مواقيت اليوم.")
            }
        }
    }

    private struct Cell { let name: String; let time: Date; let isNext: Bool }

    /// Fajr, Sunrise (a time marker, not a prayer), Dhuhr, Asr, Maghrib, Isha.
    private func cells(_ day: WaqarWidgetPrayerDay) -> [Cell] {
        var out = [Cell]()
        for (index, prayer) in day.prayers.enumerated() {
            out.append(Cell(name: prayer.name, time: prayer.time, isNext: prayer.time == facts.next?.time))
            if index == 0, let sunrise = day.sunrise { out.append(Cell(name: "الشروق", time: sunrise, isNext: false)) }
        }
        return out
    }
}

struct DailyWirdMediumView: View {
    let facts: WaqarWidgetFacts
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { WidgetHeader(title: "ورد اليوم", symbol: "book.pages.fill"); Spacer(minLength: 0); if facts.entry.isSample { SampleBadge() } }
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("القرآن").font(.caption.weight(.bold)).foregroundStyle(WidgetColors.forest)
                    if let page = facts.snapshot?.quranPage {
                        Text("تابع من الصفحة " + WaqarArabic.digits(page)).font(.caption)
                        if let surah = facts.snapshot?.quranSurahName { Text("سورة " + surah).font(.caption2).lineLimit(1) }
                    } else {
                        EmptyHint(text: "افتح القرآن لتبدأ وردك.")
                    }
                    Spacer(minLength: 0)
                    KhatmaBar(pages: facts.snapshot?.khatmaPagesConfirmed ?? 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Text("الأذكار").font(.caption.weight(.bold)).foregroundStyle(WidgetColors.forest)
                    let moment = WaqarAdhkarMoment(date: facts.entry.date, zone: facts.zone)
                    Label(moment.title, systemImage: moment.symbol).font(.caption.weight(.semibold))
                    EmptyHint(text: moment.hint)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(WidgetColors.ink)
        }
    }
}

// MARK: - Large widget

struct DailySummaryLargeView: View {
    let facts: WaqarWidgetFacts
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("ملخص اليوم").font(.title3.weight(.bold)).foregroundStyle(WidgetColors.forest)
                Spacer(minLength: 4)
                if facts.entry.isSample { SampleBadge() }
                if let city = facts.city { Label(city, systemImage: "location.fill").font(.caption).foregroundStyle(WidgetColors.muted).lineLimit(1) }
            }
            if let next = facts.next {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("القادمة: " + next.name).font(.headline)
                    if let clock = facts.clock(next.time) { Text(clock).font(.subheadline) }
                    Spacer(minLength: 0)
                    Countdown(to: next.time, font: .subheadline)
                }
                .foregroundStyle(WidgetColors.ink)
            }
            if let today = facts.today, facts.zone != nil {
                VStack(spacing: 4) {
                    ForEach(today.prayers, id: \.name) { prayer in
                        HStack {
                            Text(prayer.name).font(.subheadline.weight(prayer.time == facts.next?.time ? .bold : .regular))
                            Spacer()
                            Text(facts.clock(prayer.time) ?? "—").font(.subheadline.monospacedDigit())
                        }
                        .foregroundStyle(WidgetColors.ink)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(10)
                .background(WidgetColors.sageSoft.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
            } else {
                Text("المواقيت غير محدّثة").font(.subheadline.weight(.semibold))
                EmptyHint(text: "افتح وقار لتحديد مدينتك وتحديث مواقيت اليوم.")
            }
            Divider()
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("القرآن", systemImage: "book.closed.fill").font(.caption.weight(.bold)).foregroundStyle(WidgetColors.forest)
                    Text(facts.snapshot?.quranPage.map { "آخر قراءة: الصفحة " + WaqarArabic.digits($0) } ?? "لا يوجد موضع قراءة محفوظ")
                        .font(.caption).foregroundStyle(WidgetColors.ink)
                    KhatmaBar(pages: facts.snapshot?.khatmaPagesConfirmed ?? 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 4) {
                    Label("الأذكار", systemImage: "hands.sparkles.fill").font(.caption.weight(.bold)).foregroundStyle(WidgetColors.forest)
                    Text(WaqarAdhkarMoment(date: facts.entry.date, zone: facts.zone).title).font(.caption).foregroundStyle(WidgetColors.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer(minLength: 0)
        }
    }

}

// MARK: - Lock Screen (system accessory rendering; no forced colours)

struct LockPrayerRectangularView: View {
    let facts: WaqarWidgetFacts
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("الصلاة القادمة").font(.caption2).widgetAccentable()
            if let next = facts.next {
                HStack(spacing: 4) {
                    Text(next.name).font(.headline)
                    if let clock = facts.clock(next.time) { Text(clock).font(.caption) }
                }
                Countdown(to: next.time, font: .caption)
            } else {
                Text("افتح وقار لتحديث المواقيت").font(.caption).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Quran Lock Screen shortcut. The prior unexplained number ("67") and progress ring
/// are intentionally absent from this circular family. Tapping resumes the saved reading
/// position through the existing .quranResume link, which is unchanged.
struct LockQuranCircularView: View {
    let facts: WaqarWidgetFacts

    var body: some View {
        ZStack {
            // Intentionally transparent: show the user's Lock Screen wallpaper.
            // Do not apply any colored or system accessory background here.
            VStack(spacing: 2) {
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 25, weight: .regular))
                    .accessibilityHidden(true)
                Text("القرآن")
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(facts.snapshot?.quranPage == nil
                ? "القرآن، افتح المصحف لبدء القراءة"
                : "متابعة قراءة القرآن من آخر موضع محفوظ")
        }
    }
}

struct LockQiblaInlineView: View {
    var body: some View {
        Label("القبلة في وقار", systemImage: "location.north.circle")
    }
}
