import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords

/// «مواعيد الإقامة» as a full Lock Screen, option «ب» (owner, 2026-11-26, D125; the
/// [prototype](https://claude.ai/artifact/8JCo5axe1osKxcivXJFDNB)): the date, the chosen prayer's iqama
/// as the clock, and the real iqama notification with WAQAR's icon (tapping it drops it in as it will
/// arrive). One prayer at a time, changed by swiping sideways or with the page dots. At the bottom,
/// two round buttons where the Lock Screen keeps the torch and camera (− and +, one minute, hold to
/// repeat) with the reminder switch between them. «⋯» holds «بعد الأذان / وقت ثابت», the trial
/// notification and the cream/night background. WAQAR never knows or assumes a mosque's iqama time.
struct IqamaSettingsView: View {
    @EnvironmentObject private var session: WaqarSession
    @AppStorage(WaqarSettingsSky.nightKey) private var night = true
    @State private var prayer: WaqarPrayer = .fajr
    @State private var chose = false
    @State private var island = false
    @State private var islandTask: Task<Void, Never>?

    private var ink: Color { WaqarSettingsSky.ink(night: night) }
    private var gold: Color { WaqarSettingsSky.gold(night: night) }
    private var soft: Color { WaqarSettingsSky.soft(night: night) }
    private var softer: Color { night ? Color.white.opacity(0.16) : Color(hex: 0x16302A).opacity(0.08) }

    private var rule: WaqarIqamaRule? { session.iqamaRules[prayer] }
    private var zone: TimeZone { session.currentTimeZone }
    private func adhan(_ p: WaqarPrayer) -> Date? { session.today?.times[p] }
    private func iqama(_ p: WaqarPrayer) -> Date? {
        guard let rule = session.iqamaRules[p], let adhan = adhan(p) else { return nil }
        return rule.time(adhan: adhan, timeZone: zone)
    }
    private func time(_ date: Date?) -> String { date.map { WaqarDates.time($0, timeZone: zone) } ?? "--:--" }
    private var prayers: [WaqarPrayer] { WaqarPrayer.allCases }

