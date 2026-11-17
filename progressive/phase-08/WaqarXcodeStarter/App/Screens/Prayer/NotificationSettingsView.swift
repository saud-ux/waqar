import SwiftUI
import UIKit
import WaqarPrayerCore
import WaqarPresentationCore

/// Notifications, option «١ — يومك بالتنبيهات» of docs/design-proposals/2026-11-10-notifications/
/// (owner, 2026-11-10, D50): the kinds as a timeline, each with its switch and, where known, its
/// next time; the minutes stepper and the iqama link sit under their own switches.
/// Refined owner-approved notification screen: actual iOS permission, actual scheduling
/// controls, no invented full-adhan player and no hidden auto-enabled categories.
/// The source-approved notification messages and category defaults remain unchanged.
struct NotificationSettingsView: View {
    @EnvironmentObject private var session: WaqarSession

    private let primaryKinds: [WaqarNoticeKind] = [.adhan, .beforePrayer, .iqama]
    private var otherKinds: [WaqarNoticeKind] {
        WaqarNoticeKind.allCases.filter {
            $0 != .afterPrayer && !primaryKinds.contains($0)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("إذن الإشعارات")
                        .font(.headline)
                        .foregroundStyle(WaqarPalette.ink)
                    WaqarNotificationPermissionRow()
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WaqarHorizonPalette.soft, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text("ما يصلك")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(WaqarPalette.ink)
                    Text("كل نوع بموعده القادم إن عُرف. أوقف أي نوع من مفتاحه.")
                        .font(.footnote)
                        .foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 4)

                timeline
                    .tint(WaqarPalette.forest)

                VStack(alignment: .leading, spacing: 10) {
                    clockSetting("وقت الورد اليومي", hour: \.dailyQuranHour,
                                 minute: \.dailyQuranMinute, id: "notice.time.dailyQuran")
                    Divider()
                    clockSetting("تذكير يوم الجمعة", hour: \.fridayHour,
                                 minute: \.fridayMinute, id: "notice.time.friday")
                }
                .tint(WaqarPalette.forest)
                .padding(16)
                .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 20))

                Text("الإفطار")
                    .font(.headline)
                    .foregroundStyle(WaqarPalette.ink)

                VStack(spacing: 10) {
                    ForEach(Array(session.fastingCandidateDays.enumerated()), id: \.element) { index, key in
                        let label = index == 0 ? "صائم اليوم" : "صائم غدًا"
                        Toggle(label, isOn: Binding(
                            get: { session.fastingDays.contains(key) },
                            set: { session.setFasting($0, onLocalDay: key) }))
                            .tint(WaqarPalette.forest)
                            .accessibilityIdentifier("fasting." + String(index))
                    }
                }
                .padding(16)
                .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 20))

                Text("معلومات مهمة")
                    .font(.headline)
                    .foregroundStyle(WaqarPalette.ink)

                WaqarSurface {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("آلية الإشعارات", systemImage: "bell.badge")
                            .font(.subheadline.weight(.semibold))
                        Text("بعد منح الإذن تُفعَّل ثلاثة: قبل الصلاة، والأذان، والإقامة (تصل الإقامة للصلوات التي حدّدت مواعيد إقامتها فقط). بقية الأنواع لا تُفعَّل إلا باختيارك. لا تُجدول إشعارات المواقيت قبل تحديد موقع موثوق.")
                        Divider()
                        Text("لا يفترض وقار أيام الصيام من التقويم. يصل تذكير الإفطار عند المغرب فقط في الأيام التي تختارها هنا مع تفعيل «الإفطار».")
                        Divider()
                        Label("صوت إشعار الأذان", systemImage: "speaker.wave.2")
                            .font(.subheadline.weight(.semibold))
                        Text("يُشغَّل مع إشعار الأذان مقطع من أول الأذان بالصوت الذي تختاره من «صوت الأذان» في إعدادات الصلاة، وبقية الإشعارات بصوت تنبيه النظام. لا يسمح iOS بصوت إشعار أطول من 30 ثانية، فلا يُشغَّل الأذان كاملًا. لا يُسمع الصوت إذا كان الجوال على الصامت أو في وضع تركيز، وقد يتأخر وصول الإشعار قليلًا حسب حالة الجهاز.")
                        Divider()
                        NavigationLink {
                            PrayerFocusGuideView()
                        } label: {
                            Label("الهدوء أثناء الصلاة — إرشادات التركيز في iOS",
                                  systemImage: "moon.stars")
                                .font(.subheadline.weight(.semibold))
                        }
                        .accessibilityIdentifier("notice.focusGuide")
                    }
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .padding(.bottom, 12)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("التنبيهات")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Timeline (option «١ — يومك بالتنبيهات», owner 2026-11-10, D50)

    /// Every kind once: those with a known next time first, in time order, then the others.
    private var timeline: some View {
        let now = Date()
        let kinds = primaryKinds + otherKinds
        var timed: [(kind: WaqarNoticeKind, time: Date)] = []
        for kind in kinds {
            if let time = nextTime(kind, now: now) { timed.append((kind: kind, time: time)) }
        }
        timed.sort { $0.time < $1.time }
        let untimed = kinds.filter { kind in !timed.contains { $0.kind == kind } }
        return VStack(spacing: 10) {
            ForEach(timed, id: \.kind.rawValue) { item in
                timelineRow(item.kind, time: item.time)
            }
            ForEach(untimed, id: \.rawValue) { kind in
                timelineRow(kind, time: nil)
            }
        }
        // The line of the day behind the icons.
        .background(alignment: .leading) {
            Capsule()
                .fill(WaqarHorizonPalette.track)
                .frame(width: 2)
                .padding(.vertical, 24)
                .padding(.leading, 77)
                .accessibilityHidden(true)
        }
    }

    /// The next time this kind fires, only where the screen can know it without guessing: the
    /// prayer-linked kinds follow the next prayer; iftar follows today's Maghrib.
    private func nextTime(_ kind: WaqarNoticeKind, now: Date) -> Date? {
        let zone = session.currentTimeZone
        switch kind {
        case .adhan:
            return WaqarPrayerTimeline.next(in: session.days, now: now)?.time
        case .beforePrayer:
            guard let next = WaqarPrayerTimeline.next(in: session.days, now: now) else { return nil }
            let time = next.time.addingTimeInterval(-Double(session.reminderOptions.minutesBeforeAdhan) * 60)
            return time > now ? time : nil
        case .iqama:
            guard let next = WaqarPrayerTimeline.next(in: session.days, now: now) else { return nil }
            return session.iqamaRules[next.prayer]?.time(adhan: next.time, timeZone: zone)
        case .iftar:
            guard let maghrib = session.today?.times[.maghrib], maghrib > now else { return nil }
            return maghrib
        default:
            return nil
        }
    }

    private func timelineRow(_ kind: WaqarNoticeKind, time: Date?) -> some View {
        let on = session.enabledNoticeKinds.contains(kind)
        let colors = noticeColors(kind)
        return HStack(alignment: .top, spacing: 10) {
            Group {
                if let time {
                    Text(Self.shortClock(time, timeZone: session.currentTimeZone))
                        .font(WaqarBrandFont.time(size: 15, relativeTo: .subheadline, weight: .medium,
                                                  fallback: .subheadline.monospacedDigit().weight(.semibold)))
                        .foregroundStyle(on ? WaqarPalette.ink : WaqarPalette.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityLabel(WaqarDates.time(time, timeZone: session.currentTimeZone))
                } else {
                    Color.clear.accessibilityHidden(true)
                }
            }
            .frame(width: 50, height: 34, alignment: .trailing)
            .padding(.top, 8)

            Image(systemName: noticeSymbol(kind))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: 34, height: 34)
                .background(on ? AnyShapeStyle(LinearGradient(colors: [Color(hex: colors.top), Color(hex: colors.bottom)],
                                                              startPoint: .topLeading, endPoint: .bottomTrailing))
                               : AnyShapeStyle(WaqarPalette.muted.opacity(0.45)),
                            in: Circle())
                .overlay(Circle().stroke(WaqarPalette.ivory, lineWidth: 3))
                .padding(.top, 8)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: Binding(
                    get: { session.enabledNoticeKinds.contains(kind) },
                    set: { _ in session.toggleNotice(kind) }
                )) {
                    Text(WaqarNoticeKind.label(kind))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(on ? WaqarPalette.ink : WaqarPalette.muted)
                }
                .accessibilityIdentifier("notice." + kind.rawValue)

                if kind == .beforePrayer {
                    Stepper(value: optionBinding(\.minutesBeforeAdhan), in: 1...60) {
                        Text("قبل الأذان بـ " + minutes(session.reminderOptions.minutesBeforeAdhan))
                            .font(.caption)
                            .foregroundStyle(WaqarPalette.muted)
                    }
                    .accessibilityIdentifier("notice.minutesBefore")
                }
                if kind == .iqama {
                    NavigationLink {
                        IqamaSettingsView()
                    } label: {
                        HStack(spacing: 4) {
                            Text("تحديد مواعيد الإقامة")
                            Image(systemName: "chevron.left").accessibilityHidden(true)
                        }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color(hex: 0x27727A))
                            .frame(minHeight: 30)
                    }
                    .accessibilityIdentifier("notice.iqamaSettings")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: WaqarHorizonPalette.shadow.opacity(0.07), radius: 8, y: 4)
        }
    }

    private func noticeColors(_ kind: WaqarNoticeKind) -> (top: UInt32, bottom: UInt32) {
        switch kind {
        case .adhan: return (0x3F8A63, 0x1F4A35)
        case .beforePrayer, .morningAdhkar: return (0xD6A954, 0xA5742C)
        case .iqama: return (0x58B0AC, 0x27727A)
        case .afterPrayer: return (0xC39A72, 0x87592F)
        case .eveningAdhkar, .lastThird: return (0x5B5FA3, 0x2D2F66)
        case .dailyQuran: return (0x3F8A63, 0x1F4A35)
        case .friday, .iftar: return (0xE0858A, 0xB04E63)
        }
    }

    /// «4:42» without the day-period marker; VoiceOver reads the full time.
    private static func shortClock(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = timeZone
        formatter.dateFormat = "h:mm"
        return formatter.string(from: date)
    }

    private func noticeSymbol(_ kind: WaqarNoticeKind) -> String {
        switch kind {
        case .adhan: return "bell"
        case .beforePrayer: return "clock.badge"
        case .iqama: return "building.columns"
        case .afterPrayer: return "checkmark.circle"
        case .morningAdhkar: return "sun.max"
        case .eveningAdhkar: return "moon.stars"
        case .dailyQuran: return "book.closed"
        case .lastThird: return "moon"
        case .friday: return "calendar"
        case .iftar: return "sunset"
        }
    }

    private func minutes(_ value: Int) -> String {
        WaqarArabic.count(value, singular: "دقيقة", dual: "دقيقتين",
                          plural: "دقائق", one: "دقيقة واحدة")
    }

    private func optionBinding(_ path: WritableKeyPath<WaqarReminderOptions, Int>) -> Binding<Int> {
        Binding(
            get: { session.reminderOptions[keyPath: path] },
            set: { value in
                var options = session.reminderOptions
                options[keyPath: path] = value
                session.setReminderOptions(options)
            })
    }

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
