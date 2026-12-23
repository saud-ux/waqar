import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

/// The ten Phase 07 configurations (4 small, 2 medium, 1 large, 3 Lock Screen) and six added on
/// 2026-11-03 (دعاء اليوم، حلقة الصلاة، التقويم الهجري، الختمة، آية اليوم، مواقيت القفل). Kind
/// identifiers and families are fixed (changing a kind would remove the user's placed widgets).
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
    case dailyDua = "waqar.widget.dailyDua"
    case prayerRing = "waqar.widget.prayerRing"
    case hijriDate = "waqar.widget.hijriDate"
    case khatma = "waqar.widget.khatma"
    case dailyVerse = "waqar.widget.dailyVerse"
    case lockPrayerTimes = "waqar.widget.lockPrayerTimes"
    /// NEW kind. Never rename or replace any of the earlier 16 kinds.
    case approvedPrayer = "waqar.widget.approvedPrayer"
    /// D238: NEW kind, «28» the day's prayers as a list. Never rename or replace any earlier kind.
    case prayerList = "waqar.widget.prayerList"
    /// Design 96 «١» and «٤» (owner, 2026-12-23): NEW kinds. Never rename or replace any earlier kind.
    case prayerTidy = "waqar.widget.prayerTidy"
    case prayerCount = "waqar.widget.prayerCount"

    var arabicTitle: String {
        switch self {
        case .nextPrayer: return tr("الصلاة القادمة")
        case .resumeQuran: return tr("متابعة القرآن")
        case .adhkar: return tr("أذكار اليوم")
        case .qibla: return tr("القبلة")
        case .prayerTimes: return tr("مواقيت الصلاة")
        case .dailyWird: return tr("ورد اليوم")
        case .dailySummary: return tr("ملخص اليوم")
        case .lockPrayer: return tr("الصلاة — شاشة القفل")
        case .lockQuran: return tr("القرآن — شاشة القفل")
        case .lockQibla: return tr("القبلة — شاشة القفل")
        case .dailyDua: return tr("دعاء اليوم")
        case .prayerRing: return tr("حلقة الصلاة القادمة")
        case .hijriDate: return tr("التقويم الهجري")
        case .khatma: return tr("تقدّم الختمة")
        case .dailyVerse: return tr("آية اليوم")
        case .lockPrayerTimes: return tr("مواقيت الصلاة — شاشة القفل")
        case .approvedPrayer: return tr("الصلاة القادمة — التصميم المعتمد")
        case .prayerList: return tr("مواقيت اليوم")
        case .prayerTidy: return tr("مواقيت اليوم — مرتّبة")
        case .prayerCount: return tr("العدّ للصلاة القادمة")
        }
    }

    var arabicDescription: String {
        switch self {
        case .nextPrayer, .lockPrayer: return tr("الصلاة القادمة ووقتها والعدّ التنازلي، بمواقيت مدينتك المحسوبة في وقار.")
        case .resumeQuran, .lockQuran: return tr("موضع القراءة المحفوظ وتقدم الختمة.")
        case .adhkar: return tr("أذكار الصباح أو المساء بحسب الوقت، تفتحها بضغطة.")
        case .qibla, .lockQibla: return tr("اختصار لفتح القبلة في وقار.")
        case .prayerTimes: return tr("مواقيت اليوم مع الشروق والصلاة القادمة.")
        case .dailyWird: return tr("ورد القرآن والأذكار لهذا اليوم.")
        case .dailySummary: return tr("الصلاة القادمة، ما أُدّي اليوم، والقرآن والأذكار.")
        case .dailyDua: return tr("دعاء يتجدد كل يوم، من القرآن ومن حصن المسلم بعد اعتماده.")
        case .prayerRing: return tr("اسم الصلاة القادمة والعدّ التنازلي إلى أذانها؛ شاشة القفل تعرض الوقت بوضوح بدل حلقة مبهمة.")
        case .hijriDate: return tr("ورقة اليوم من التقويم الهجري، وأقرب مناسبة.")
        case .khatma: return tr("السورة والجزء والصفحة، والأجزاء الثلاثون، وكم باقي.")
        case .dailyVerse: return tr("آية تتجدد كل يوم من المصحف الرسمي.")
        case .lockPrayerTimes: return tr("مواقيت الصلاة الخمس؛ اضغط لفتح صفحة مواقيت الصلاة.")
        case .approvedPrayer: return tr("ويدجت الصلاة الإضافي بتصميمه العاجي والداكن، مع تأكيد صليتها؟ مباشرة بعد الأذان.")
        case .prayerList: return tr("مواقيت اليوم الست، والجاية أكبر مع العدّ التنازلي.")
        case .prayerTidy: return tr("الصلاة القادمة وكم باقي عليها، وتحتها باقي المواقيت مرتّبة، بألوان مظهر وقار.")
        case .prayerCount: return tr("كم باقي على الصلاة القادمة بخط كبير، والمواقيت الست في عمودين، بألوان مظهر وقار.")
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
        case .dailyDua: return [.systemSmall, .systemMedium, .accessoryRectangular]
        case .prayerRing, .hijriDate: return [.systemSmall, .accessoryCircular]
        case .khatma: return [.systemSmall, .accessoryRectangular]
        case .dailyVerse: return [.systemMedium]
        case .lockPrayerTimes: return [.accessoryRectangular]
        case .approvedPrayer: return [.systemSmall, .systemMedium]
        case .prayerList, .prayerTidy, .prayerCount: return [.systemLarge]
        }
    }

    var deepLink: WaqarDeepLink {
        switch self {
        case .resumeQuran, .lockQuran, .khatma: return .quranResume
        case .adhkar: return .tab(.adhkar)
        case .dailyWird: return .quranResume
        case .qibla, .lockQibla: return .qibla
        case .prayerTimes, .lockPrayerTimes, .approvedPrayer, .prayerList, .prayerTidy, .prayerCount: return .prayerTimes
        case .nextPrayer, .dailySummary, .lockPrayer, .prayerRing,
             .dailyDua, .dailyVerse, .hijriDate: return .tab(.home)
        }
    }

    var isAccessory: Bool { families.allSatisfy(\.isAccessory) }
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
        let dates = WaqarWidgetTimeline.entryDates(for: snapshot, now: now)
        let entries = dates.map { date in
            WaqarWidgetEntry(date: date, snapshot: snapshot,
                             relevance: TimelineEntryRelevance(score: WaqarWidgetTimeline.relevance(for: snapshot, at: date)))
        }
        completion(Timeline(entries: entries, policy: .after(WaqarWidgetTimeline.refreshDate(for: dates, now: now))))
    }
}

