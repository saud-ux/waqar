import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// D260: the kinds, their entry and their view are in WaqarWidgetKinds.swift (compiled in the app too).

struct WaqarWidgetProvider: TimelineProvider {
    /// D293: a widget on a photo changes at midnight only. A picture for every prayer and every step of the sky would be
    /// more than the memory a widget has.
    var daily = false

    private func stored() -> WaqarWidgetSnapshot? {
        WaqarLanguageStore.loadForWidgets()
        return WaqarWidgetStorage.load(from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
    }

    func placeholder(in context: Context) -> WaqarWidgetEntry {
        WaqarLanguageStore.loadForWidgets()
        // WidgetKit redacts placeholders; the sample only gives them a realistic shape.
        return WaqarWidgetEntry(date: .now, snapshot: WaqarWidgetTimeline.sampleSnapshot(now: .now), isSample: true)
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
        if daily {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = snapshot.flatMap { $0.timeZoneIdentifier }.flatMap(TimeZone.init(identifier:)) ?? .current
            let nights = (1...2).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now)) }
            completion(Timeline(entries: ([now] + nights).map { WaqarWidgetEntry(date: $0, snapshot: snapshot) }, policy: .after(now.addingTimeInterval(6 * 3600))))
            return
        }
        let dates = WaqarWidgetTimeline.entryDates(for: snapshot, now: now)
        let entries = dates.map { date in
            WaqarWidgetEntry(date: date, snapshot: snapshot,
                             relevance: TimelineEntryRelevance(score: WaqarWidgetTimeline.relevance(for: snapshot, at: date)))
        }
        completion(Timeline(entries: entries, policy: .after(WaqarWidgetTimeline.refreshDate(for: dates, now: now))))
    }
}

/// Builds the configuration shared by all the widgets. WidgetKit requires every `Widget`
/// to have a no-argument `init()`, so each approved configuration is its own small type below.
func waqarWidgetConfiguration(_ type: WaqarWidgetType) -> some WidgetConfiguration {
    StaticConfiguration(kind: type.rawValue, provider: WaqarWidgetProvider(daily: type == .dailyVerse && WaqarDayGround.showsPhoto)) { entry in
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
struct DailyDuaWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.dailyDua) } }
struct PrayerRingWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.prayerRing) } }
struct HijriDateWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.hijriDate) } }
struct KhatmaWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.khatma) } }
struct DailyVerseWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.dailyVerse) } }
struct LockPrayerTimesWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.lockPrayerTimes) } }
struct ApprovedPrayerWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.approvedPrayer) } }
struct PrayerListWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.prayerList) } }
struct PrayerTidyWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.prayerTidy) } }
struct PrayerCountWidget: Widget { var body: some WidgetConfiguration { waqarWidgetConfiguration(.prayerCount) } }

@main
struct WaqarWidgetBundle: WidgetBundle {
    /// The gallery's names are read as soon as the bundle exists.
    init() { WaqarLanguageStore.loadForWidgets() }

    var body: some Widget {
        // D293 (owner: «هذي الاشكال الرئيسيه لوقار»): the main three first.
        DailySummaryWidget()
        PrayerListWidget()
        PrayerRingWidget()
        NextPrayerWidget()
        ResumeQuranWidget()
        AdhkarWidget()
        QiblaWidget()
        PrayerTimesWidget()
        DailyWirdWidget()
        LockPrayerWidget()
        LockQuranWidget()
        LockQiblaWidget()
        DailyDuaWidget()
        HijriDateWidget()
        KhatmaWidget()
        DailyVerseWidget()
        LockPrayerTimesWidget()
        ApprovedPrayerWidget()
        // D185: two NEW Lock Screen kinds and the iOS 18 control (WaqarLockAdhkarWidgets.swift).
        LockAdhkarCircleWidget()
        LockAdhkarCardWidget()
        // D238: three NEW kinds (WaqarD238Widgets.swift) and the Umrah Live Activity.
        PrayerTidyWidget()
        PrayerCountWidget()
        AdhkarCounterWidget()
        ListeningWidget()
        WaqarUmrahLiveActivity()
        // Design 107 ٣ «الرقم الكبير»: the Ramadan countdown on the Lock Screen and in the Dynamic Island.
        WaqarRamadanLiveActivity()
        // D243: one NEW kind, «من وقار» (WaqarPanelWidget.swift), drawn from the control panel.
        PanelWidget()
        // D268: «اسم اليوم» (WaqarNameWidget.swift), with WAQAR_NAMES_WIDGET (project.yml). iOS cannot take a kind out of its
        // list while the app runs: with the names hidden it shows the day's verse.
        #if WAQAR_NAMES_WIDGET
        NameOfDayWidget()
        #endif
        // D293: «حديث اليوم» (WaqarHadithWidget.swift); with the hadiths hidden it shows the day's verse too.
        HadithOfDayWidget()
        if #available(iOS 18.0, *) {
            WaqarAdhkarControl()
            WaqarTasbihControl()
        }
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
#Preview("دعاء اليوم", as: .systemSmall) { DailyDuaWidget() } timeline: { previewEntry; emptyEntry }
#Preview("دعاء اليوم — مستطيل", as: .systemMedium) { DailyDuaWidget() } timeline: { previewEntry; emptyEntry }
#Preview("دعاء اليوم — شاشة القفل", as: .accessoryRectangular) { DailyDuaWidget() } timeline: { previewEntry }
#Preview("حلقة الصلاة", as: .systemSmall) { PrayerRingWidget() } timeline: { previewEntry; emptyEntry }
#Preview("حلقة الصلاة — شاشة القفل", as: .accessoryCircular) { PrayerRingWidget() } timeline: { previewEntry }
#Preview("التقويم الهجري", as: .systemSmall) { HijriDateWidget() } timeline: { previewEntry }
#Preview("التقويم الهجري — شاشة القفل", as: .accessoryCircular) { HijriDateWidget() } timeline: { previewEntry }
#Preview("الختمة", as: .systemSmall) { KhatmaWidget() } timeline: { previewEntry; emptyEntry }
#Preview("الختمة — شاشة القفل", as: .accessoryRectangular) { KhatmaWidget() } timeline: { previewEntry }
#Preview("آية اليوم", as: .systemMedium) { DailyVerseWidget() } timeline: { previewEntry; emptyEntry }
#Preview("مواقيت الصلاة — شاشة القفل", as: .accessoryRectangular) { LockPrayerTimesWidget() } timeline: { previewEntry; emptyEntry }
#Preview("الصلاة الجديدة — فاتح", as: .systemMedium) { ApprovedPrayerWidget() } timeline: { previewEntry; emptyEntry }
#Preview("الصلاة الجديدة — صغير", as: .systemSmall) { ApprovedPrayerWidget() } timeline: { previewEntry; emptyEntry }
#Preview("مواقيت اليوم", as: .systemLarge) { PrayerListWidget() } timeline: { previewEntry; emptyEntry }
#Preview("مواقيت اليوم — مرتّبة", as: .systemLarge) { PrayerTidyWidget() } timeline: { previewEntry; emptyEntry }
#Preview("العدّ للصلاة القادمة", as: .systemLarge) { PrayerCountWidget() } timeline: { previewEntry; emptyEntry }
#endif
