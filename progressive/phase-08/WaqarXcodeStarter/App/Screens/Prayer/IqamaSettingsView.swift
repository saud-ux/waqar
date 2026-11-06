import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// User-entered iqama times, one setting per obligatory prayer, all off until configured.
/// WAQAR never knows or assumes a mosque's iqama time; mosques differ.
struct IqamaSettingsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "building.columns")
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 13))
                    VStack(alignment: .leading, spacing: 6) {
                        Text("مواعيد الإقامة")
                            .font(.title2.bold())
                        Text("اكتب موعد الإقامة كما هو في مسجدك: بعد الأذان بعدد دقائق، أو في وقت محدد. لا يعرف وقار مواعيد إقامة المساجد ولا يفترضها.")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.88))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(LinearGradient(colors: [WaqarPalette.forest, WaqarPalette.forestDeep],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 23))

                ForEach(WaqarPrayer.allCases, id: \.self) { prayer in
                    VStack(alignment: .leading, spacing: 12) {
                        Label(prayer.arabicName, systemImage:
                                prayer == .fajr || prayer == .isha ? "moon" : "sun.max")
                            .font(.headline)
                            .foregroundStyle(WaqarPalette.ink)
                        Divider()
                        IqamaPrayerRow(prayer: prayer)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(WaqarPalette.cream,
                                in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20)
                        .stroke(WaqarPalette.sand.opacity(0.3)))
                }

                Text("يصل تذكير الإقامة فقط عند تفعيل «الإقامة» في الإشعارات.")
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(13)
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

    var body: some View {
        Toggle("تذكير إقامة " + prayer.arabicName, isOn: Binding(
            get: { rule != nil },
            set: { on in session.setIqamaRule(on ? .minutesAfterAdhan(10) : nil, for: prayer) }))
            .tint(WaqarPalette.forest)
            .accessibilityIdentifier("iqama.toggle." + prayer.rawValue)
        if let rule {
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
                }
                .accessibilityIdentifier("iqama.minutes." + prayer.rawValue)
            case .fixedTime(let hour, let minute):
                DatePicker("وقت الإقامة", selection: Binding(
                    get: { clock(hour: hour, minute: minute) },
                    set: { date in
                        let parts = calendar.dateComponents([.hour, .minute], from: date)
                        session.setIqamaRule(.fixedTime(hour: parts.hour ?? hour, minute: parts.minute ?? minute), for: prayer)
                    }), displayedComponents: .hourAndMinute)
                    .environment(\.timeZone, session.currentTimeZone)
                    .accessibilityIdentifier("iqama.time." + prayer.rawValue)
            }
            Text(todayPreview(rule))
                .font(.caption)
                .foregroundStyle(WaqarPalette.muted)
                .accessibilityIdentifier("iqama.preview." + prayer.rawValue)
        }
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

    private func todayPreview(_ rule: WaqarIqamaRule) -> String {
        guard let adhan = session.today?.times[prayer] else {
            return "يظهر موعد اليوم بعد تحديد الموقع."
        }
        guard let at = rule.time(adhan: adhan, timeZone: session.currentTimeZone) else {
            return "هذا الوقت ليس بعد أذان اليوم أو يبعد عنه أكثر من ثلاث ساعات، فلن يُرسل تذكير اليوم."
        }
        return "اليوم: الأذان " + WaqarDates.time(adhan, timeZone: session.currentTimeZone)
            + " · الإقامة " + WaqarDates.time(at, timeZone: session.currentTimeZone)
    }
}
