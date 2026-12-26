import ActivityKit
import AppIntents
import Foundation
import WidgetKit
import WaqarPresentationCore

// D238 (2026-12-22): the actions of the new widgets and of the Umrah Live Activity. This source is
// compiled in BOTH the Waqar app and its WidgetKit extension (see project.yml), like the prayer
// confirmation intent.

/// Kinds of the D238 widgets. NEW kinds: never rename them or any earlier one.
enum WaqarD238Kind {
    static let prayerList = "waqar.widget.prayerList"
    static let adhkarCounter = "waqar.widget.adhkarCounter"
    static let listening = "waqar.widget.listening"
}

/// What the app hands the intents that must run in its own process (the recitation player, the Umrah
/// counter). Set by the app as it launches (`WaqarAppDelegate`); in the widget extension it stays nil,
/// and the system runs these intents in the app, never there.
enum WaqarWidgetCommands {
    @MainActor static var listening: (@MainActor (String) async -> Void)?
    @MainActor static var umrah: (@MainActor (String) -> Void)?

    @MainActor static func listen(_ command: String) async {
        await listening?(command)
    }

    @MainActor static func answerUmrah(_ answer: String) {
        umrah?(answer)
    }
}

/// «29» and «32»: the big button counts one (step 0), the arrows move to the dhikr before or after
/// (-1, 1). The widget's own count is saved in the App Group; the app's adhkar pages are not touched.
struct WaqarAdhkarCountIntent: AppIntent {
    static var title: LocalizedStringResource = "عدّ الذكر"
    static var description = IntentDescription("يعدّ الذكر في ويدجت الأذكار دون فتح وقار.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "الخطوة")
    var step: Int

    init() {}

    init(step: Int) {
        self.step = step
    }

    func perform() async throws -> some IntentResult {
        let defaults = UserDefaults(suiteName: WaqarWidgetStorage.appGroup)
        let snapshot = WaqarWidgetStorage.load(from: defaults)
        let moment = WaqarWidgetAdhkarCount.section(at: Date(), snapshot: snapshot)
        if let list = snapshot?.countedAdhkar(moment.section) {
            let count = WaqarWidgetAdhkarCount.current(stored: WaqarWidgetAdhkarCount.load(from: defaults),
                                                       period: moment.period, list: list)
            let next = step == 0 ? count.counted() : count.moved(step, counts: list.items.map(\.count))
            WaqarWidgetAdhkarCount.save(next, to: defaults)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: WaqarD238Kind.adhkarCounter)
        return .result()
    }
}

/// «34» and «36»: play or pause («toggle»), another reciter («reciter:<key>») or a favourite surah
/// («surah:<number>»). An audio intent runs in the app, which plays in the background (D28 grants only).
struct WaqarListeningIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "الاستماع في وقار"
    static var description = IntentDescription("يشغّل التلاوة أو يوقفها، أو يغيّر القارئ والسورة من الويدجت.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "الأمر")
    var command: String

    init() {}

    init(command: String) {
        self.command = command
    }

    func perform() async throws -> some IntentResult {
        await WaqarWidgetCommands.listen(command)
        return .result()
    }
}

/// The Umrah Live Activity's buttons: «نعم، أنهيته» (yes), «لا» (no) and «أنهيت شوطًا» (plus). Like Android,
/// the phone is unlocked first, so a pocket cannot answer or count.
struct WaqarUmrahAnswerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "عمرتي"
    static var description = IntentDescription("يجيب عن سؤال الشوط أو يعدّ شوطًا من شاشة القفل.")
    static var openAppWhenRun: Bool = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "الجواب")
    var answer: String

    init() {}

    init(answer: String) {
        self.answer = answer
    }

    func perform() async throws -> some IntentResult {
        await WaqarWidgetCommands.answerUmrah(answer)
        return .result()
    }
}

/// D238 «38» (المسار) and «39» (الزر الكبير) on the Lock Screen, and «40»'s short form in the Dynamic
/// Island. The words come ready from the app (`WaqarUmrahWords`), so both sides say the same.
struct WaqarUmrahActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// `WaqarUmrahProgress.Step.rawValue`: 1 the tawaf, 3 the sa'i.
        var step: Int
        /// The round being walked, 1…7 (7 when done).
        var round: Int
        /// Rounds confirmed so far.
        var counted: Int
        var done: Bool
        var asking: Bool
        /// «أعدّ بنفسي»: the big button instead of the map.
        var manual: Bool
        /// How far the round being walked has come, 0…1 (approximate, for the map only).
        var walked: Double
        var toMarwa: Bool
        /// «الطواف» or «السعي».
        var title: String
        /// «حول الكعبة», «إلى المروة», «اكتمل الطواف»…
        var headline: String
        /// «الشوط 3 من 7 · يعدّ لحاله», or what comes next once done.
        var line: String
        /// «خلصت الشوط 4؟» while asking.
        var question: String
        /// «لم نتأكد من هذا الشوط» or «أكّد الشوط».
        var questionHeader: String
        /// «باقي 4 أشواط» for the big button.
        var left: String

        static let tawaf = 1
        static let sai = 3
    }
}
