import Foundation
import WaqarPrayerCore

extension WaqarReminderOptions {
    /// D243: the options with the control panel's defaults (`reminders`) wherever the person never chose. Only
    /// what is planned and shown uses this; what is saved stays the person's own, so a later panel change still
    /// reaches whoever never changed it.
    func withPanelDefaults(_ panel: WaqarPanelReminders) -> WaqarReminderOptions {
        var options = self
        // 10 is the app's own default; each prayer the person set keeps its own (minutesBeforeByPrayer).
        if minutesBeforeAdhan == 10 { options.minutesBeforeAdhan = panel.defaultMinutes(.beforePrayer, in: 1...60, else: 10) }
        if minutesAfterAdhan == 10 { options.minutesAfterAdhan = panel.defaultMinutes(.afterPrayer, in: 1...90, else: 10) }
        if dailyQuranHour == nil, let time = panel.times[.dailyQuran] {
            options.dailyQuranHour = time.hour
            options.dailyQuranMinute = time.minute
        }
        if fridayHour == nil, let time = panel.times[.friday] {
            options.fridayHour = time.hour
            options.fridayMinute = time.minute
        }
        if morningAdhkarMinutesAfterFajr == nil { options.morningAdhkarMinutesAfterFajr = panel.minutes[.morningAdhkar] }
        if eveningAdhkarMinutesAfterAsr == nil { options.eveningAdhkarMinutesAfterAsr = panel.minutes[.eveningAdhkar] }
        if lastThirdMinutesAfterStart == nil { options.lastThirdMinutesAfterStart = panel.minutes[.lastThird] }
        return options
    }

    /// D243: what the reminder pages show and plan now.
    @MainActor var shown: WaqarReminderOptions { withPanelDefaults(WaqarPanelReminders.current) }
}
