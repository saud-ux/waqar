import ActivityKit
import Foundation
import UIKit
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords

/// The setting's key, outside the main actor so a view's `@AppStorage` can name it.
enum WaqarRamadanLockCountdown {
    static let key = "waqar.ramadan.lockCountdown"
}

/// Design 107 ٣ «الرقم الكبير» (owner, 2026-12-23): the Ramadan countdown outside the app, as a Live Activity on
/// the Lock Screen and in the Dynamic Island. While fasting it counts to Maghrib over a gold line from Fajr; at
/// Maghrib it says «حان وقت الإفطار» with the iftar supplication for about twenty minutes; then it counts to Fajr
/// over a blue line. The count and the line move by themselves; the app sends the next stretch with each
/// update, and the widget draws it once the content goes stale, so a phase change needs no app.
///
/// Started (or started again, for a fresh eight hours) when the app comes to the front during Ramadan, and
/// followed at every prayer time while the app runs. «عدّاد الإفطار على شاشة القفل» turns it off.
@MainActor
final class WaqarRamadanActivity {
    static let shared = WaqarRamadanActivity()

    /// «عدّاد الإفطار على شاشة القفل», on until the person turns it off.
    static let settingKey = WaqarRamadanLockCountdown.key
    static var isOn: Bool { UserDefaults.standard.object(forKey: settingKey) as? Bool ?? true }

    /// How long «حان وقت الإفطار» stays after the Maghrib adhan.
    static var iftarMoment: TimeInterval { WaqarLook.number(.iftarMinutes) * 60 }
    /// The system ends a Live Activity after eight hours; one older than this is started again when the app opens.
    private static let restartAfter: TimeInterval = 2 * 3600
    private static let systemLimit: TimeInterval = 8 * 3600
    private static let startedKey = "waqar.ramadan.activityStarted"

    private typealias Segment = WaqarRamadanActivityAttributes.Segment

    private var activity: Activity<WaqarRamadanActivityAttributes>?
    private var last: WaqarRamadanActivityAttributes.ContentState?
    /// The end of the stretch the person swiped away: it is not brought back before the next one.
    private var dismissedEnd: Date?

    private init() {
        // One left from before the app was closed is carried on rather than doubled.
        let running = Activity<WaqarRamadanActivityAttributes>.activities
        activity = running.first
        for extra in running.dropFirst() {
            Task { await extra.end(nil, dismissalPolicy: .immediate) }
        }
    }

    private var startedAt: Date? {
        get { UserDefaults.standard.object(forKey: Self.startedKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: Self.startedKey) }
    }

    // MARK: What it shows

    /// «5:56», the clock time without ص/م, as in the design.
    private static func clock(_ date: Date, _ zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = zone
        formatter.dateFormat = "h:mm"
        return WaqarArabic.digits(formatter.string(from: date))
    }

    /// «الإفطار 5:56 · اليوم 5 من رمضان»
    private static func line(_ name: String, _ time: Date, _ day: Int, _ zone: TimeZone) -> String {
        tr("{} · {}", name + " " + clock(time, zone), tr("اليوم {} من رمضان", WaqarArabic.digits(day)))
    }