extension WidgetFamily {
    var isAccessory: Bool { [.accessoryCircular, .accessoryRectangular, .accessoryInline].contains(self) }
}

struct WaqarWidgetView: View {
    let entry: WaqarWidgetEntry
    let type: WaqarWidgetType
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let facts = WaqarWidgetFacts(entry: entry)
        content(facts)
            .environment(\.waqarLockTextScale, WaqarLockWidgetTextSize.stored.scale)
            .environment(\.layoutDirection, .waqar)
            .environment(\.locale, WaqarArabic.locale)
            .widgetURL(destination(for: facts))
            .containerBackground(for: .widget) {
                if family.isAccessory {
                    Color.clear
                } else {
                    waqarDailyBackground(type, family: family, facts: facts)
                }
            }
            .waqarWidgetLook(accessory: family.isAccessory)
    }

    /// A dua widget points to the exact local-day text that it is displaying.
    /// The other widget destinations remain stable through existing kind IDs.
    private func destination(for facts: WaqarWidgetFacts) -> URL {
        if type == .dailyDua, let day = facts.dailyText?.localDay {
            return WaqarDeepLink.dailyDua(day: day).url
        }
        return type.deepLink.url
    }

    @ViewBuilder private func content(_ facts: WaqarWidgetFacts) -> some View {
        switch type {
        // These six draw their own colours for light and dark (D158–D163).
        case .nextPrayer: NextPrayerSmallView(facts: facts)
        case .resumeQuran: ResumeQuranSmallView(facts: facts)
        case .adhkar: AdhkarSmallView(facts: facts)
        case .prayerTimes: PrayerTimesMediumView(facts: facts)
        case .dailyWird: DailyWirdMediumView(facts: facts)
        case .dailySummary: DailySummaryLargeView(facts: facts)
        // This one sits on a light ground in both appearances (D80): text without its own colour
        // is ink, never the system's white of dark mode.
        case .qibla: QiblaSmallView(facts: facts).foregroundStyle(WidgetColors.ink)
        case .lockPrayer: LockPrayerRectangularView(facts: facts)
        case .lockQuran: LockQuranCircularView(facts: facts)
        case .lockQibla: LockQiblaInlineView()
        case .dailyDua: DailyDuaView(facts: facts)
        case .prayerRing: PrayerRingView(facts: facts)
        case .hijriDate: HijriDateView(facts: facts)
        case .khatma: KhatmaView(facts: facts)
        case .dailyVerse: DailyVerseView(facts: facts)
        case .lockPrayerTimes: LockPrayerTimesView(facts: facts)
        case .approvedPrayer: WaqarApprovedPrayerWidgetView(facts: facts)
        case .prayerList: PrayerListLargeView(facts: facts)
        case .prayerTidy: PrayerTidyLargeView(facts: facts)
        case .prayerCount: PrayerCountLargeView(facts: facts)
        }
    }
}

/// Builds the configuration shared by all the widgets. WidgetKit requires every `Widget`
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
        DailyDuaWidget()
        PrayerRingWidget()
        HijriDateWidget()
        KhatmaWidget()
        DailyVerseWidget()
        LockPrayerTimesWidget()
        ApprovedPrayerWidget()
        // D185: two NEW Lock Screen kinds and the iOS 18 control (WaqarLockAdhkarWidgets.swift).
        LockAdhkarCircleWidget()
        LockAdhkarCardWidget()
        // D238: three NEW kinds (WaqarD238Widgets.swift) and the Umrah Live Activity.
        PrayerListWidget()
        PrayerTidyWidget()
        PrayerCountWidget()
        AdhkarCounterWidget()
        ListeningWidget()
        WaqarUmrahLiveActivity()
        // Design 107 ٣ «الرقم الكبير»: the Ramadan countdown on the Lock Screen and in the Dynamic Island.
        WaqarRamadanLiveActivity()
        // D243: one NEW kind, «من وقار» (WaqarPanelWidget.swift), drawn from the control panel.
        PanelWidget()
        if #available(iOS 18.0, *) {
            WaqarAdhkarControl()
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
