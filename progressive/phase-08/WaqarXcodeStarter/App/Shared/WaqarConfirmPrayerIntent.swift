import AppIntents
import WidgetKit
import Foundation
import WaqarPresentationCore

/// iOS 17+ interactive widget action. This source is compiled in BOTH the Waqar app and its
/// WidgetKit extension (see project.yml), as recommended by Apple.
/// It writes to App Group before returning; the app later reconciles with the private store.
struct WaqarConfirmPrayerIntent: AppIntent {
    static var title: LocalizedStringResource = "تأكيد أداء الصلاة"
    static var description = IntentDescription("تأكيد الصلاة التي دخل وقتها فقط، دون افتراض أنك صليت تلقائيًا")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "الصلاة")
    var prayerName: String

    @Parameter(title: "اليوم المحلي")
    var localDay: String

    init() {}

    init(prayerName: String, localDay: String) {
        self.prayerName = prayerName
        self.localDay = localDay
    }

    func perform() async throws -> some IntentResult {
        let saved = WaqarWidgetPrayerActions.confirm(
            prayerName: prayerName,
            localDay: localDay,
            now: Date(),
            defaults: UserDefaults(suiteName: WaqarWidgetStorage.appGroup)
        )
        if !saved {
            throw WaqarConfirmationError.notAvailable
        }
        // Ask WidgetKit to refresh this new kind immediately; leave all 16 prior kinds alone.
        WidgetCenter.shared.reloadTimelines(ofKind: "waqar.widget.approvedPrayer")
        return .result()
    }
}

private enum WaqarConfirmationError: Error {
    case notAvailable
}
