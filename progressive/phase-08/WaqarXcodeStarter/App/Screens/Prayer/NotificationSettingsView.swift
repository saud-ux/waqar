import SwiftUI
import UIKit
import WaqarPrayerCore
import WaqarPresentationCore

/// Notification permission (read from iOS, never assumed), the ten approved categories, their timing,
/// fasting days for iftar, and the sound note. Copy itself is the protected approved wording.
struct NotificationSettingsView: View {
    @EnvironmentObject private var session: WaqarSession

    var body: some View {
        List {
            Section("إذن الإشعارات") { WaqarNotificationPermissionRow() }

            Section {
                ForEach(WaqarNoticeKind.allCases, id: \.rawValue) { kind in
                    Toggle(WaqarNoticeKind.label(kind), isOn: Binding(
                        get: { session.enabledNoticeKinds.contains(kind) },
                        set: { _ in session.toggleNotice(kind) }))
                        .tint(WaqarPalette.forest)
                        .accessibilityIdentifier("notice." + kind.rawValue)
                }
            } header: {
                Text("أنواع التذكير")
            } footer: {
                Text("بعد منح الإذن تُفعَّل ثلاثة: قبل الصلاة، والأذان، والإقامة (تصل الإقامة للصلوات التي حدّدت مواعيد إقامتها فقط). بقية الأنواع لا تُفعَّل إلا باختيارك. لا تُجدول إشعارات المواقيت قبل تحديد موقع موثوق.")
            }

            Section("التوقيت") {
                Stepper(value: optionBinding(\.minutesBeforeAdhan), in: 1...60) {
                    Text("قبل الصلاة بـ " + minutes(session.reminderOptions.minutesBeforeAdhan))
                }
                Stepper(value: optionBinding(\.minutesAfterAdhan), in: 1...90) {
                    Text("أذكار بعد الصلاة بعد الأذان بـ " + minutes(session.reminderOptions.minutesAfterAdhan))
                }
                clockSetting("وقت الورد اليومي", hour: \.dailyQuranHour, minute: \.dailyQuranMinute, id: "notice.time.dailyQuran")
                clockSetting("تذكير يوم الجمعة", hour: \.fridayHour, minute: \.fridayMinute, id: "notice.time.friday")
                NavigationLink { IqamaSettingsView() } label: { Text("مواعيد الإقامة") }
            }

            Section {
                ForEach(Array(session.fastingCandidateDays.enumerated()), id: \.element) { index, key in
                    let label: String = index == 0 ? "صائم اليوم" : "صائم غدًا"
                    Toggle(label, isOn: Binding(
                        get: { session.fastingDays.contains(key) },
                        set: { session.setFasting($0, onLocalDay: key) }))
                        .tint(WaqarPalette.forest)
                        .accessibilityIdentifier("fasting." + String(index))
                }
            } header: {
                Text("الإفطار")
            } footer: {
                Text("لا يفترض وقار أيام الصيام من التقويم. يصل تذكير الإفطار عند المغرب فقط في الأيام التي تختارها هنا مع تفعيل «الإفطار».")
            }

            Section("صوت التنبيه") {
                Text("يُستخدم صوت تنبيه النظام. صوتا الأذان المفضلان (ناصر القطامي، ياسر الدوسري) غير متاحين حتى توثيق حقوق التسجيلات، ولا يشغّل إشعار iOS أذانًا كاملًا. قد يتأخر وصول الإشعار قليلًا حسب حالة الجهاز.")
                    .font(.footnote)
                    .foregroundStyle(WaqarPalette.muted)
            }
        }
        .scrollContentBackground(.hidden)
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("الإشعارات")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func minutes(_ value: Int) -> String {
        WaqarArabic.count(value, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق", one: "دقيقة واحدة")
    }

    private func optionBinding(_ path: WritableKeyPath<WaqarReminderOptions, Int>) -> Binding<Int> {
        Binding(get: { session.reminderOptions[keyPath: path] },
                set: { value in
                    var options = session.reminderOptions
                    options[keyPath: path] = value
                    session.setReminderOptions(options)
                })
    }

    /// Off (unscheduled) until the user turns it on; the starting time shown is then editable.
    @ViewBuilder
    private func clockSetting(_ title: String, hour: WritableKeyPath<WaqarReminderOptions, Int?>,
                              minute: WritableKeyPath<WaqarReminderOptions, Int?>, id: String) -> some View {
        let options = session.reminderOptions
        Toggle(title, isOn: Binding(
            get: { options[keyPath: hour] != nil },
            set: { on in
                var updated = session.reminderOptions
                updated[keyPath: hour] = on ? 20 : nil
                updated[keyPath: minute] = on ? 0 : nil
                session.setReminderOptions(updated)
            }))
            .tint(WaqarPalette.forest)
            .accessibilityIdentifier(id)
        if let h = options[keyPath: hour], let m = options[keyPath: minute] {
            DatePicker("الوقت", selection: Binding(
                get: { clock(h, m) },
                set: { date in
                    var calendar = Calendar(identifier: .gregorian)
                    calendar.timeZone = session.currentTimeZone
                    let parts = calendar.dateComponents([.hour, .minute], from: date)
                    var updated = session.reminderOptions
                    updated[keyPath: hour] = parts.hour
                    updated[keyPath: minute] = parts.minute
                    session.setReminderOptions(updated)
                }), displayedComponents: .hourAndMinute)
                .environment(\.timeZone, session.currentTimeZone)
        }
    }

    private func clock(_ hour: Int, _ minute: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = session.currentTimeZone
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }
}

/// Real iOS permission state with the one action that makes sense for it.
struct WaqarNotificationPermissionRow: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(statusText)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WaqarPalette.ink)
                .accessibilityIdentifier("notifications.status")
            switch session.notificationAuthorization {
            case .notDetermined:
                Button { Task { await session.requestNotificationPermission() } } label: {
                    Text("طلب إذن الإشعارات").foregroundStyle(.white)
                }
                .buttonStyle(.borderedProminent)
                .tint(WaqarPalette.forest)
            case .denied:
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    Label("فتح إعدادات iOS", systemImage: "gear")
                }
                .accessibilityIdentifier("notifications.openSystemSettings")
            case .authorized, .provisional, .ephemeral:
                EmptyView()
            }
        }
    }

    private var statusText: String {
        switch session.notificationAuthorization {
        case .notDetermined: return "لم يُطلب الإذن بعد."
        case .denied: return "الإشعارات متوقفة لوقار من إعدادات iOS؛ لا تُجدول أي تذكيرات."
        case .authorized, .provisional, .ephemeral:
            return "مسموح · المجدول الآن: " + WaqarArabic.digits(session.scheduledNoticeCount)
        }
    }
}

extension WaqarNoticeKind {
    static func label(_ kind: WaqarNoticeKind) -> String {
        switch kind {
        case .adhan: return "الأذان"
        case .beforePrayer: return "قبل الصلاة"
        case .iqama: return "الإقامة"
        case .afterPrayer: return "أذكار بعد الصلاة"
        case .morningAdhkar: return "أذكار الصباح"
        case .eveningAdhkar: return "أذكار المساء"
        case .dailyQuran: return "الورد اليومي"
        case .lastThird: return "الثلث الأخير من الليل"
        case .friday: return "يوم الجمعة"
        case .iftar: return "الإفطار"
        }
    }
}
