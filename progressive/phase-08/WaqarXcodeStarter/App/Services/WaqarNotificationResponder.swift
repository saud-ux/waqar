import UserNotifications
import WaqarWords

/// Handles the buttons on WAQAR's notifications (owner, 2026-11-21, D110). Only the Friday reminder
/// has buttons: «شارك بطاقة الجمعة» opens the share page on the Friday card, and «افتح سورة الكهف»
/// opens the mushaf at al-Kahf. Tapping the notification itself still just opens the app.
///
/// D184: tapping «رد فريق وقار» opens «ملاحظاتي»; it also shows while the app is open, and the
/// notes are refreshed so the reply is already there. Other notifications stay as they were.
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
                                         title: tr("شارك بطاقة الجمعة"), options: [.foreground])
        let kahf = UNNotificationAction(identifier: WaqarNotificationIDs.openKahf,
                                        title: tr("افتح سورة الكهف"), options: [.foreground])
        center.setNotificationCategories([
            UNNotificationCategory(identifier: WaqarNotificationIDs.fridayCategory, actions: [share, kahf],
                                   intentIdentifiers: [], options: []),
        ])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let action = response.actionIdentifier
        let isName = response.notification.request.identifier == WaqarNameReminder.identifier
        let replyNote = WaqarFeedbackPush.reference(in: response.notification.request.content.userInfo)
        Task { @MainActor in
            if isName, action == UNNotificationDefaultActionIdentifier { self.router?.openName() } else { self.handle(action, replyNote: replyNote) }
            completionHandler()
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        guard WaqarFeedbackPush.reference(in: notification.request.content.userInfo) != nil else {
            completionHandler([])
            return
        }
        completionHandler([.banner, .list, .sound])
        Task { @MainActor in await WaqarMyFeedback.shared.refresh(force: true) }
    }

    private func handle(_ action: String, replyNote: UUID?) {
        guard let router else { return }
        if replyNote != nil, action == UNNotificationDefaultActionIdentifier {
            router.openMyFeedback()
            return
        }
        switch action {
        case WaqarNotificationIDs.shareFridayCard:
            // D243: with the share cards page turned off on the panel, the app just opens.
            if WaqarPanel.shared.config.allows(WaqarPanelSwitches.shareCards) { router.openShare(.friday) }
        case WaqarNotificationIDs.openKahf:
            if let route = kahfRoute?() { router.openQuran(route) }
        default:
            break
        }
    }
}
