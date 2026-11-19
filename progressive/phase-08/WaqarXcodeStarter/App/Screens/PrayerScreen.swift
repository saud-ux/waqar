import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

// The «أُدّيت» prayer screen was removed (owner, 2026-11-19, D71): «مواقيت الصلاة» is now
// `PrayerTimesSettingsView`, today's times with the sunnah rawatib.

/// Why no times are shown, in plain Arabic (never invented times).
enum WaqarPrayerEmptyMessage {
    @MainActor
    static func text(for session: WaqarSession) -> String {
        if session.place == nil {
            if case .unavailable(let message) = session.placeStatus { return message }
            if session.placeStatus == .locating { return "جارٍ تحديد موقعك…" }
            return "حدّد موقعك أو اختر مدينتك لعرض المواقيت الفعلية."
        }
        if case .needsUserChoice = session.methodResolution {
            return "اختر طريقة الحساب المعتمدة في بلدك من إعدادات الصلاة."
        }
        if session.calculationUnavailable {
            return "لا تُحسب مواقيت موثوقة لهذا اليوم في موقعك (الشمس لا تشرق أو لا تغرب)."
        }
        return "لا توجد مواقيت محسوبة حاليًا."
    }
}