    /// The stretch of the day now and the one after it, from the computed prayer times and `WaqarRamadan`'s
    /// phase and day. Nil outside Ramadan (a stretch belongs to the fast of its Fajr) or without times.
    static func state(now: Date, days: [WaqarPrayerDay], timeZone: TimeZone,
                      yesterday: () -> WaqarPrayerDay?, dua: () -> String?) -> WaqarRamadanActivityAttributes.ContentState? {
        guard let phase = WaqarRamadan.phase(now: now, days: days, timeZone: timeZone) else { return nil }
        let todayKey = WaqarPrayerDay.dayString(for: now, timeZone: timeZone)
        guard let index = days.firstIndex(where: { $0.localDay == todayKey }),
              let fajr = days[index].times[.fajr], let maghrib = days[index].times[.maghrib] else { return nil }
        let tomorrow = index + 1 < days.count ? days[index + 1] : nil

        func ramadanDay(_ date: Date) -> Int? { WaqarRamadan.day(now: date, timeZone: timeZone)?.day }
        func fast(_ fajr: Date, _ maghrib: Date) -> Segment? {
            guard let day = ramadanDay(fajr) else { return nil }
            return Segment(kind: Segment.fasting, start: fajr, end: maghrib, line: line(tr("الإفطار"), maghrib, day, timeZone))
        }
        func iftar(_ maghrib: Date, of fajr: Date) -> Segment? {
            guard ramadanDay(fajr) != nil else { return nil }
            return Segment(kind: Segment.iftar, start: maghrib, end: maghrib.addingTimeInterval(iftarMoment), line: "")
        }
        func night(_ maghrib: Date, _ fajr: Date) -> Segment? {
            guard let day = ramadanDay(fajr) else { return nil }
            return Segment(kind: Segment.night, start: maghrib, end: fajr, line: line(tr("الفجر"), fajr, day, timeZone))
        }

        let current: Segment?
        let following: Segment?
        switch phase.kind {
        case .suhoor:
            // The night began at yesterday's Maghrib (the stored days start today).
            current = night(yesterday()?.times[.maghrib] ?? maghrib.addingTimeInterval(-86_400), fajr)
            following = fast(fajr, maghrib)
        case .fasting:
            current = fast(fajr, maghrib)
            following = iftar(maghrib, of: fajr)
        case .afterIftar:
            if now < maghrib.addingTimeInterval(iftarMoment) {
                current = iftar(maghrib, of: fajr)
                following = night(maghrib, phase.target)
            } else {
                current = night(maghrib, phase.target)
                following = tomorrow?.times[.maghrib].flatMap { fast(phase.target, $0) }
            }
        }
        guard let current else { return nil }
        let needsDua = current.isIftar || following?.isIftar == true
        return WaqarRamadanActivityAttributes.ContentState(
            now: current, next: following,
            fastingLabel: tr("تبقى على الإفطار"), nightLabel: tr("تبقى على أذان الفجر"),
            iftarTitle: tr("حان وقت الإفطار"), iftarShort: tr("حان الإفطار"),
            dua: needsDua ? (dua() ?? "") : "")
    }

    // MARK: Following the day

    /// Called when the app comes to the front (`opened`), and whenever the day's times are published again
    /// (each prayer time while the app runs). Starts, updates, restarts or ends the activity.
    func follow(_ session: WaqarSession, opened: Bool = false) {
        // «رمضان» off on the panel takes the countdown with it (D267).
        guard Self.isOn, WaqarPanel.shared.config.allows(WaqarPanelSwitches.ramadan), ActivityAuthorizationInfo().areActivitiesEnabled else { return end() }
        // Still loading at launch: nothing is known yet, so nothing is ended either.
        guard !session.days.isEmpty else { return }
        let now = Date()
        guard let state = Self.state(now: now, days: session.days, timeZone: session.currentTimeZone,
                                     yesterday: { session.prayerDay(on: now.addingTimeInterval(-86_400)) },
                                     dua: { WaqarRamadan.iftarDua }) else { return end() }
        // At the end of this stretch the content goes stale and the widget draws `state.next`.
        let content = ActivityContent(state: state, staleDate: state.now.end)
        let isActive = UIApplication.shared.applicationState == .active

        if let held = activity {
            switch held.activityState {
            case .active, .stale:
                let old = startedAt.map { now.timeIntervalSince($0) > Self.restartAfter } ?? true
                if opened, old, isActive {
                    // A fresh eight hours: the old one goes, a new one starts with the same content.
                    activity = nil
                    Task { await held.end(nil, dismissalPolicy: .immediate) }
                    start(content, state, now)
                    return
                }
                guard last != state else { return }
                last = state
                Task { await held.update(content) }
                return
            case .dismissed:
                // Swiped away by the person. The system's own end after eight hours goes through `.ended` first.
                if let started = startedAt, now.timeIntervalSince(started) < Self.systemLimit {
                    dismissedEnd = last?.now.end
                }
                activity = nil
                last = nil
            default:
                activity = nil
                last = nil
            }
        }
        if let dismissedEnd, dismissedEnd == state.now.end { return }
        // A new one is started only with the app open, as the system asks.
        guard isActive else { return }
        start(content, state, now)
    }

    private func start(_ content: ActivityContent<WaqarRamadanActivityAttributes.ContentState>,
                       _ state: WaqarRamadanActivityAttributes.ContentState, _ now: Date) {
        do {
            activity = try Activity<WaqarRamadanActivityAttributes>.request(attributes: WaqarRamadanActivityAttributes(),
                                                                            content: content, pushType: nil)
            last = state
            startedAt = now
            dismissedEnd = nil
        } catch {
            activity = nil
        }
    }

    /// Off, outside Ramadan or without times: it goes at once.
    func end() {
        last = nil
        guard let ending = activity else { return }
        activity = nil
        Task { await ending.end(nil, dismissalPolicy: .immediate) }
    }
}