    var body: some View {
        VStack(spacing: 6) {
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.subheadline.weight(.semibold))
                .opacity(0.75)
                .padding(.top, 8)
            clock
            Text(summary)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(rule == nil ? ink.opacity(0.6) : gold)
                .multilineTextAlignment(.center)
            notification.padding(.top, 10)
            Text(rule == nil ? " " : tr("اضغط على الإشعار لتجربته"))
                .font(.caption)
                .opacity(0.6)
            Spacer(minLength: 12)
            pager
            controls.padding(.top, 10)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(ink)
        .background(WaqarSettingsSky.gradient(night: night).ignoresSafeArea())
        .contentShape(Rectangle())
        .gesture(prayerSwipe)
        .overlay(alignment: .top) {
            if island {
                islandView
                    .padding(.horizontal, 12)
                    .padding(.top, 4)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.78), value: island)
        .animation(.easeInOut(duration: 0.4), value: night)
        .animation(.easeInOut(duration: 0.25), value: rule)
        .animation(.easeInOut(duration: 0.25), value: prayer)
        .navigationTitle(tr("مواعيد الإقامة"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { moreMenu } }
        .onAppear {
            guard !chose else { return }
            chose = true
            prayer = firstPrayer()
        }
        .onDisappear { islandTask?.cancel() }
    }

    // MARK: Lock Screen

    private var clock: some View {
        Text(rule == nil ? "--:--" : time(iqama(prayer)))
            .font(WaqarBrandFont.time(size: 84, relativeTo: .largeTitle, weight: .bold,
                                      fallback: .system(size: WaqarLook.text(84, .settings), weight: .semibold)))
            .monospacedDigit()
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .environment(\.layoutDirection, .leftToRight)
            .contentTransition(.numericText())
            .opacity(rule == nil ? 0.35 : 1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tr("إقامة {}", prayer.title))
            .accessibilityValue(accessibilityValue)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: bump(1)
                case .decrement: bump(-1)
                @unknown default: break
                }
            }
            .accessibilityIdentifier(isFixed ? "iqama.time." + prayer.rawValue : "iqama.minutes." + prayer.rawValue)
    }

    private var summary: String {
        switch rule {
        case nil: return tr("تذكير إقامة {} متوقف", prayer.title)
        case .minutesAfterAdhan(let m)?: return tr("إقامة {} · بعد الأذان بـ {}", prayer.title, minutesText(m))
        case .fixedTime?:
            return tr("إقامة {} · وقت ثابت{}", prayer.title, (adhan(prayer).map { tr(" (الأذان {})", time($0)) } ?? ""))
        }
    }

    private var accessibilityValue: String {
        switch rule {
        case nil: return tr("متوقف")
        case .minutesAfterAdhan(let m)?: return tr("{} بعد الأذان، {}", minutesText(m), time(iqama(prayer)))
        case .fixedTime(let h, let m)?: return clockText(hour: h, minute: m)
        }
    }

    /// The real iqama notification (title and body of NotificationPlan's `.iqama`), with WAQAR's icon.
    /// Tapping it drops the same notification in from the top.
    @ViewBuilder private var notification: some View {
        if rule == nil {
            Text(tr("لن يصلك إشعار لإقامة {}", prayer.title))
                .font(.footnote)
                .opacity(0.7)
                .frame(maxWidth: .infinity, minHeight: 62)
                .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous)
                    .strokeBorder(ink.opacity(0.25), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])))
                .accessibilityIdentifier("iqama.notification")
        } else {
            Button(action: tryNow) { notificationCard(time: time(iqama(prayer)), timeLabel: nil) }
                .buttonStyle(.plain)
                .accessibilityHint(tr("يعرض الإشعار كما سيصلك"))
                .accessibilityIdentifier("iqama.try")
        }
    }

    private func notificationCard(time: String, timeLabel: String?) -> some View {
        HStack(spacing: 10) {
            WaqarAppIconImage(size: 38)
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text(tr("وقار")).fontWeight(.bold).foregroundStyle(Color(hex: 0x111111))
                    Spacer()
                    Text(timeLabel ?? time)
                }
                .font(.caption)
                .foregroundStyle(Color(hex: 0x6B6B6B))
                Text(tr("إقامة صلاة {}", prayer.title)).font(.subheadline.weight(.bold))
                Text(tr("حان موعد إقامة الصلاة")).font(.footnote).foregroundStyle(Color(hex: 0x333333))
            }
        }
        .foregroundStyle(Color(hex: 0x111111))
        .padding(12)
        .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: WaqarLook.corner(22), style: .continuous))
        .shadow(color: .black.opacity(night ? 0.28 : 0.10), radius: 16, y: 8)
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .combine)
    }

    /// The trial: the same notification, WAQAR's icon included, drops in from the top and goes away.
    private var islandView: some View {
        notificationCard(time: "", timeLabel: tr("الآن"))
            .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
            .onTapGesture { island = false }
            .accessibilityIdentifier("iqama.island")
    }

    private func tryNow() {
        guard rule != nil else { return }
        islandTask?.cancel()
        island = true
        islandTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            island = false
        }
    }

    // MARK: Prayers: swipe or dots

    /// The next prayer sits where reading goes: to the left in Arabic, so a drag to the right reaches it.
    private var prayerSwipe: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let dx = value.translation.width * (WaqarWords.isRightToLeft ? 1 : -1), dy = value.translation.height
                guard abs(dx) > 50, abs(dx) > abs(dy) * 1.5 else { return }
                step(dx > 0 ? 1 : -1)
            }
    }

    private func step(_ delta: Int) {
        guard let i = prayers.firstIndex(of: prayer), prayers.indices.contains(i + delta) else { return }
        prayer = prayers[i + delta]
    }

    private var pager: some View {
        VStack(spacing: 10) {
            Text(prayer.title)
                .font(.title2.weight(.bold))
                .contentTransition(.opacity)
            HStack(spacing: 2) {
                ForEach(prayers, id: \.self) { item in
                    let on = item == prayer
                    Button { prayer = item } label: {
                        Capsule()
                            .fill(on ? ink : ink.opacity(0.25))
                            .frame(width: on ? 22 : 8, height: 8)
                            .frame(width: 30, height: 30)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.title + (session.iqamaRules[item] != nil ? tr("، التذكير يعمل") : ""))
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("iqama.prayer." + item.rawValue)
                }
            }
            Text(tr("اسحب يمينًا ويسارًا لتغيير الصلاة"))
                .font(.caption)
                .opacity(0.6)
                .accessibilityHidden(true)
        }
    }

    // MARK: − switch +

    private var isFixed: Bool { if case .fixedTime? = rule { return true } else { return false } }

    private var controls: some View {
        HStack {
            roundButton("minus", isFixed ? tr("أبكر بدقيقة") : tr("أقل بدقيقة"), id: "iqama.minus") { bump(-1) }
            Spacer()
            Toggle(isOn: Binding(
                get: { rule != nil },
                // D243: the control panel's minutes when turned on, else ten.
                set: { on in session.setIqamaRule(on ? .minutesAfterAdhan(WaqarPanelReminders.current.defaultMinutes(.iqama, in: WaqarIqamaRule.offsetRange, else: 10)) : nil,
                                                  for: prayer) })) {
                Text(tr("التذكير")).font(.subheadline.weight(.semibold))
            }
            .fixedSize()
            .tint(gold)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(soft, in: Capsule())
            .accessibilityLabel(tr("تذكير إقامة {}", prayer.title))
            .accessibilityIdentifier("iqama.toggle." + prayer.rawValue)
            Spacer()
            roundButton("plus", isFixed ? tr("أأخر بدقيقة") : tr("أكثر بدقيقة"), id: "iqama.plus") { bump(1) }
        }
        .padding(.horizontal, 12)
    }

    private func roundButton(_ symbol: String, _ label: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: WaqarLook.text(22, .settings), weight: .semibold))
                .frame(width: 62, height: 62)
                .background(soft, in: Circle())
                .overlay(Circle().strokeBorder(ink.opacity(0.12), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .disabled(rule == nil)
        .opacity(rule == nil ? 0.35 : 1)
        .sensoryFeedback(.selection, trigger: rule)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    /// One minute at a time in both ways: minutes after the adhan, or the fixed clock time.
    private func bump(_ delta: Int) {
        switch rule {
        case .minutesAfterAdhan(let m)?:
            let range = WaqarIqamaRule.offsetRange
            session.setIqamaRule(.minutesAfterAdhan(min(max(m + delta, range.lowerBound), range.upperBound)), for: prayer)
        case .fixedTime(let h, let m)?:
            let t = ((h * 60 + m + delta) % 1440 + 1440) % 1440
            session.setIqamaRule(.fixedTime(hour: t / 60, minute: t % 60), for: prayer)
        case nil:
            break
        }
    }

    // MARK: ⋯

    private var moreMenu: some View {
        Menu {
            if let rule {
                Picker(tr("طريقة الإقامة"), selection: Binding(
                    get: { isFixed },
                    set: { fixed in
                        guard fixed != isFixed else { return }
                        session.setIqamaRule(fixed ? fixedRule(from: rule) : afterRule(from: rule), for: prayer)
                    })) {
                    Text(tr("بعد الأذان")).tag(false)
                    Text(tr("وقت ثابت")).tag(true)
                }
                .accessibilityIdentifier("iqama.mode")
                Button(action: tryNow) { Label(tr("جرّب الإشعار الآن"), systemImage: "bell") }
            }
            Button { night.toggle() } label: {
                Label(night ? tr("خلفية فاتحة") : tr("خلفية داكنة"), systemImage: night ? "sun.max" : "moon")
            }
            .accessibilityIdentifier("iqama.theme")
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel(tr("خيارات الإقامة"))
        .accessibilityIdentifier("iqama.more")
    }

    // MARK: Helpers

    private func minutesText(_ m: Int) -> String {
        WaqarArabic.count(m, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق", one: "دقيقة واحدة")
    }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        return c
    }

    private func clockText(hour: Int, minute: Int) -> String {
        let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
        return WaqarDates.time(date, timeZone: zone)
    }

    /// The next prayer still ahead today, Fajr when the day is over or times are unknown.
    private func firstPrayer() -> WaqarPrayer {
        let now = Date()
        return WaqarPrayer.allCases.first { (adhan($0) ?? .distantPast) > now } ?? .fajr
    }

    /// Switching to a fixed time starts from today's iqama time, so the clock does not jump.
    private func fixedRule(from rule: WaqarIqamaRule) -> WaqarIqamaRule {
        let base = adhan(prayer).map { rule.time(adhan: $0, timeZone: zone) ?? $0 } ?? Date()
        let parts = calendar.dateComponents([.hour, .minute], from: base)
        return .fixedTime(hour: parts.hour ?? 12, minute: parts.minute ?? 0)
    }

    /// Back to «بعد الأذان» keeps today's gap when it fits the allowed range, ten minutes otherwise.
    private func afterRule(from rule: WaqarIqamaRule) -> WaqarIqamaRule {
        let range = WaqarIqamaRule.offsetRange
        guard let adhan = adhan(prayer), let at = rule.time(adhan: adhan, timeZone: zone) else {
            return .minutesAfterAdhan(10)
        }
        let gap = Int((at.timeIntervalSince(adhan) / 60).rounded())
        return .minutesAfterAdhan(range.contains(gap) ? gap : 10)
    }
}
