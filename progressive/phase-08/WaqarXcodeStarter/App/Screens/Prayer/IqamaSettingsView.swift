import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// User-entered iqama times, one setting per obligatory prayer, all off until configured.
/// WAQAR never knows or assumes a mosque's iqama time; mosques differ.
struct IqamaSettingsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(WaqarPrayer.allCases, id: \.self) { prayer in
                    IqamaPrayerRow(prayer: prayer)
                }
                Text("يصل تذكير الإقامة فقط عند تفعيل «الإقامة» في الإشعارات.")
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
                    .padding(.top, 4)
            }
            .padding(16)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("مواعيد الإقامة")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct IqamaPrayerRow: View {
    let prayer: WaqarPrayer
    @EnvironmentObject private var session: WaqarSession

    private var rule: WaqarIqamaRule? { session.iqamaRules[prayer] }

    /// One card per prayer (owner, 2026-11-19, D76): the prayer, today's adhan and a switch; when on,
    /// the adhan → iqama times side by side, then how it is set (after the adhan or at a fixed time).
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: prayer == .fajr || prayer == .isha ? "moon.stars.fill" : "sun.max.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(rule == nil ? WaqarPalette.muted : .white)
                    .frame(width: 40, height: 40)
                    .background(rule == nil ? AnyShapeStyle(WaqarPalette.sand.opacity(0.25))
                                            : AnyShapeStyle(LinearGradient(colors: [WaqarPalette.forest, WaqarPalette.forestDeep],
                                                                           startPoint: .topLeading, endPoint: .bottomTrailing)),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(prayer.arabicName).font(.headline).foregroundStyle(WaqarPalette.ink)
                    Text(rule == nil ? "التذكير متوقف" : "الأذان " + adhanText)
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                }
                Spacer(minLength: 8)
                Toggle("تذكير إقامة " + prayer.arabicName, isOn: Binding(
                    get: { rule != nil },
                    set: { on in session.setIqamaRule(on ? .minutesAfterAdhan(10) : nil, for: prayer) }))
                    .labelsHidden()
                    .tint(WaqarPalette.forest)
                    .accessibilityIdentifier("iqama.toggle." + prayer.rawValue)
            }
            if let rule {
                timeline(rule)
                Picker("الطريقة", selection: Binding(
                    get: { if case .fixedTime = rule { return 1 } else { return 0 } },
                    set: { kind in session.setIqamaRule(kind == 1 ? fixedRule(from: rule) : .minutesAfterAdhan(10), for: prayer) })) {
                    Text("بعد الأذان").tag(0)
                    Text("وقت محدد").tag(1)
                }
                .pickerStyle(.segmented)
                switch rule {
                case .minutesAfterAdhan(let minutes):
                    Stepper(value: Binding(get: { minutes }, set: { session.setIqamaRule(.minutesAfterAdhan($0), for: prayer) }),
                            in: WaqarIqamaRule.offsetRange) {
                        Text("بعد الأذان بـ " + WaqarArabic.count(minutes, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق",
                                                                 one: "دقيقة واحدة"))
                            .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityIdentifier("iqama.minutes." + prayer.rawValue)
                case .fixedTime(let hour, let minute):
                    DatePicker("وقت الإقامة", selection: Binding(
                        get: { clock(hour: hour, minute: minute) },
                        set: { date in
                            let parts = calendar.dateComponents([.hour, .minute], from: date)
                            session.setIqamaRule(.fixedTime(hour: parts.hour ?? hour, minute: parts.minute ?? minute), for: prayer)
                        }), displayedComponents: .hourAndMinute)
                        .font(.subheadline.weight(.semibold))
                        .environment(\.timeZone, session.currentTimeZone)
                        .accessibilityIdentifier("iqama.time." + prayer.rawValue)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
            .strokeBorder(rule == nil ? WaqarPalette.sand.opacity(0.3) : WaqarPalette.forest.opacity(0.35), lineWidth: 1))
        .animation(.easeInOut(duration: 0.25), value: rule != nil)
    }

    private var adhanText: String {
        session.today?.times[prayer].map { WaqarDates.time($0, timeZone: session.currentTimeZone) } ?? "—"
    }

    /// «الأذان 5:03 ← ١٠ د ← الإقامة 5:13», or why there is no time today.
    @ViewBuilder private func timeline(_ rule: WaqarIqamaRule) -> some View {
        if let adhan = session.today?.times[prayer] {
            if let at = rule.time(adhan: adhan, timeZone: session.currentTimeZone) {
                HStack(spacing: 8) {
                    timeBlock("الأذان", adhan, strong: false)
                    VStack(spacing: 2) {
                        Text(WaqarArabic.digits(Int((at.timeIntervalSince(adhan) / 60).rounded())) + " د")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WaqarPalette.forest)
                        Image(systemName: "arrow.forward")  // points from the adhan to the iqama in right-to-left
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WaqarPalette.sand)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                    timeBlock("الإقامة", at, strong: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("iqama.preview." + prayer.rawValue)
            } else {
                Text("هذا الوقت ليس بعد أذان اليوم أو يبعد عنه أكثر من ثلاث ساعات، فلن يُرسل تذكير اليوم.")
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("iqama.preview." + prayer.rawValue)
            }
        } else {
            Text("يظهر موعد اليوم بعد تحديد الموقع.")
                .font(.caption)
                .foregroundStyle(WaqarPalette.muted)
                .accessibilityIdentifier("iqama.preview." + prayer.rawValue)
        }
    }

    private func timeBlock(_ title: String, _ time: Date, strong: Bool) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(strong ? Color.white.opacity(0.85) : WaqarPalette.muted)
            Text(WaqarDates.time(time, timeZone: session.currentTimeZone))
                .font(WaqarBrandFont.time(size: 20, relativeTo: .title3, weight: .bold,
                                          fallback: .title3.weight(.bold).monospacedDigit()))
                .foregroundStyle(strong ? Color.white : WaqarPalette.ink)
        }
        .frame(width: 110)
        .padding(.vertical, 10)
        .background(strong ? AnyShapeStyle(LinearGradient(colors: [WaqarPalette.forest, WaqarPalette.forestDeep],
                                                          startPoint: .topLeading, endPoint: .bottomTrailing))
                           : AnyShapeStyle(WaqarPalette.ivory),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = session.currentTimeZone
        return c
    }

    private func clock(hour: Int, minute: Int) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }

    /// Switching to a fixed time starts from today's computed iqama (or adhan) time, rounded to 5 minutes.
    private func fixedRule(from rule: WaqarIqamaRule) -> WaqarIqamaRule {
        let base = session.today?.times[prayer].map { rule.time(adhan: $0, timeZone: session.currentTimeZone) ?? $0 } ?? Date()
        let parts = calendar.dateComponents([.hour, .minute], from: base.addingTimeInterval(299))
        return .fixedTime(hour: parts.hour ?? 12, minute: ((parts.minute ?? 0) / 5) * 5)
    }
}
