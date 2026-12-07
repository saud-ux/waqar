import SwiftUI
import UIKit
import WaqarPrayerCore
import WaqarPresentationCore

/// «التنبيهات» as a quiet Lock Screen (owner, 2026-11-26, D128; the
/// [prototype](https://claude.ai/artifact/EQWhqtdQqsBBHfcrHgNo99)): the date, the next notice's time as
/// the clock, that one notice as WAQAR's notification, and nine plain tiles, one per kind. A tile is
/// white with a gold icon when on and faint when off; a tap turns it on or off, a long press opens
/// its settings. The clock and the notice come from the same planner that schedules them, so they
/// change the moment a tile does. «⋯» turns every kind on or off and switches the background.
struct NotificationSettingsView: View {
    @EnvironmentObject private var session: WaqarSession
    @AppStorage(WaqarSettingsSky.nightKey) private var night = true
    @State private var editing: EditedKind?
    @State private var openIqama = false
    @State private var openSound = false

    /// The nine kinds, three rows: the prayer, adhkar and Quran, the night and the days.
    private let kinds: [WaqarNoticeKind] = [.beforePrayer, .adhan, .iqama,
                                            .morningAdhkar, .eveningAdhkar, .dailyQuran,
                                            .lastThird, .friday, .iftar]
    private var ink: Color { WaqarSettingsSky.ink(night: night) }
    private var gold: Color { WaqarSettingsSky.gold(night: night) }
    private var zone: TimeZone { session.currentTimeZone }

    private var notificationsAllowed: Bool {
        switch session.notificationAuthorization {
        case .authorized, .provisional, .ephemeral: return true
        default: return false
        }
    }

