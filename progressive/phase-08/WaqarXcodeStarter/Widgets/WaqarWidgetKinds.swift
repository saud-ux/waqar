import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

// D260: the widget kinds, their entry and their view, moved here from WaqarWidgets.swift (which keeps the provider,
// the configurations and the @main bundle) so the app compiles them too: «الويدجت» previews each widget with its
// real drawing (project.yml lists this file in both targets).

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
        case .resumeQuran: return tr("تابع القراءة")
        case .adhkar: return tr("الأذكار")
        case .qibla: return tr("القبلة")
        case .prayerTimes: return tr("المواقيت: شريط")
        case .dailyWird: return tr("ورد اليوم")
        case .dailySummary: return tr("يومك كاملًا")
        case .lockPrayer: return tr("الصلاة القادمة")
        case .lockQuran: return tr("تابع القراءة")
        case .lockQibla: return tr("القبلة")
        case .dailyDua: return tr("دعاء اليوم")
        case .prayerRing: return tr("الصلاة القادمة: حلقة")
        case .hijriDate: return tr("التقويم الهجري")
        case .khatma: return tr("الختمة")
        case .dailyVerse: return tr("آية اليوم")
        case .lockPrayerTimes: return tr("المواقيت")
        case .approvedPrayer: return tr("الصلاة القادمة: كلاسيكي")
        case .prayerList: return tr("المواقيت: قائمة")
        case .prayerTidy: return tr("المواقيت: بطاقة")
        case .prayerCount: return tr("المواقيت: عدّ تنازلي")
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
        case .khatma: return tr("السورة والجزء والصفحة، والأجزاء الثلاثون، وكم بقي.")
        case .dailyVerse: return tr("آية تتجدد كل يوم من المصحف الرسمي.")
        case .lockPrayerTimes: return tr("مواقيت الصلاة الخمس؛ اضغط لفتح صفحة مواقيت الصلاة.")
        case .approvedPrayer: return tr("ويدجت الصلاة الإضافي بتصميمه العاجي والداكن، مع تأكيد صليتها؟ مباشرة بعد الأذان.")
        case .prayerList: return tr("مواقيت اليوم الست، والقادمة أكبر مع العدّ التنازلي.")
        case .prayerTidy: return tr("الصلاة القادمة وكم بقي عليها، وتحتها بقية المواقيت مرتّبة، بألوان مظهر وقار.")
        case .prayerCount: return tr("كم بقي على الصلاة القادمة بخط كبير، والمواقيت الست في عمودين، بألوان مظهر وقار.")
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
        // D293: small and large too, on a photo.
        case .dailyVerse: return [.systemSmall, .systemMedium, .systemLarge]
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
    /// Gallery and Xcode previews only, in the phone's widget list; never the user's data.
    var isSample = false
    var relevance: TimelineEntryRelevance?
}

extension WidgetFamily {
    var isAccessory: Bool { [.accessoryCircular, .accessoryRectangular, .accessoryInline].contains(self) }
}

struct WaqarWidgetView: View {
    let entry: WaqarWidgetEntry
    let type: WaqarWidgetType
    @Environment(\.widgetFamily) private var family

    var body: some View {
        // D260: a widget whose look was saved on «الويدجت» is drawn in that look; any other is drawn as before. The
        // Lock Screen families keep their own drawing.
        let group = UserDefaults(suiteName: WaqarWidgetStorage.appGroup)
        // D293: «آية اليوم» with nothing saved is on its photo.
        let saved = family.isAccessory ? nil : WaqarWidgetStyles.styledRecord(kind: type.rawValue, size: family.waqarCardSize, in: group)
            ?? WaqarDayGround.approved(kind: type.rawValue)
        // D270: a look that changes WAQAR's own drawing keeps that drawing.
        let own = WaqarOwnTweak(saved)
        let facts = WaqarWidgetFacts(entry: entry, own: own)
        if let styled = saved, own == nil {
            WaqarStyledWidget(card: styled.0, record: styled.1, facts: facts,
                              extras: WaqarStyledExtras(qibla: type == .qibla ? WaqarWidgetQibla.load(from: group) : nil))
                .environment(\.layoutDirection, .waqar)
                .environment(\.locale, WaqarArabic.locale)
                .widgetURL(destination(for: facts))
                .waqarWidgetGround {
                    WaqarDayGround(card: styled.0, record: styled.1, facts: facts, shape: .init(family) ?? .medium)
                }
                .waqarWidgetLook()
        } else {
            WaqarWidgetContentView(type: type, facts: facts)
                .waqarOwn(own)
                .environment(\.waqarLockTextScale, WaqarLockWidgetTextSize.stored.scale)
                .environment(\.layoutDirection, .waqar)
                .environment(\.locale, WaqarArabic.locale)
                .widgetURL(destination(for: facts))
                .waqarWidgetGround(accessory: family.isAccessory) {
                    if family.isAccessory {
                        Color.clear
                    } else {
                        WaqarOwnGround(own: own, facts: facts) { waqarDailyBackground(type, family: family, facts: facts) }
                    }
                }
                .waqarWidgetLook(accessory: family.isAccessory)
        }
    }

    /// A dua widget points to the exact local-day text that it is displaying.
    /// The other widget destinations remain stable through existing kind IDs.
    private func destination(for facts: WaqarWidgetFacts) -> URL {
        if type == .dailyDua, let day = facts.dailyText?.localDay {
            return WaqarDeepLink.dailyDua(day: day).url
        }
        return type.deepLink.url
    }
}

/// Each kind's own drawing, without its background (the app's previews draw the background themselves).
struct WaqarWidgetContentView: View {
    let type: WaqarWidgetType
    let facts: WaqarWidgetFacts

    var body: some View {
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

private struct WaqarShownFamilyKey: EnvironmentKey {
    static let defaultValue: WidgetFamily? = nil
}

extension EnvironmentValues {
    /// D260: the size an app preview draws a widget at. WidgetKit's own `widgetFamily` cannot be set outside a widget,
    /// so the views whose layout depends on the size read this first; nil (every real widget) changes nothing.
    var waqarShownFamily: WidgetFamily? {
        get { self[WaqarShownFamilyKey.self] }
        set { self[WaqarShownFamilyKey.self] = newValue }
    }
}
