import SwiftUI
import WidgetKit
import WaqarPresentationCore
import WaqarWords

/// D185 (2026-12-04): quick access to the adhkar from the Lock Screen, as the owner approved on the
/// design page: a circle with the adhkar name written large («أذكار» small, «المساء» big), the card
/// «بطاقة أول ذكر» that takes two spaces, and a control for the bottom of the Lock Screen (iOS 18).
/// All three follow `WaqarLockAdhkar` (after each adhan, morning, evening, sleep) and open that
/// section. These are NEW kinds: never rename them or any of the earlier seventeen.
enum WaqarLockAdhkarKind: String {
    case circle = "waqar.widget.lockAdhkar"
    case card = "waqar.widget.lockAdhkarCard"
    /// The iOS 18 control; reloaded by the app at prayer transitions and by this extension's timeline.
    static let control = "waqar.control.adhkar"
    /// D272: a second control, «التسبيح».
    static let tasbihControl = "waqar.control.tasbih"
}

struct WaqarLockAdhkarEntry: TimelineEntry {
    var date: Date
    var snapshot: WaqarWidgetSnapshot?
    var moment: WaqarLockAdhkarMoment { WaqarLockAdhkar.moment(snapshot: snapshot, at: date) }
}

/// One entry at each moment the section can change (every adhan, 30 minutes after it, 11 pm and
/// midnight in the prayer location's zone) across the next two days.
struct WaqarLockAdhkarProvider: TimelineProvider {
    private func stored() -> WaqarWidgetSnapshot? {
        WaqarLanguageStore.loadForWidgets()
        return WaqarWidgetStorage.load(from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
    }

    func placeholder(in context: Context) -> WaqarLockAdhkarEntry {
        WaqarLanguageStore.loadForWidgets()
        return WaqarLockAdhkarEntry(date: .now, snapshot: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (WaqarLockAdhkarEntry) -> Void) {
        completion(WaqarLockAdhkarEntry(date: .now, snapshot: stored()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WaqarLockAdhkarEntry>) -> Void) {
        let now = Date()
        let snapshot = stored()
        let dates = [now] + WaqarLockAdhkar.changeDates(snapshot: snapshot, now: now)
            .prefix(WaqarWidgetTimeline.maximumEntries - 1)
        let entries = dates.map { WaqarLockAdhkarEntry(date: $0, snapshot: snapshot) }
        if #available(iOS 18.0, *) {
            ControlCenter.shared.reloadControls(ofKind: WaqarLockAdhkarKind.control)
        }
        completion(Timeline(entries: entries, policy: .after(dates.last ?? now.addingTimeInterval(6 * 3600))))
    }
}

extension WaqarLockAdhkarMoment {
    var symbol: String {
        switch section {
        case .morning: return "sun.max.fill"
        case .afterPrayer, nil: return "hands.sparkles.fill"
        case .evening: return "moon.fill"
        case .sleep: return "moon.stars.fill"
        }
    }
}

/// The approved circle: a small symbol, «أذكار» (or «أذكار بعد») small, and the name large.
struct LockAdhkarCircleView: View {
    let moment: WaqarLockAdhkarMoment
    @Environment(\.waqarLockTextScale) private var k

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: moment.symbol)
                    .font(.system(size: 12 * k, weight: .semibold))
                Text(moment.lead)
                    .font(.system(size: 12 * k, weight: .bold))
                    .opacity(0.85)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(moment.name)
                    .font(.system(size: 21 * k, weight: .heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(moment.title)
        .accessibilityHint(tr("اضغط لتفتحها في وقار"))
    }
}

/// «بطاقة أول ذكر»: the section's title and how its first dhikr opens, cut with «…».
struct LockAdhkarCardView: View {
    let moment: WaqarLockAdhkarMoment
    let opener: String?
    @Environment(\.waqarLockTextScale) private var k

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Label(moment.title, systemImage: moment.symbol)
                .font(.system(size: 18 * k, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .widgetAccentable()
            Text(opener ?? (moment.section == nil ? tr("الصباح والمساء وبعد الصلاة") : tr("اضغط لتبدأها في وقار")))
                .environment(\.layoutDirection, opener == nil ? .waqar : .rightToLeft)
                .font(.system(size: 16 * k, weight: .medium))
                .lineLimit(2)
                .truncationMode(.tail)
                .opacity(opener == nil ? 0.75 : 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityHint(tr("اضغط لتفتحها في وقار"))
    }
}

struct LockAdhkarWidgetView: View {
    let entry: WaqarLockAdhkarEntry
    let kind: WaqarLockAdhkarKind

    var body: some View {
        let moment = entry.moment
        Group {
            switch kind {
            case .circle: LockAdhkarCircleView(moment: moment)
            case .card: LockAdhkarCardView(moment: moment, opener: moment.section.flatMap { entry.snapshot?.adhkarOpener($0) })
            }
        }
        .environment(\.waqarLockTextScale, WaqarLockWidgetTextSize.stored.scale)
        .environment(\.layoutDirection, .waqar)
        .environment(\.locale, WaqarArabic.locale)
        .widgetURL(moment.deepLink.url)
        // Transparent: the user's wallpaper shows through, as on every Lock Screen widget here.
        .containerBackground(for: .widget) { Color.clear }
    }
}

struct LockAdhkarCircleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WaqarLockAdhkarKind.circle.rawValue, provider: WaqarLockAdhkarProvider()) { entry in
            LockAdhkarWidgetView(entry: entry, kind: .circle)
        }
        .configurationDisplayName(tr("الأذكار — دائرة"))
        .description(tr("تتبدّل مع وقت الذكر: الصباح، بعد الصلاة، المساء، النوم. اضغط لتفتحها."))
        .supportedFamilies([.accessoryCircular])
    }
}

struct LockAdhkarCardWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WaqarLockAdhkarKind.card.rawValue, provider: WaqarLockAdhkarProvider()) { entry in
            LockAdhkarWidgetView(entry: entry, kind: .card)
        }
        .configurationDisplayName(tr("الأذكار — أول ذكر"))
        .description(tr("عنوان أذكار الوقت وبداية أول ذكر فيها. اضغط لتكملها."))
        .supportedFamilies([.accessoryRectangular])
    }
}

