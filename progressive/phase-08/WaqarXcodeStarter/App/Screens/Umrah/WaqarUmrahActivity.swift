import ActivityKit
import Foundation
import UIKit
import WaqarPresentationCore
import WaqarWords

/// D238: the Umrah on the Lock Screen and in the Dynamic Island, as one Live Activity. «المسار» («38»)
/// while the phone counts (the tawaf around the Kaaba, the sa'i between Safa and Marwa, with the question
/// when it is not sure), «الزر الكبير» («39») in «أعدّ بنفسي», and in the Dynamic Island only the short form
/// of «40»: the step's name and the round. It starts with a counted step (the app is open then), follows
/// every change, says what comes next once the seven are done, and ends with the next step.
@MainActor
final class WaqarUmrahActivity {
    static let shared = WaqarUmrahActivity()

    private var activity: Activity<WaqarUmrahActivityAttributes>?
    private var last: WaqarUmrahActivityAttributes.ContentState?
    private var lastAt = Date.distantPast

    private init() {
        // One left from before the app was closed is carried on rather than doubled.
        activity = Activity<WaqarUmrahActivityAttributes>.activities.first
    }

    /// The step the activity is about, or nil when it has nothing to show.
    private static func step(_ run: WaqarUmrahRun) -> WaqarUmrahProgress.Step? {
        let p = run.progress
        if p.finished { return nil }
        if p.isCounting { return p.step }
        if p.step == .prayer, p.tawafRounds == WaqarUmrahProgress.rounds, !p.toSafa { return .tawaf }
        if p.step == .trim, p.saiRounds == WaqarUmrahProgress.rounds { return .sai }
        return nil
    }

    private static func left(_ rounds: Int) -> String {
        switch rounds {
        case 1: return tr("باقي شوط واحد")
        case 2: return tr("باقي شوطين")
        default: return tr("باقي {} أشواط", WaqarArabic.digits(rounds))
        }
    }

    static func state(_ run: WaqarUmrahRun) -> WaqarUmrahActivityAttributes.ContentState? {
        guard let step = step(run) else { return nil }
        let p = run.progress
        let tawaf = step == .tawaf
        let done = p.step != step || p.roundsComplete || run.counter?.done == true
        let saved = tawaf ? p.tawafRounds : p.saiRounds
        let counted = min(max(run.counter?.count ?? saved, 0), WaqarUmrahProgress.rounds)
        let mode = WaqarUmrahWords.modeTitle(p.mode)
        let next = tawaf ? tr("بعدها ركعتان خلف المقام") : tr("باقي الحلق أو التقصير")
        let walked = done ? 1 : min(max(run.counter?.progress ?? 0, 0), 1)
        let headline: String
        if done {
            headline = tawaf ? tr("اكتمل الطواف") : tr("اكتمل السعي")
        } else if tawaf {
            headline = tr("حول الكعبة")
        } else {
            headline = counted % 2 == 0 ? tr("إلى المروة") : tr("إلى الصفا")
        }
        let round = done ? WaqarUmrahProgress.rounds : min(counted + 1, WaqarUmrahProgress.rounds)
        let roundLine = tr("الشوط {} من 7", WaqarArabic.digits(round))
        return WaqarUmrahActivityAttributes.ContentState(
            step: step.rawValue, round: round, counted: counted, done: done,
            asking: !done && run.asking, manual: p.mode == .manual,
            walked: (walked * 50).rounded() / 50, toMarwa: counted % 2 == 0,
            title: step.shortName, headline: headline,
            line: done ? next : (tawaf ? mode : tr("{} · {}", roundLine, mode)),
            question: done ? "" : tr("خلصت الشوط {}؟", WaqarArabic.digits(counted + 1)),
            questionHeader: p.mode == .confirm ? tr("أكّد الشوط") : tr("ما تأكدنا من هالشوط"),
            left: left(WaqarUmrahProgress.rounds - counted))
    }

    /// Called after every change of the Umrah (twice a second while a step is walked).
    func follow(_ run: WaqarUmrahRun) {
        guard let state = Self.state(run) else { return end() }
        if let last, last == state { return }
        // The walked part alone moves all the time: it is sent at most every five seconds.
        if let last, Date().timeIntervalSince(lastAt) < 5 {
            var same = last
            same.walked = state.walked
            if same == state { return }
        }
        let content = ActivityContent(state: state, staleDate: nil)
        if let activity, activity.activityState == .active || activity.activityState == .stale {
            last = state
            lastAt = Date()
            Task { await activity.update(content) }
            return
        }
        // A new one is started only with the app open, as the system asks; a dismissed one is not forced back.
        guard UIApplication.shared.applicationState == .active, ActivityAuthorizationInfo().areActivitiesEnabled,
              activity == nil else { return }
        do {
            activity = try Activity<WaqarUmrahActivityAttributes>.request(attributes: WaqarUmrahActivityAttributes(),
                                                                          content: content, pushType: nil)
            last = state
            lastAt = Date()
        } catch {
            activity = nil
        }
    }

    private func end() {
        last = nil
        guard let ending = activity else { return }
        activity = nil
        Task { await ending.end(nil, dismissalPolicy: .immediate) }
    }
}
