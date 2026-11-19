import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// «مواعيد الإقامة», design «٣ مطوّر» of the 2026-11-19 canvas (owner, D77): the Lock Screen style of
/// «صوت الأذان» (night blue, ☀︎/☾ for cream). The clock shows the chosen prayer's iqama, under it the
/// real iqama notification as it will arrive, and «جرّب الإشعار الآن» drops it in as an island. One
/// prayer at a time: chips (a gold dot when its reminder is on), a switch, then «بعد الأذان» with a big
/// −/＋ number and a minutes ruler, or «وقت ثابت» moved by five minutes; the adhan → iqama line, and the
/// five iqama times of the day at the bottom. WAQAR never knows or assumes a mosque's iqama time.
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
    private var selectedFill: Color { night ? Color(hex: 0xFFF9EC) : Color(hex: 0x16302A) }
    private var selectedInk: Color { night ? Color(hex: 0x16302A) : Color(hex: 0xFFF9EC) }

    private var rule: WaqarIqamaRule? { session.iqamaRules[prayer] }
    private var zone: TimeZone { session.currentTimeZone }
    private func adhan(_ p: WaqarPrayer) -> Date? { session.today?.times[p] }
    private func iqama(_ p: WaqarPrayer) -> Date? {
        guard let rule = session.iqamaRules[p], let adhan = adhan(p) else { return nil }
        return rule.time(adhan: adhan, timeZone: zone)
    }
    private func time(_ date: Date?) -> String { date.map { WaqarDates.time($0, timeZone: zone) } ?? "--:--" }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                lockScreen
                notification
                Button(action: tryNow) {
                    Text("جرّب الإشعار الآن ›").font(.subheadline.weight(.bold)).foregroundStyle(gold)
                }
                .buttonStyle(.plain)
                .disabled(rule == nil)
                .opacity(rule == nil ? 0.4 : 1)
                .accessibilityIdentifier("iqama.try")
                prayerChips.padding(.top, 6)
                settingsCard
                dayStrip.padding(.top, 4)
                Text("يصل تذكير الإقامة فقط عند تفعيل «الإقامة» في الإشعارات.")
                    .font(.caption)
                    .opacity(0.7)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .foregroundStyle(ink)
        .background(WaqarSettingsSky.gradient(night: night).ignoresSafeArea())
        .overlay(alignment: .top) {
            if island {
                islandView
                    .padding(.horizontal, 12)
                    .padding(.top, 4)
                    .transition(.scale(scale: 0.3, anchor: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.72), value: island)
        .animation(.easeInOut(duration: 0.4), value: night)
        .animation(.easeInOut(duration: 0.25), value: rule)
        .navigationTitle("مواعيد الإقامة")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { night.toggle() } label: { Image(systemName: night ? "sun.max" : "moon") }
                    .accessibilityLabel(night ? "خلفية فاتحة" : "خلفية داكنة")
                    .accessibilityIdentifier("iqama.theme")
            }
        }
        .onAppear {
            guard !chose else { return }
            chose = true
            prayer = firstPrayer()
        }
        .onDisappear { islandTask?.cancel() }
    }

    // MARK: Lock Screen

    private var lockScreen: some View {
        VStack(spacing: 2) {
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.subheadline)
                .opacity(0.8)
            Text(rule == nil ? "--:--" : time(iqama(prayer)))
                .font(WaqarBrandFont.time(size: 74, relativeTo: .largeTitle, weight: .bold,
                                          fallback: .system(size: 74, weight: .semibold)))
                .monospacedDigit()
                .environment(\.layoutDirection, .leftToRight)
                .contentTransition(.numericText())
                .accessibilityLabel("إقامة " + prayer.arabicName)
            Text(summary)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(gold)
        }
        .padding(.top, 8)
    }

    private var summary: String {
        switch rule {
        case nil: return "تذكير الإقامة متوقف"
        case .minutesAfterAdhan(let m)?: return "الإقامة بعد الأذان بـ " + minutesText(m)
        case .fixedTime?: return "الإقامة في وقت ثابت كل يوم"
        }
    }

    /// The real iqama notification (title and body of NotificationPlan's `.iqama`).
    private var notification: some View {
        HStack(spacing: 10) {
            appIcon
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text("وقار").fontWeight(.bold).foregroundStyle(Color(hex: 0x111111))
                    Spacer()
                    Text(rule == nil ? "" : time(iqama(prayer)))
                }
                .font(.caption)
                .foregroundStyle(Color(hex: 0x6B6B6B))
                Text(rule == nil ? "لن يصلك إشعار لـ" + prayer.arabicName : "إقامة صلاة " + prayer.arabicName)
                    .font(.subheadline.weight(.bold))
                Text(rule == nil ? "شغّل التذكير من تحت" : "حان موعد الإقامة، الصلاة الصلاة.")
                    .font(.footnote)
                    .foregroundStyle(Color(hex: 0x333333))
            }
        }
        .foregroundStyle(Color(hex: 0x111111))
        .padding(12)
        .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(night ? 0.28 : 0.10), radius: 16, y: 8)
        .opacity(rule == nil ? 0.5 : 1)
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("iqama.notification")
    }

    private var appIcon: some View {
        Image(systemName: "building.columns")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(Color(hex: 0xFFF9EC))
            .frame(width: 38, height: 38)
            .background(LinearGradient(colors: [Color(hex: 0x2B5A3C), Color(hex: 0x183F29)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityHidden(true)
    }

    /// «جرّب الإشعار الآن»: a black island drops from the top with a ringing bell, then goes away.
    private var islandView: some View {
        HStack(spacing: 10) {
            Image(systemName: "bell.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color(hex: 0xFFF9EC))
                .symbolEffect(.pulse, options: .repeating, isActive: island)
                .frame(width: 40, height: 40)
                .background(Color(hex: 0x1F4A32), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("إقامة صلاة " + prayer.arabicName).font(.subheadline.weight(.bold))
                Text("حان موعد الإقامة، الصلاة الصلاة.").font(.caption).opacity(0.7)
            }
            Spacer(minLength: 4)
            Text(time(iqama(prayer)))
                .font(WaqarBrandFont.time(size: 22, relativeTo: .title3, weight: .bold,
                                          fallback: .title3.weight(.bold).monospacedDigit()))
                .foregroundStyle(Color(hex: 0xD9B56E))
                .environment(\.layoutDirection, .leftToRight)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.black, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .shadow(color: .black.opacity(0.3), radius: 14, y: 6)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("iqama.island")
    }

    private func tryNow() {
        islandTask?.cancel()
        island = true
        islandTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 4_500_000_000)
            guard !Task.isCancelled else { return }
            island = false
        }
    }

    // MARK: Prayers

    private var prayerChips: some View {
        HStack(spacing: 6) {
            ForEach(WaqarPrayer.allCases, id: \.self) { item in
                let on = item == prayer
                let active = session.iqamaRules[item] != nil
                Button { prayer = item } label: {
                    VStack(spacing: 4) {
                        Text(item.arabicName).font(.footnote.weight(.bold))
                        Circle()
                            .fill(active ? gold : Color.clear)
                            .overlay(Circle().strokeBorder(active ? gold : ink.opacity(0.35), lineWidth: 1))
                            .frame(width: 6, height: 6)
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(on ? selectedInk : ink)
                    .background(on ? selectedFill : softer, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.arabicName + (active ? "، التذكير يعمل" : ""))
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("iqama.prayer." + item.rawValue)
            }
        }
    }

    // MARK: Settings

    private var settingsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("تذكير إقامة " + prayer.arabicName).font(.subheadline.weight(.bold))
                    Text(rule == nil ? "متوقف" : "يوصلك إشعار وقت الإقامة").font(.caption).opacity(0.7)
                }
                Spacer(minLength: 8)
                Toggle("تذكير إقامة " + prayer.arabicName, isOn: Binding(
                    get: { rule != nil },
                    set: { on in session.setIqamaRule(on ? .minutesAfterAdhan(10) : nil, for: prayer) }))
                    .labelsHidden()
                    .tint(gold)
                    .accessibilityIdentifier("iqama.toggle." + prayer.rawValue)
            }
            if let rule {
                modeSwitch(rule)
                switch rule {
                case .minutesAfterAdhan(let minutes): afterAdhan(minutes)
                case .fixedTime(let hour, let minute): fixedTime(hour: hour, minute: minute)
                }
                adhanToIqama
            }
        }
        .padding(14)
        .background(soft, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func modeSwitch(_ rule: WaqarIqamaRule) -> some View {
        let fixed: Bool = { if case .fixedTime = rule { return true } else { return false } }()
        return HStack(spacing: 0) {
            segment("بعد الأذان", on: !fixed, id: "iqama.mode.after") {
                if fixed { session.setIqamaRule(.minutesAfterAdhan(10), for: prayer) }
            }
            segment("وقت ثابت", on: fixed, id: "iqama.mode.fixed") {
                if !fixed { session.setIqamaRule(fixedRule(from: rule), for: prayer) }
            }
        }
        .padding(3)
        .background(softer, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func segment(_ title: String, on: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 34)
                .foregroundStyle(on ? selectedInk : ink)
                .background(on ? selectedFill : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func roundButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(gold)
                .frame(width: 48, height: 48)
                .background(softer, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func bigNumber(_ text: String, caption: String) -> some View {
        VStack(spacing: 0) {
            Text(text)
                .font(WaqarBrandFont.time(size: 42, relativeTo: .largeTitle, weight: .bold,
                                          fallback: .largeTitle.weight(.bold).monospacedDigit()))
                .foregroundStyle(gold)
                .contentTransition(.numericText())
                .environment(\.layoutDirection, .leftToRight)
            Text(caption).font(.caption).opacity(0.75)
        }
        .frame(maxWidth: .infinity)
    }

    private func setMinutes(_ value: Int) {
        let range = WaqarIqamaRule.offsetRange
        session.setIqamaRule(.minutesAfterAdhan(min(max(value, range.lowerBound), range.upperBound)), for: prayer)
    }

    private func afterAdhan(_ minutes: Int) -> some View {
        VStack(spacing: 8) {
            HStack {
                roundButton("minus", "أقل بدقيقة") { setMinutes(minutes - 1) }
                bigNumber(WaqarArabic.digits(minutes), caption: "دقيقة بعد الأذان")
                roundButton("plus", "أكثر بدقيقة") { setMinutes(minutes + 1) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("الإقامة بعد الأذان")
            .accessibilityValue(minutesText(minutes))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: setMinutes(minutes + 1)
                case .decrement: setMinutes(minutes - 1)
                @unknown default: break
                }
            }
            .accessibilityIdentifier("iqama.minutes." + prayer.rawValue)
            MinutesRuler(value: minutes, gold: gold, ink: ink) { setMinutes($0) }
                .accessibilityHidden(true)
        }
    }

    private func fixedTime(hour: Int, minute: Int) -> some View {
        let total = hour * 60 + minute
        let shift: (Int) -> Void = { delta in
            let t = ((total + delta) % 1440 + 1440) % 1440
            session.setIqamaRule(.fixedTime(hour: t / 60, minute: t % 60), for: prayer)
        }
        let caption: String = {
            guard let adhan = adhan(prayer) else { return "كل يوم" }
            guard let at = iqama(prayer) else { return "ليس بعد أذان اليوم بثلاث ساعات أو أقل" }
            return "كل يوم · بعد أذان اليوم بـ " + minutesText(Int((at.timeIntervalSince(adhan) / 60).rounded()))
        }()
        return HStack {
            roundButton("minus", "أبكر بخمس دقائق") { shift(-5) }
            bigNumber(clockText(hour: hour, minute: minute), caption: caption)
            roundButton("plus", "أأخر بخمس دقائق") { shift(5) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("وقت الإقامة الثابت")
        .accessibilityValue(clockText(hour: hour, minute: minute))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: shift(5)
            case .decrement: shift(-5)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("iqama.time." + prayer.rawValue)
    }

    /// «الأذان 2:53 —— +١٥ د —— الإقامة 3:08».
    @ViewBuilder private var adhanToIqama: some View {
        if let adhan = adhan(prayer) {
            let at = iqama(prayer)
            HStack(spacing: 6) {
                Text("الأذان").font(.caption).opacity(0.75)
                Text(time(adhan)).font(.footnote.weight(.bold)).monospacedDigit()
                LinearGradient(colors: [gold, gold.opacity(0)], startPoint: .leading, endPoint: .trailing).frame(height: 2)
                Text(at.map { "+" + WaqarArabic.digits(Int(($0.timeIntervalSince(adhan) / 60).rounded())) + " د" } ?? "!")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(at == nil ? Color(hex: 0xE2725B) : gold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .overlay(Capsule().strokeBorder(at == nil ? Color(hex: 0xE2725B) : gold, lineWidth: 1))
                LinearGradient(colors: [gold.opacity(0), gold], startPoint: .leading, endPoint: .trailing).frame(height: 2)
                Text("الإقامة").font(.caption).opacity(0.75)
                Text(time(at)).font(.footnote.weight(.bold)).monospacedDigit().foregroundStyle(gold)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("iqama.preview." + prayer.rawValue)
        } else {
            Text("يظهر موعد اليوم بعد تحديد الموقع.")
                .font(.caption)
                .opacity(0.75)
                .accessibilityIdentifier("iqama.preview." + prayer.rawValue)
        }
    }

    // MARK: The day

    private var dayStrip: some View {
        HStack(spacing: 4) {
            ForEach(WaqarPrayer.allCases, id: \.self) { item in
                let active = session.iqamaRules[item] != nil
                Button { prayer = item } label: {
                    VStack(spacing: 2) {
                        Text(item.arabicName).font(.caption2).opacity(0.75)
                        Text(active ? time(iqama(item)) : "—")
                            .font(.footnote.weight(.bold))
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(item == prayer ? gold : Color.clear, lineWidth: 1.5))
                    .opacity(active ? 1 : 0.5)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.arabicName + "، " + (active ? "الإقامة " + time(iqama(item)) : "متوقف"))
            }
        }
        .padding(6)
        .background(soft, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityIdentifier("iqama.day")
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

    /// Switching to a fixed time starts from today's computed iqama (or adhan) time, rounded to 5 minutes.
    private func fixedRule(from rule: WaqarIqamaRule) -> WaqarIqamaRule {
        let base = adhan(prayer).map { rule.time(adhan: $0, timeZone: zone) ?? $0 } ?? Date()
        let parts = calendar.dateComponents([.hour, .minute], from: base.addingTimeInterval(299))
        return .fixedTime(hour: parts.hour ?? 12, minute: ((parts.minute ?? 0) / 5) * 5)
    }
}

/// A ruler of 1–45 minutes: tap or drag along it. Longer marks every five minutes; the chosen
/// minute is a tall gold mark and the minutes before it are a soft gold.
private struct MinutesRuler: View {
    let value: Int
    let gold: Color
    let ink: Color
    let set: (Int) -> Void
    private let range = 1...45

    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { geo in
                let step = geo.size.width / CGFloat(range.count)
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(range, id: \.self) { m in
                        let hit = m == min(value, range.upperBound)
                        Capsule()
                            .fill(hit ? gold : m < value ? gold.opacity(0.55) : ink.opacity(0.25))
                            .frame(width: hit ? 4 : 2, height: hit ? 40 : m % 5 == 0 ? 22 : 12)
                            .frame(width: step, height: 44, alignment: .bottom)
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                    let i = Int((g.location.x / max(step, 1)).rounded(.down))
                    let m = min(max(range.lowerBound + i, range.lowerBound), range.upperBound)
                    if m != value { set(m) }
                })
            }
            .frame(height: 44)
            HStack {
                ForEach(["1", "10", "20", "30", "45"], id: \.self) { label in
                    Text(label)
                    if label != "45" { Spacer() }
                }
            }
            .font(.caption2)
            .monospacedDigit()
            .opacity(0.55)
            .environment(\.layoutDirection, .leftToRight)
        }
        .sensoryFeedback(.selection, trigger: value)
    }
}
