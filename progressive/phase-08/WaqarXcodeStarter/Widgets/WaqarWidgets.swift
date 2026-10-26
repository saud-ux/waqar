import SwiftUI
import WidgetKit
import WaqarPresentationCore

enum WaqarWidgetType: String, CaseIterable {
    case nextPrayer = "waqar.widget.nextPrayer"
    case resumeQuran = "waqar.widget.resumeQuran"
    case adhkar = "waqar.widget.adhkar"
    case qibla = "waqar.widget.qibla"
    case prayerTimes = "waqar.widget.prayerTimes"
    case dailyWird = "waqar.widget.dailyWird"
    case dailySummary = "waqar.widget.dailySummary"
    case lockPrayer = "waqar.widget.lockPrayer"
    case lockQuran = "waqar.widget.lockQuran"
    case lockQibla = "waqar.widget.lockQibla"

    var arabicTitle: String {
        switch self {
        case .nextPrayer: return "الصلاة القادمة"
        case .resumeQuran: return "متابعة القرآن"
        case .adhkar: return "أذكار اليوم"
        case .qibla: return "القبلة"
        case .prayerTimes: return "مواقيت الصلاة"
        case .dailyWird: return "ورد اليوم"
        case .dailySummary: return "ملخص اليوم"
        case .lockPrayer: return "الصلاة — شاشة القفل"
        case .lockQuran: return "القرآن — شاشة القفل"
        case .lockQibla: return "القبلة — شاشة القفل"
        }
    }
    var families: [WidgetFamily] {
        switch self {
        case .nextPrayer, .resumeQuran, .adhkar, .qibla: return [.systemSmall]
        case .prayerTimes, .dailyWird: return [.systemMedium]
        case .dailySummary: return [.systemLarge]
        case .lockPrayer: return [.accessoryRectangular]
        case .lockQuran: return [.accessoryCircular]
        case .lockQibla: return [.accessoryInline]
        }
    }
    var deeplink: URL? {
        switch self {
        case .resumeQuran, .lockQuran: return URL(string: "waqar://quran")
        case .adhkar, .dailyWird: return URL(string: "waqar://adhkar")
        case .qibla, .lockQibla: return URL(string: "waqar://qibla")
        default: return URL(string: "waqar://prayer")
        }
    }
}

struct WaqarWidgetEntry: TimelineEntry {
    var date: Date
    var snapshot: WaqarWidgetSnapshot?
}

