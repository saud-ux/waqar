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
            Section {
                WaqarPlaceSummary()
                NavigationLink { CityPickerView() } label: {
                    Label("اختيار المدينة يدويًا", systemImage: "magnifyingglass")
                }
                .accessibilityIdentifier("settings.chooseCity")
                Button { session.chooseLocation(allowAlways: false) } label: {
                    Label("تحديد الموقع أثناء الاستخدام", systemImage: "location")
                }
                .accessibilityIdentifier("settings.locationWhenInUse")
                Button { session.chooseLocation(allowAlways: true) } label: {
                    Label("السماح بالتحديثات أثناء السفر (دائمًا)", systemImage: "location.circle")
                }
                .accessibilityIdentifier("settings.locationAlways")
                if session.locationAuthorization == .denied || session.locationAuthorization == .restricted {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    } label: {
                        Label("فتح إعدادات iOS لتفعيل الموقع", systemImage: "gear")
                    }
                    .accessibilityIdentifier("settings.openSystemSettings")
                }
            } header: {
                Text("الموقع")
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
                    Text("طريقة الحساب")
                }
                .pickerStyle(.navigationLink)
                .accessibilityIdentifier("settings.method")
                Picker("وقت العصر", selection: Binding(get: { session.calculationSettings.asr },
                                                       set: { session.setAsrMethod($0) })) {
                    ForEach(WaqarAsrMethod.allCases, id: \.self) { Text($0.arabicName).tag($0) }
                }
                Picker("خطوط العرض العليا", selection: Binding(get: { session.calculationSettings.highLatitude },
                                                              set: { session.setHighLatitudeRule($0) })) {
                    ForEach(WaqarHighLatitudeRule.allCases, id: \.self) { Text($0.arabicName).tag($0) }
                }
            } header: {
                Text("طريقة الحساب")
            } footer: {
                Text(methodFooter)
            }

            Section {
                NavigationLink { IqamaSettingsView() } label: {
                    Label("مواعيد الإقامة", systemImage: "person.2")
                }
                .accessibilityIdentifier("settings.iqama")
                NavigationLink { NotificationSettingsView() } label: {
                    Label("الإشعارات", systemImage: "bell")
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
}

/// The current prayer location and how it was determined (manual, GPS, or last known).
struct WaqarPlaceSummary: View {
    @EnvironmentObject private var session: WaqarSession

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(session.city ?? "لم يُحدّد الموقع بعد").font(.headline)
            Text(detail).font(.caption).foregroundStyle(WaqarPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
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
