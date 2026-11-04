import SwiftUI
import UIKit
import WaqarPrayerCore
import WaqarPresentationCore

/// Location and calculation settings for prayer times.
struct PrayerSettingsView: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            // D2 (owner, 2026-11-04): a prominent location card above the location actions.
            Section {
                WaqarPlaceHeroCard()
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 10, trailing: 16))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                NavigationLink { CityPickerView() } label: {
                    settingsRow("اختيار المدينة يدويًا", systemImage: "magnifyingglass")
                }
                .accessibilityIdentifier("settings.chooseCity")
                Button { session.chooseLocation(allowAlways: false) } label: {
                    settingsRow("تحديد الموقع أثناء الاستخدام", systemImage: "location")
                }
                .accessibilityIdentifier("settings.locationWhenInUse")
                Button { session.chooseLocation(allowAlways: true) } label: {
                    settingsRow("السماح بالتحديثات أثناء السفر (دائمًا)", systemImage: "location.circle")
                }
                .accessibilityIdentifier("settings.locationAlways")
                if session.locationAuthorization == .denied || session.locationAuthorization == .restricted {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    } label: {
                        settingsRow("فتح إعدادات iOS لتفعيل الموقع", systemImage: "gear")
                    }
                    .accessibilityIdentifier("settings.openSystemSettings")
                }
            } footer: {
                Text("يطلب وقار صلاحية الموقع بعد اختيارك فقط، ويكتفي بدقة على مستوى المدينة. مع «دائمًا» قد يحدّث iOS الموقع بعد السفر، لكنه لا يضمن تحديثًا فوريًا أو مستمرًا. المدينة المختارة يدويًا تبقى كما هي أثناء السفر حتى تعود إلى تحديد الموقع.")
            }

            Section {
                Picker(selection: Binding(get: { session.calculationSettings.method },
                                          set: { session.setCalculationMethod($0) })) {
                    Text("تلقائي (أم القرى داخل المملكة)").tag(WaqarCalculationMethod?.none)
                    ForEach(WaqarCalculationMethod.allCases, id: \.self) { method in
                        Text(methodLabel(method)).tag(Optional(method))
                    }
                } label: {
                    settingsRow("طريقة الحساب", systemImage: "safari")
                }
                .pickerStyle(.navigationLink)
                .accessibilityIdentifier("settings.method")
                Picker(selection: Binding(get: { session.calculationSettings.asr },
                                          set: { session.setAsrMethod($0) })) {
                    ForEach(WaqarAsrMethod.allCases, id: \.self) { Text($0.arabicName).tag($0) }
                } label: {
                    settingsRow("وقت العصر", systemImage: "sun.max")
                }
                Picker(selection: Binding(get: { session.calculationSettings.highLatitude },
                                          set: { session.setHighLatitudeRule($0) })) {
                    ForEach(WaqarHighLatitudeRule.allCases, id: \.self) { Text($0.arabicName).tag($0) }
                } label: {
                    settingsRow("خطوط العرض العليا", systemImage: "globe")
                }
            } header: {
                Text("طريقة الحساب")
            } footer: {
                Text(methodFooter)
            }

            Section {
                NavigationLink { IqamaSettingsView() } label: {
                    settingsRow("مواعيد الإقامة", systemImage: "person.2")
                }
                .accessibilityIdentifier("settings.iqama")
                NavigationLink { NotificationSettingsView() } label: {
                    settingsRow("الإشعارات", systemImage: "bell")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("إعدادات الصلاة")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var suggested: WaqarCalculationMethod? {
        if case .needsUserChoice(let s) = session.methodResolution { return s }
        return WaqarMethodPolicy.suggestedMethod(countryCode: session.place?.countryCode)
    }

    private func methodLabel(_ method: WaqarCalculationMethod) -> String {
        method == suggested && session.place?.countryCode?.uppercased() != "SA"
            ? method.arabicName + " — مقترحة لبلدك" : method.arabicName
    }

    private var methodFooter: String {
        switch session.methodResolution {
        case .resolved(let method, source: .saudiDefault):
            return "داخل المملكة تُستخدم طريقة " + method.arabicName + " تلقائيًا. يمكنك اختيار طريقة أخرى."
        case .resolved(let method, source: .userChoice):
            return "الطريقة المختارة: " + method.arabicName + "."
        case .needsUserChoice:
            return "خارج المملكة لا يفترض وقار طريقة حساب. اختر الطريقة المعتمدة في بلدك لعرض المواقيت؛ الإشارة «مقترحة» تلميح فقط."
        }
    }

    /// D2 row: an accent icon in a soft rounded chip, then the title. Used for the location actions
    /// and the calculation pickers so every row reads the same.
    private func settingsRow(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.subheadline)
                .foregroundStyle(WaqarHorizonPalette.accent)
                .frame(width: 30, height: 30)
                .background(WaqarHorizonPalette.soft, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text(title)
        }
    }
}

/// D2 (owner, 2026-11-04): the prayer location as a prominent card at the top of the settings, with a
/// «تغيير» shortcut to the city picker. Replaces the plain summary row.
struct WaqarPlaceHeroCard: View {
    @EnvironmentObject private var session: WaqarSession
    private typealias P = WaqarHorizonPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("الموقع الحالي")
                .font(.caption.weight(.semibold))
                .foregroundStyle(P.goldSoft)
            HStack(alignment: .firstTextBaseline) {
                Text(session.city ?? "لم يُحدّد الموقع بعد")
                    .font(.title2.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 8)
                NavigationLink { CityPickerView() } label: {
                    Text("تغيير")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 32)
                        .background(.white.opacity(0.18), in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.35)))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.changeCity")
            }
            Text(detail)
                .font(.caption)
                .foregroundStyle(Color(hex: 0xCFE3DB))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(P.onHero)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [P.heroTop, P.heroBottom], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color(hex: 0x173B32).opacity(0.18), radius: 8, y: 4)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings.placeSummary")
    }

    private var detail: String {
        var parts = [String]()
        switch session.placeStatus {
        case .notSet: parts.append("اختر مدينتك أو فعّل تحديد الموقع")
        case .locating: parts.append("جارٍ تحديد الموقع…")
        case .lastKnown: parts.append("آخر موقع معروف")
        case .unavailable(let message): parts.append(message)
        case .resolved: break
        }
        if let place = session.place {
            switch place.source {
            case .manualCity: parts.append("مدينة مختارة يدويًا")
            case .geocoder: parts.append("حسب موقعك الحالي")
            case .nearestCity: parts.append("حسب موقعك، والمنطقة الزمنية من أقرب مدينة في القائمة")
            }
            if let zone = place.timeZone {
                parts.append(zone.localizedName(for: .generic, locale: WaqarArabic.locale) ?? zone.identifier)
            }
        }
        return parts.joined(separator: " · ")
    }
}
