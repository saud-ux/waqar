import SwiftUI
import WidgetKit
import WaqarPresentationCore

/// The ten approved configurations: 4 small, 2 medium, 1 large, 3 Lock Screen. Kind identifiers
/// and families are fixed (changing a kind would remove the user's placed widgets).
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

    var arabicDescription: String {
        switch self {
        case .nextPrayer, .lockPrayer: return "الصلاة القادمة ووقتها والعدّ التنازلي، بمواقيت مدينتك المحسوبة في وقار."
        case .resumeQuran, .lockQuran: return "موضع القراءة المحفوظ وتقدم الختمة."
        case .adhkar: return "حالة الأذكار اليومية (تُعرض بعد اعتماد النصوص)."
        case .qibla, .lockQibla: return "اختصار لفتح القبلة في وقار."
        case .prayerTimes: return "مواقيت اليوم مع الشروق والصلاة القادمة."
        case .dailyWird: return "ورد القرآن والأذكار لهذا اليوم."
        case .dailySummary: return "الصلاة القادمة، ما أُدّي اليوم، والقرآن والأذكار."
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

    var deepLink: WaqarDeepLink {
        switch self {
        case .resumeQuran, .lockQuran: return .quranResume
        case .adhkar: return .tab(.adhkar)
        case .dailyWird: return .quranResume
        case .qibla, .lockQibla: return .qibla
        case .nextPrayer, .prayerTimes, .dailySummary, .lockPrayer: return .tab(.home)   // D23: times on Home
        }
    }

    var isAccessory: Bool { families.allSatisfy { [.accessoryCircular, .accessoryRectangular, .accessoryInline].contains($0) } }
}

struct WaqarWidgetEntry: TimelineEntry {
    var date: Date
    var snapshot: WaqarWidgetSnapshot?
    /// Gallery and Xcode previews only, shown with a "معاينة" badge; never the user's data.
    var isSample = false
    var relevance: TimelineEntryRelevance?
}

struct WaqarWidgetProvider: TimelineProvider {
    private func stored() -> WaqarWidgetSnapshot? {
        WaqarWidgetStorage.load(from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
    }

    func placeholder(in context: Context) -> WaqarWidgetEntry {
        // WidgetKit redacts placeholders; the sample only gives them a realistic shape.
        WaqarWidgetEntry(date: .now, snapshot: WaqarWidgetTimeline.sampleSnapshot(now: .now), isSample: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (WaqarWidgetEntry) -> Void) {
        let now = Date()
        if let real = stored() {
            completion(WaqarWidgetEntry(date: now, snapshot: real))
        } else if context.isPreview {
            completion(WaqarWidgetEntry(date: now, snapshot: WaqarWidgetTimeline.sampleSnapshot(now: now), isSample: true))
        } else {
            completion(WaqarWidgetEntry(date: now, snapshot: nil))
        }
    }

    /// Entries at each stored prayer time (the next prayer changes on its own), 30 minutes before
    /// each (relevance), and at local midnight; countdowns are system-rendered. WidgetKit decides
    /// the real refresh budget; the app also reloads timelines whenever its data changes.
    func getTimeline(in context: Context, completion: @escaping (Timeline<WaqarWidgetEntry>) -> Void) {
        let now = Date()
        let snapshot = stored()
        let dates = WaqarWidgetTimeline.entryDates(for: snapshot, now: now)
        let entries = dates.map { date in
            WaqarWidgetEntry(date: date, snapshot: snapshot,
                             relevance: TimelineEntryRelevance(score: WaqarWidgetTimeline.relevance(for: snapshot, at: date)))
        }
        completion(Timeline(entries: entries, policy: .after(WaqarWidgetTimeline.refreshDate(for: dates, now: now))))
    }
}

struct WaqarWidgetView: View {
    let entry: WaqarWidgetEntry
    let type: WaqarWidgetType

    var body: some View {
        let facts = WaqarWidgetFacts(entry: entry)
        content(facts)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, WaqarArabic.locale)
            .widgetURL(type.deepLink.url)
            .containerBackground(for: .widget) {
                if type.isAccessory { Color.clear } else { WidgetColors.ivory }
            }
    }

    @ViewBuilder private func content(_ facts: WaqarWidgetFacts) -> some View {
        switch type {
        case .nextPrayer: NextPrayerSmallView(facts: facts)
        case .resumeQuran: ResumeQuranSmallView(facts: facts)
        case .adhkar: AdhkarSmallView(facts: facts)
        case .qibla: QiblaSmallView(facts: facts)
        case .prayerTimes: PrayerTimesMediumView(facts: facts)
        case .dailyWird: DailyWirdMediumView(facts: facts)
        case .dailySummary: DailySummaryLargeView(facts: facts)
        case .lockPrayer: LockPrayerRectangularView(facts: facts)
        case .lockQuran: LockQuranCircularView(facts: facts)
        case .lockQibla: LockQiblaInlineView()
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
    .description(type.arabicDescription)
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

#if DEBUG
// Xcode previews only (labelled sample data, never shipped as user data).
private let previewEntry = WaqarWidgetEntry(date: .now, snapshot: WaqarWidgetTimeline.sampleSnapshot(now: .now), isSample: true)
private let emptyEntry = WaqarWidgetEntry(date: .now, snapshot: nil)

#Preview("الصلاة القادمة", as: .systemSmall) { NextPrayerWidget() } timeline: { previewEntry; emptyEntry }
#Preview("متابعة القرآن", as: .systemSmall) { ResumeQuranWidget() } timeline: { previewEntry; emptyEntry }
#Preview("أذكار اليوم", as: .systemSmall) { AdhkarWidget() } timeline: { previewEntry }
#Preview("القبلة", as: .systemSmall) { QiblaWidget() } timeline: { previewEntry }
#Preview("مواقيت الصلاة", as: .systemMedium) { PrayerTimesWidget() } timeline: { previewEntry; emptyEntry }
#Preview("ورد اليوم", as: .systemMedium) { DailyWirdWidget() } timeline: { previewEntry }
#Preview("ملخص اليوم", as: .systemLarge) { DailySummaryWidget() } timeline: { previewEntry; emptyEntry }
#Preview("الصلاة — شاشة القفل", as: .accessoryRectangular) { LockPrayerWidget() } timeline: { previewEntry; emptyEntry }
#Preview("القرآن — شاشة القفل", as: .accessoryCircular) { LockQuranWidget() } timeline: { previewEntry; emptyEntry }
#Preview("القبلة — شاشة القفل", as: .accessoryInline) { LockQiblaWidget() } timeline: { previewEntry }
#endif
