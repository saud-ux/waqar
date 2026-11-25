import UserNotifications

/// Handles the buttons on WAQAR's notifications (owner, 2026-11-21, D110). Only the Friday reminder
/// has buttons: «شارك بطاقة الجمعة» opens the share page on the Friday card, and «افتح سورة الكهف»
/// opens the mushaf at al-Kahf. Tapping the notification itself still just opens the app.
@MainActor
final class WaqarNotificationResponder: NSObject, UNUserNotificationCenterDelegate {
    static let shared = WaqarNotificationResponder()

    private weak var router: WaqarRouter?
    private var kahfRoute: (() -> QuranRoute?)?

    func install(router: WaqarRouter, kahfRoute: @escaping () -> QuranRoute?) {
        self.router = router
        self.kahfRoute = kahfRoute
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let share = UNNotificationAction(identifier: WaqarNotificationIDs.shareFridayCard,
                                         title: "شارك بطاقة الجمعة", options: [.foreground])
        let kahf = UNNotificationAction(identifier: WaqarNotificationIDs.openKahf,
                                        title: "افتح سورة الكهف", options: [.foreground])
        center.setNotificationCategories([
            UNNotificationCategory(identifier: WaqarNotificationIDs.fridayCategory, actions: [share, kahf],
                                   intentIdentifiers: [], options: []),
        ])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let action = response.actionIdentifier
        Task { @MainActor in
            self.handle(action)
            completionHandler()
        }
    }

    private func handle(_ action: String) {
        guard let router else { return }
        switch action {
        case WaqarNotificationIDs.shareFridayCard:
            router.openShare(.friday)
        case WaqarNotificationIDs.openKahf:
            if let route = kahfRoute?() { router.openQuran(route) }
        default:
            break
        }
    }
}