/// The control for the bottom of the Lock Screen (or Control Center). Its symbol follows the
/// section when the system last asked for it; the tap always decides afresh (`WaqarOpenAdhkarIntent`).
@available(iOS 18.0, *)
struct WaqarAdhkarControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: WaqarLockAdhkarKind.control, provider: Provider()) { moment in
            ControlWidgetButton(action: WaqarOpenAdhkarIntent()) {
                Label(moment.title, systemImage: moment.symbol)
            }
        }
        .displayName("الأذكار")
        .description("يتبدّل مع وقت الذكر ويفتح أذكار الوقت في وقار.")
    }

    struct Provider: ControlValueProvider {
        var previewValue: WaqarLockAdhkarMoment { WaqarLockAdhkarMoment(section: .evening) }

        func currentValue() async throws -> WaqarLockAdhkarMoment {
            WaqarLanguageStore.loadForWidgets()
            let snapshot = WaqarWidgetStorage.load(from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
            return WaqarLockAdhkar.moment(snapshot: snapshot, at: Date())
        }
    }
}

/// D272: «التسبيح» in Control Center, at the bottom of the Lock Screen or on the Action button.
@available(iOS 18.0, *)
struct WaqarTasbihControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: WaqarLockAdhkarKind.tasbihControl) {
            ControlWidgetButton(action: WaqarOpenTasbihIntent()) {
                Label("التسبيح", systemImage: "circle.hexagonpath.fill")
            }
        }
        .displayName("التسبيح")
        .description("اضغط وعدّ: سبحان الله وبحمده، مئة مرة.")
    }
}

#if DEBUG
#Preview("الأذكار — دائرة", as: .accessoryCircular) { LockAdhkarCircleWidget() } timeline: {
    WaqarLockAdhkarEntry(date: .now, snapshot: nil)
}
#Preview("الأذكار — أول ذكر", as: .accessoryRectangular) { LockAdhkarCardWidget() } timeline: {
    WaqarLockAdhkarEntry(date: .now, snapshot: nil)
}
#endif
