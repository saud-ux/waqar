import AppIntents
import Foundation
import WaqarPresentationCore

/// D185: the Lock Screen control «الأذكار» (and a Shortcuts action). It decides the section when it
/// runs, from the prayer times the app last stored, so a tap opens the adhkar of this moment even if
/// the control's symbol has not refreshed yet. Compiled in BOTH the app and the widget extension
/// (see project.yml), like the prayer confirmation intent.
@available(iOS 18.0, *)
struct WaqarOpenAdhkarIntent: AppIntent {
    static var title: LocalizedStringResource = "أذكار الوقت"
    static var description = IntentDescription("يفتح أذكار الصباح أو المساء أو بعد الصلاة أو النوم بحسب الوقت في وقار.")

    init() {}

    func perform() async throws -> some IntentResult & OpensIntent {
        let snapshot = WaqarWidgetStorage.load(from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
        let moment = WaqarLockAdhkar.moment(snapshot: snapshot, at: Date())
        return .result(opensIntent: OpenURLIntent(moment.deepLink.url))
    }
}

/// D272: the control «التسبيح» (and a Shortcuts action) opens the quick counter.
@available(iOS 18.0, *)
struct WaqarOpenTasbihIntent: AppIntent {
    static var title: LocalizedStringResource = "التسبيح"
    static var description = IntentDescription("يفتح عدّاد «سبحان الله وبحمده» في وقار.")

    init() {}

    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(WaqarDeepLink.tasbih.url))
    }
}