struct WaqarWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> WaqarWidgetEntry {
        WaqarWidgetEntry(date: .now, snapshot: nil)
    }
    func getSnapshot(in context: Context, completion: @escaping (WaqarWidgetEntry) -> Void) {
        completion(WaqarWidgetEntry(date: .now,
                                    snapshot: WaqarWidgetStorage.load(from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<WaqarWidgetEntry>) -> Void) {
        let now = Date()
        let snapshot = WaqarWidgetStorage.load(from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
        // WidgetKit controls real refresh frequency. Countdown uses Text(date, style: .timer).
        completion(Timeline(entries: [WaqarWidgetEntry(date: now, snapshot: snapshot)],
                            policy: .after(now.addingTimeInterval(15 * 60))))
    }
}

private enum WidgetColors {
    static let forest = Color(red: 41.0/255.0, green: 73.0/255.0, blue: 54.0/255.0)
    static let ivory = Color(red: 248.0/255.0, green: 246.0/255.0, blue: 239.0/255.0)
    static let sage = Color(red: 121.0/255.0, green: 148.0/255.0, blue: 129.0/255.0)
}

struct WaqarWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WaqarWidgetEntry
    let type: WaqarWidgetType

    var body: some View {
        Group {
            if family == .accessoryCircular || family == .accessoryInline || family == .accessoryRectangular {
                lockContent
            } else {
                mainContent
            }
        }
        .containerBackground(for: .widget) { WidgetColors.ivory }
        .environment(\.locale, WaqarArabic.locale)
        .widgetURL(type.deeplink)
    }

    private var mainContent: some View {
        Group {
            switch type {
        case .nextPrayer: VStack(alignment: .leading, spacing: 9) {
            Label("الصلاة القادمة", systemImage: "bell")
            prayerDetails
        }
        case .resumeQuran: VStack(alignment: .leading, spacing: 10) {
            Label("متابعة القرآن", systemImage: "book.closed")
            Text(entry.snapshot?.quranPage.map { "الصفحة \(WaqarArabic.digits($0))" } ?? "لا يوجد موضع محفوظ")
                .font(.headline)
        }
        case .adhkar: VStack(alignment: .leading, spacing: 10) {
            Label("أذكار اليوم", systemImage: "hands.sparkles")
            Text("الصباح: \(WaqarArabic.digits(entry.snapshot?.morningDhikrCompleted ?? 0))")
            Text("المساء: \(WaqarArabic.digits(entry.snapshot?.eveningDhikrCompleted ?? 0))")
        }
        case .qibla: VStack(alignment: .leading, spacing: 10) {
            Label("القبلة", systemImage: "location.north.circle")
            Text("افتح التطبيق لمعرفة الاتجاه")
                .font(.subheadline)
        }
        case .prayerTimes: VStack(alignment: .leading, spacing: 9) {
            Text("مواقيت الصلاة").font(.headline)
            if let rows = entry.snapshot?.prayerTimes, !rows.isEmpty {
                HStack {
                    ForEach(rows, id: \.name) { row in
                        VStack(spacing: 4) {
                            Text(row.name).font(.caption2)
                            Text(row.time, format: .dateTime.hour().minute()).font(.caption2.monospacedDigit())
                        }.frame(maxWidth: .infinity)
                    }
                }
            } else { Text("افتح وقار لتحديث المواقيت") }
        }
        case .dailyWird: VStack(alignment: .leading, spacing: 10) {
            Text("ورد اليوم").font(.headline)
            Text(entry.snapshot?.quranPage.map { "تابع من الصفحة \(WaqarArabic.digits($0))" } ?? "افتح القرآن لبدء وردك")
            Text("أذكار الصباح: \(WaqarArabic.digits(entry.snapshot?.morningDhikrCompleted ?? 0))")
        }
        case .dailySummary: VStack(alignment: .leading, spacing: 13) {
            Text("وقار • ملخص اليوم").font(.title3.weight(.bold))
            prayerDetails
            Divider()
            Text(entry.snapshot?.quranPage.map { "آخر قراءة: صفحة \(WaqarArabic.digits($0))" } ?? "لا يوجد موضع قراءة محفوظ")
            Text("الختمة: \(WaqarArabic.digits(entry.snapshot?.khatmaPagesConfirmed ?? 0)) / ٦٠٤")
            Text("الأذكار متاحة بعد اعتماد النصوص")
        }
        default: EmptyView()
            }
        }
        .font(.subheadline)
        .foregroundStyle(WidgetColors.forest)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private var prayerDetails: some View {
        if let s = entry.snapshot, s.hasValidFuturePrayer(relativeTo: entry.date),
           let when = s.nextPrayerDate, let name = s.nextPrayerArabicName {
            Text(name).font(.title3.weight(.bold))
            Text(when, style: .timer).font(.headline.monospacedDigit())
        } else {
            Text("الموعد غير متاح")
                .font(.subheadline)
            Text("افتح وقار لتحديث المدينة")
                .font(.caption2)
        }
    }

    @ViewBuilder private var lockContent: some View {
        switch type {
        case .lockPrayer:
            VStack(alignment: .leading, spacing: 3) {
                Text("الصلاة القادمة").font(.caption2)
                if let s = entry.snapshot, s.hasValidFuturePrayer(relativeTo: entry.date), let date = s.nextPrayerDate {
                    Text("\(s.nextPrayerArabicName ?? "") • \(WaqarArabic.digits(date.formatted(date: .omitted, time: .shortened)))").font(.footnote.bold())
                } else { Text("افتح وقار لتحديث الصلاة").font(.caption) }
            }
        case .lockQuran:
            VStack(spacing: 0) {
                Image(systemName: "book.closed")
                Text(entry.snapshot?.quranPage.map { WaqarArabic.digits($0) } ?? "—").font(.caption)
            }
        case .lockQibla:
            Label("افتح القبلة في وقار", systemImage: "location.north.circle")
        default: EmptyView()
        }
    }
}

/// Builds the configuration shared by all ten widgets. WidgetKit requires every `Widget`
/// to have a no-argument `init()`, so each approved configuration is its own small type below.
func waqarWidgetConfiguration(_ type: WaqarWidgetType) -> some WidgetConfiguration {
    StaticConfiguration(kind: type.rawValue, provider: WaqarWidgetProvider()) { entry in
        WaqarWidgetView(entry: entry, type: type)
    }
    .configurationDisplayName(type.arabicTitle)
    .description("ويدجت وقار — معلومات من تطبيقك فقط")
    .supportedFamilies(type.families)
}

struct NextPrayerWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.nextPrayer) } }
struct ResumeQuranWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.resumeQuran) } }
struct AdhkarWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.adhkar) } }
struct QiblaWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.qibla) } }
struct PrayerTimesWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.prayerTimes) } }
struct DailyWirdWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.dailyWird) } }
struct DailySummaryWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.dailySummary) } }
struct LockPrayerWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.lockPrayer) } }
struct LockQuranWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.lockQuran) } }
struct LockQiblaWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.lockQibla) } }

@main
struct WaqarWidgetBundle: WidgetBundle {
    var body: some Widget {
        NextPrayerWidget()
        ResumeQuranWidget()
        AdhkarWidget()
        QiblaWidget()
        PrayerTimesWidget()
        DailyWirdWidget()
        DailySummaryWidget()
        LockPrayerWidget()
        LockQuranWidget()
        LockQiblaWidget()
    }
}