    var body: some View {
        let next = session.plannedNotices().first
        return VStack(spacing: 6) {
            // D124: only while permission is not asked yet or turned off, where it offers the fix.
            if !notificationsAllowed {
                WaqarNotificationPermissionRow()
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.opacity(0.75), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .environment(\.colorScheme, .light)
            }
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.subheadline.weight(.semibold))
                .opacity(0.75)
                .padding(.top, 8)
            Text(next.map { WaqarDates.time($0.date, timeZone: zone) } ?? "--:--")
                .font(WaqarBrandFont.time(size: 80, relativeTo: .largeTitle, weight: .bold,
                                          fallback: .system(size: 80, weight: .semibold)))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .environment(\.layoutDirection, .leftToRight)
                .contentTransition(.numericText())
                .accessibilityLabel(next == nil ? "لا تنبيهات قادمة" : "التنبيه الجاي")
                .accessibilityIdentifier("notifications.next")
            if let next {
                notice(next).padding(.top, 14)
            } else {
                Text("ما فيه تنبيهات قادمة").font(.footnote).opacity(0.6).padding(.top, 14)
            }
            Spacer(minLength: 16)
            // D200 (owner, 2026-12-08): the hint sits above the tiles, not below them.
            Text("اضغط مطوّلاً للإعداد")
                .font(.caption2)
                .opacity(0.5)
                .padding(.bottom, 8)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 3), spacing: 9) {
                ForEach(kinds, id: \.self) { tile($0) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(ink)
        .background(WaqarSettingsSky.gradient(night: night).ignoresSafeArea())
        .animation(.easeInOut(duration: 0.25), value: session.enabledNoticeKinds)
        .animation(.easeInOut(duration: 0.4), value: night)
        .navigationTitle("التنبيهات")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { moreMenu } }
        .sheet(item: $editing) { edited in
            NoticeKindSettings(kind: edited.kind,
                               openIqama: { push { openIqama = true } },
                               openSound: { push { openSound = true } })
                .environmentObject(session)
                .presentationDetents([.medium])
                .environment(\.layoutDirection, .rightToLeft)
        }
        .navigationDestination(isPresented: $openIqama) { IqamaSettingsView() }
        .navigationDestination(isPresented: $openSound) { PrayerSoundInfoView() }
    }

    /// Closes the settings sheet, then pushes the page once the sheet is gone.
    private func push(_ open: @escaping () -> Void) {
        editing = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: open)
    }

    /// The next notice as WAQAR's notification, with the app's icon (D86).
    private func notice(_ item: WaqarPlannedNotice) -> some View {
        HStack(spacing: 10) {
            WaqarAppIconImage(size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text("وقار").font(.caption).foregroundStyle(Color(hex: 0x6B6B6B))
                Text(item.title).font(.subheadline.weight(.bold)).lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(WaqarDates.time(item.date, timeZone: zone))
                .font(.caption)
                .foregroundStyle(Color(hex: 0x6B6B6B))
                .frame(maxHeight: .infinity, alignment: .top)
        }
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(Color(hex: 0x111111))
        .padding(12)
        .background(Color.white.opacity(night ? 0.9 : 0.94), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(night ? 0.28 : 0.08), radius: 14, y: 6)
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("notifications.nextNotice")
    }

    private func tile(_ kind: WaqarNoticeKind) -> some View {
        let on = session.enabledNoticeKinds.contains(kind)
        return VStack(spacing: 6) {
            Image(systemName: WaqarNoticeKind.symbol(kind))
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(on ? gold : ink.opacity(0.5))
            Text(WaqarNoticeKind.shortLabel(kind))
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .opacity(on ? 1 : 0.6)
        }
        .frame(maxWidth: .infinity, minHeight: 74)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(on ? (night ? Color(hex: 0xF1EBDD).opacity(0.14) : Color(hex: 0xFFFDF8)) : Color.clear)
                .shadow(color: .black.opacity(on && !night ? 0.07 : 0), radius: 8, y: 2)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(on ? Color.clear : ink.opacity(0.22), lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        // A tap toggles; a long press opens the settings instead (never both).
        .onTapGesture { toggle(kind) }
        .onLongPressGesture(minimumDuration: 0.45) { openSettings(kind) }
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { toggle(kind) }
        .accessibilityLabel(WaqarNoticeKind.label(kind))
        .accessibilityValue(on ? "يعمل" : "متوقف")
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityHint("اضغط للتشغيل أو الإيقاف")
        .accessibilityAction(named: "الإعداد") { openSettings(kind) }
        .accessibilityIdentifier("notice." + kind.rawValue)
    }

    /// D201 (owner, 2026-12-08): a long press on «الأذان» opens the «صوت الأذان» page itself (the
    /// same page as in «المزيد»), and D202 one on «الإقامة» opens the iqama page itself; every other
    /// kind opens its settings sheet.
    private func openSettings(_ kind: WaqarNoticeKind) {
        switch kind {
        case .adhan: openSound = true
        case .iqama: openIqama = true
        default: editing = EditedKind(kind: kind)
        }
    }

    /// Turning on the daily wird or Friday reminder with no time yet gives it the times shown in
    /// the approved screen (8:00 and 11:00), since those kinds send nothing without a time.
    private func toggle(_ kind: WaqarNoticeKind) {
        let turningOn = !session.enabledNoticeKinds.contains(kind)
        if turningOn {
            var options = session.reminderOptions
            if kind == .dailyQuran, options.dailyQuranHour == nil { options.dailyQuranHour = 8; options.dailyQuranMinute = 0 }
            if kind == .friday, options.fridayHour == nil { options.fridayHour = 11; options.fridayMinute = 0 }
            if options != session.reminderOptions { session.setReminderOptions(options) }
        }
        session.toggleNotice(kind)
    }

    private var moreMenu: some View {
        Menu {
            Button {
                for kind in kinds where !session.enabledNoticeKinds.contains(kind) { toggle(kind) }
            } label: { Label("شغّل كل التنبيهات", systemImage: "bell") }
            Button {
                for kind in kinds where session.enabledNoticeKinds.contains(kind) { session.toggleNotice(kind) }
            } label: { Label("طفّ كل التنبيهات", systemImage: "bell.slash") }
            Button { night.toggle() } label: {
                Label(night ? "خلفية فاتحة" : "خلفية داكنة", systemImage: night ? "sun.max" : "moon")
            }
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel("خيارات التنبيهات")
        .accessibilityIdentifier("notifications.more")
    }
}

/// The kind whose settings sheet is open.
private struct EditedKind: Identifiable {
    let kind: WaqarNoticeKind
    var id: String { kind.rawValue }
}

/// A kind's settings, from a long press on its tile: its switch, and what that kind needs.
private struct NoticeKindSettings: View {
    @EnvironmentObject private var session: WaqarSession
    let kind: WaqarNoticeKind
    let openIqama: () -> Void
    let openSound: () -> Void

    private var zone: TimeZone { session.currentTimeZone }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("التنبيه", isOn: Binding(
                        get: { session.enabledNoticeKinds.contains(kind) },
                        set: { _ in session.toggleNotice(kind) }))
                        .accessibilityIdentifier("notice.sheet.toggle")
                    // D189: «قبل الصلاة» shows each prayer's own time on its card, so no next-notice line.
                    if kind != .beforePrayer, let next = session.plannedNotices().first(where: { $0.kind == kind }) {
                        LabeledContent("الموعد القادم", value: WaqarDates.time(next.date, timeZone: zone))
                    }
                }
                switch kind {
                case .beforePrayer:
                    // D188: each prayer has its own time, shown whatever the next prayer is.
                    // D189: one long sky card per prayer (design «ب١», owner 2026-12-06).
                    Section {
                        let upcoming = nextBeforePrayer()
                        ForEach(WaqarPrayer.allCases, id: \.self) { prayer in
                            let value = session.reminderOptions.minutesBefore(prayer)
                            BeforePrayerCard(
                                prayer: prayer,
                                minutes: minutesBinding(prayer),
                                unit: unit(value),
                                adhan: upcoming[prayer].map {
                                    WaqarDates.time($0.addingTimeInterval(TimeInterval(value * 60)), timeZone: zone)
                                },
                                alert: upcoming[prayer].map { WaqarDates.time($0, timeZone: zone) },
                                spoken: subtitle(prayer, next: upcoming[prayer]))
                            .accessibilityIdentifier("notice.minutesBefore." + prayer.rawValue)
                            .listRowInsets(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 0))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                        }
                    }
                case .adhan:
                    Section {
                        Button(action: openSound) { Text("صوت الأذان: " + session.adhanSound.arabicName) }
                    } footer: {
                        Text("يجيك مع دخول وقت كل صلاة.")
                    }
                // D191 (owner, 2026-12-07): every reminder's sheet says when it comes, and lets you
                // choose it where there is a choice.
                case .morningAdhkar:
                    Section {
                        offsetStepper(\.morningAdhkarMinutesAfterFajr, fallback: 15, after: "أذان الفجر",
                                      id: "notice.offset.morningAdhkar")
                    } footer: {
                        Text("بعد أذان الفجر بكم دقيقة يجيك التذكير بأذكار الصباح.")
                    }
                case .eveningAdhkar:
                    Section {
                        offsetStepper(\.eveningAdhkarMinutesAfterAsr, fallback: 15, after: "أذان العصر",
                                      id: "notice.offset.eveningAdhkar")
                    } footer: {
                        Text("بعد أذان العصر بكم دقيقة يجيك التذكير بأذكار المساء.")
                    }
                case .lastThird:
                    Section {
                        offsetStepper(\.lastThirdMinutesAfterStart, fallback: 0, after: "بداية الثلث الأخير",
                                      range: 0...120, id: "notice.offset.lastThird")
                    } footer: {
                        Text("الثلث الأخير يُحسب من المغرب إلى الفجر، ويتغيّر كل ليلة مع المواقيت.")
                    }
                case .iqama:
                    Section {
                        Button(action: openIqama) { Text("تحديد مواعيد الإقامة") }
                            .accessibilityIdentifier("notice.iqamaSettings")
                    }
                case .dailyQuran:
                    Section {
                        timePicker(hour: \.dailyQuranHour, minute: \.dailyQuranMinute, fallback: 8, id: "notice.time.dailyQuran")
                    } footer: {
                        Text("يجيك كل يوم في هذا الوقت.")
                    }
                case .friday:
                    Section {
                        timePicker(hour: \.fridayHour, minute: \.fridayMinute, fallback: 11, id: "notice.time.friday")
                    } footer: {
                        Text("يجيك يوم الجمعة في هذا الوقت.")
                    }
                case .iftar:
                    Section {
                        ForEach(Array(session.fastingCandidateDays.enumerated()), id: \.element) { index, key in
                            Toggle(index == 0 ? "صائم اليوم" : "صائم غدًا", isOn: Binding(
                                get: { session.fastingDays.contains(key) },
                                set: { session.setFasting($0, onLocalDay: key) }))
                                .accessibilityIdentifier("fasting." + String(index))
                        }
                    } footer: {
                        Text("يجيك مع أذان المغرب في اليوم اللي تختار إنك صايم فيه.")
                    }
                default:
                    EmptyView()
                }
            }
            .tint(WaqarPalette.forest)
            .navigationTitle(WaqarNoticeKind.label(kind))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func timePicker(hour: WritableKeyPath<WaqarReminderOptions, Int?>,
                            minute: WritableKeyPath<WaqarReminderOptions, Int?>,
                            fallback: Int, id: String) -> some View {
        DatePicker("الوقت", selection: Binding(
            get: {
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = zone
                let options = session.reminderOptions
                return calendar.date(bySettingHour: options[keyPath: hour] ?? fallback,
                                     minute: options[keyPath: minute] ?? 0, second: 0, of: Date()) ?? Date()
            },
            set: { date in
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = zone
                let parts = calendar.dateComponents([.hour, .minute], from: date)
                var updated = session.reminderOptions
                updated[keyPath: hour] = parts.hour
                updated[keyPath: minute] = parts.minute
                session.setReminderOptions(updated)
            }), displayedComponents: .hourAndMinute)
            .environment(\.timeZone, zone)
            .accessibilityIdentifier(id)
    }

    /// D191: «بعد … بـ N دقيقة» in steps of 5, from `range`; 0 reads «مع …».
    private func offsetStepper(_ key: WritableKeyPath<WaqarReminderOptions, Int?>, fallback: Int, after event: String,
                               range: ClosedRange<Int> = 0...180, id: String) -> some View {
        let value = session.reminderOptions[keyPath: key] ?? fallback
        return Stepper(value: Binding(
            get: { session.reminderOptions[keyPath: key] ?? fallback },
            set: { newValue in
                var options = session.reminderOptions
                options[keyPath: key] = newValue
                session.setReminderOptions(options)
            }), in: range, step: 5) {
            Text(value == 0 ? "مع " + event : "بعد " + event + " بـ " + minutes(value))
        }
        .accessibilityIdentifier(id)
    }

    private func minutes(_ value: Int) -> String {
        WaqarArabic.count(value, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق", one: "دقيقة واحدة")
    }

    /// D188: the next «قبل الصلاة» notice of each prayer, from the same plan that is scheduled.
    private func nextBeforePrayer() -> [WaqarPrayer: Date] {
        var next: [WaqarPrayer: Date] = [:]
        for notice in session.plannedNotices() where notice.kind == .beforePrayer {
            if let prayer = notice.prayer, next[prayer] == nil { next[prayer] = notice.date }
        }
        return next
    }

    /// The word under a card's number: دقيقة / دقيقتين / دقائق.
    private func unit(_ value: Int) -> String {
        value == 1 ? "دقيقة" : value == 2 ? "دقيقتين" : (3...10).contains(value) ? "دقائق" : "دقيقة"
    }

    private func subtitle(_ prayer: WaqarPrayer, next: Date?) -> String {
        let before = "قبل الأذان بـ " + minutes(session.reminderOptions.minutesBefore(prayer))
        guard let next else { return before }
        return before + " · " + WaqarDates.time(next, timeZone: zone)
    }

    private func minutesBinding(_ prayer: WaqarPrayer) -> Binding<Int> {
        Binding(
            get: { session.reminderOptions.minutesBefore(prayer) },
            set: { value in
                var options = session.reminderOptions
                var byPrayer = options.minutesBeforeByPrayer ?? [:]
                byPrayer[prayer.rawValue] = value
                options.minutesBeforeByPrayer = byPrayer
                session.setReminderOptions(options)
            })
    }
}

