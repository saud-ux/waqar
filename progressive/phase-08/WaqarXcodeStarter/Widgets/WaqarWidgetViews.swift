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
    /// A timer text reserves the width of its longest value; the alignment places the digits in it.
    var alignment: TextAlignment = .leading
    var body: some View {
        Text(to, style: .timer)
            .font(font.monospacedDigit())
            .multilineTextAlignment(alignment)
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

/// A shortcut only: no live compass and no direction is drawn in the widget. Look «ج٢ محراب كامل»
/// (owner, 2026-11-24, D88): the Waqar arch fills the widget like a mihrab, with the Kaaba inside
/// (drawn by `QiblaMihrabBackground`), and the words sit inside the arch at the bottom.
struct QiblaSmallView: View {
    let facts: WaqarWidgetFacts
    var body: some View {
        VStack(spacing: 1) {
            HStack { Spacer(minLength: 0); if facts.entry.isSample { SampleBadge() } }
            Spacer(minLength: 0)
            Text("وجّهني للقبلة")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(WidgetColors.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text("اضغط لفتح البوصلة")
                .font(.caption2)
                .foregroundStyle(WidgetColors.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("القبلة")
        .accessibilityHint("يفتح بوصلة القبلة في وقار")
    }
}

/// The mihrab behind the Qibla widget, edge to edge: the outer arch in forest green over a sand
/// fill, the inner arch in sage over ivory, the Kaaba near the top and a sand line under it.
/// Drawn on a 170-point grid and scaled to the widget, so every small-widget size keeps the look.
struct QiblaMihrabBackground: View {
    private static let archFill = Color(red: 239.0/255.0, green: 232.0/255.0, blue: 216.0/255.0)

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let sx = w / 170, sy = h / 170
            ZStack {
                WidgetColors.ivory
                MihrabArch(left: 18, right: 152, top: 8, shoulder: 82).fill(Self.archFill)
                MihrabArch(left: 18, right: 152, top: 8, shoulder: 82).stroke(WidgetColors.forest, lineWidth: 5 * sx)
                MihrabArch(left: 34, right: 136, top: 28, shoulder: 88).fill(WidgetColors.ivory)
                MihrabArch(left: 34, right: 136, top: 28, shoulder: 88).stroke(WidgetColors.sage, lineWidth: 3 * sx)
                KaabaGlyph()
                    .frame(width: 30 * sx, height: 28 * sx)
                    .position(x: w / 2, y: 74 * sy)
                Path { p in
                    p.move(to: CGPoint(x: 50 * sx, y: 100 * sy))
                    p.addQuadCurve(to: CGPoint(x: 120 * sx, y: 100 * sy), control: CGPoint(x: 85 * sx, y: 94 * sy))
                }
                .stroke(WidgetColors.sand, style: StrokeStyle(lineWidth: 2.4 * sx, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A pointed arch open at the bottom, given in the 170-point grid of `QiblaMihrabBackground`:
/// straight sides from the bottom up to `shoulder`, then two curves meeting at `top` in the middle.
private struct MihrabArch: Shape {
    let left: CGFloat, right: CGFloat, top: CGFloat, shoulder: CGFloat

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 170, sy = rect.height / 170
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        let mid: CGFloat = 85
        let rise = shoulder - top
        var p = Path()
        p.move(to: pt(left, 172))
        p.addLine(to: pt(left, shoulder))
        p.addCurve(to: pt(mid, top), control1: pt(left, shoulder - rise * 0.43),
                   control2: pt(left + (mid - left) * 0.42, top + rise * 0.24))
        p.addCurve(to: pt(right, shoulder), control1: pt(right - (right - mid) * 0.42, top + rise * 0.24),
                   control2: pt(right, shoulder - rise * 0.43))
        p.addLine(to: pt(right, 172))
        return p
    }
}

/// The Kaaba: a dark cube with its gold band (kiswa) and door.
struct KaabaGlyph: View {
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: w * 0.09, style: .continuous)
                    .fill(Color(red: 27.0/255.0, green: 26.0/255.0, blue: 24.0/255.0))
                Rectangle()
                    .fill(Color(red: 214.0/255.0, green: 174.0/255.0, blue: 94.0/255.0))
                    .frame(width: w, height: h * 0.17)
                    .offset(y: h * 0.24)
                RoundedRectangle(cornerRadius: w * 0.04)
                    .fill(Color(red: 58.0/255.0, green: 56.0/255.0, blue: 50.0/255.0))
                    .frame(width: w * 0.19, height: h * 0.44)
                    .offset(x: w * 0.64, y: h * 0.56)
            }
            // The widget is right-to-left; the door's offset is measured from the left edge.
            .environment(\.layoutDirection, .leftToRight)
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