/// D189: one prayer's «قبل الصلاة» time as a long card in that prayer's sky (design «ب١», owner
/// 2026-12-06): its name and symbol, the adhan time and «يجيك …» on one side; the minutes, big, between
/// + and − on the other. VoiceOver reads it as one adjustable element.
private struct BeforePrayerCard: View {
    let prayer: WaqarPrayer
    @Binding var minutes: Int
    let unit: String
    let adhan: String?
    let alert: String?
    let spoken: String

    private static let cream = Color(hex: 0xFFF9EC)
    private static let gold = Color(hex: 0xF2D9A6)

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Label {
                    Text(prayer.arabicName).font(.title3.weight(.bold))
                } icon: {
                    Image(systemName: symbol).foregroundStyle(Self.gold)
                }
                if let adhan {
                    Text("الأذان " + adhan).font(.footnote).foregroundStyle(Self.cream.opacity(0.85))
                }
                if let alert {
                    Text("يجيك " + alert)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 3)
                        .background(Color.black.opacity(0.22), in: Capsule())
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                step("plus", by: 1)
                VStack(spacing: 0) {
                    Text(minutes, format: .number)
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(unit).font(.caption).foregroundStyle(Self.cream.opacity(0.85))
                }
                .frame(minWidth: 62)
                step("minus", by: -1)
            }
        }
        .foregroundStyle(Self.cream)
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(minHeight: 112)
        .background(
            LinearGradient(colors: WaqarSettingsSky.prayerSky(prayer, night: true),
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: Color(hex: 0x142A20).opacity(0.16), radius: 10, y: 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(prayer.arabicName)
        .accessibilityValue(spoken)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: change(1)
            case .decrement: change(-1)
            @unknown default: break
            }
        }
    }

    private var symbol: String {
        switch prayer {
        case .fajr: return "sunrise"
        case .dhuhr: return "sun.max"
        case .asr: return "sun.min"
        case .maghrib: return "sunset"
        case .isha: return "moon.stars"
        }
    }

    private func step(_ icon: String, by delta: Int) -> some View {
        Button { change(delta) } label: {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(Self.cream.opacity(0.16), in: Circle())
                .overlay(Circle().strokeBorder(Self.cream.opacity(0.35)))
        }
        .buttonStyle(.plain)
        .disabled(delta > 0 ? minutes >= 60 : minutes <= 1)
    }

    private func change(_ delta: Int) {
        withAnimation(.snappy) { minutes = min(60, max(1, minutes + delta)) }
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
    /// The tile's name (D128): short enough for a third of the screen.
    static func shortLabel(_ kind: WaqarNoticeKind) -> String {
        kind == .lastThird ? "الثلث الأخير" : label(kind)
    }

    static func symbol(_ kind: WaqarNoticeKind) -> String {
        switch kind {
        case .adhan: return "bell"
        case .beforePrayer: return "clock"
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
