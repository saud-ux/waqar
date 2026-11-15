import SwiftUI
import UIKit
import WaqarPrayerCore
import WaqarPresentationCore

/// Shared premium setting row for the approved ivory/forest settings family.
private struct PrayerSettingsRouteRow: View {
    let title: String
    let detail: String
    let symbol: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(WaqarPalette.forest)
                .frame(width: 40, height: 40)
                .background(WaqarPalette.sageSoft, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WaqarPalette.ink)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 5)
            Image(systemName: "chevron.left")
                .font(.caption.weight(.bold))
                .foregroundStyle(WaqarPalette.muted)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17)
            .stroke(WaqarPalette.sand.opacity(0.3), lineWidth: 0.8))
        .contentShape(RoundedRectangle(cornerRadius: 17))
        .accessibilityElement(children: .combine)
    }
}

private struct PrayerSettingsInfoPanel: View {
    let title: String
    let bodyText: String
    var symbol = "info.circle"

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(WaqarPalette.forest)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(bodyText)
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(WaqarPalette.ink)
        .padding(16)
        .background(WaqarPalette.sageSoft.opacity(0.6),
                    in: RoundedRectangle(cornerRadius: 18))
    }
}

/// Location as «طريقتان» (D55, option «أ» of docs/design-proposals/2026-11-15-prayer-location-times/):
/// one question, a switch between a fixed city and the automatic location, and one card per way.
/// Explicit user actions only: do not request an iOS permission on page load or on the switch.
struct PrayerLocationSettingsView: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.openURL) private var openURL

    private enum Way { case city, automatic }
    /// The card on show. Nil follows the saved mode; the switch only changes what is shown.
    @State private var way: Way?

    private var isAutomatic: Bool { session.locationMode == .automatic }
    private var shownWay: Way { way ?? (isAutomatic ? .automatic : .city) }
    private var permissionRefused: Bool {
        session.locationAuthorization == .denied || session.locationAuthorization == .restricted
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("من أين يأخذ وقار مواقيتك؟")
                    .font(.subheadline)
                    .foregroundStyle(WaqarPalette.muted)
                    .padding(.horizontal, 4)

                waySwitch

                Group {
                    if shownWay == .city { cityCard } else { automaticCard }
                }
                .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: .black.opacity(0.08), radius: 10, y: 5)

                Label("لا يطلب وقار صلاحية الموقع من نفسه. المدينة المختارة تبقى حتى تعود إلى التحديد التلقائي.",
                      systemImage: "lock")
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            .padding(16)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("الموقع")
        .navigationBarTitleDisplayMode(.large)
    }

    // MARK: - Switch

    private var waySwitch: some View {
        HStack(spacing: 4) {
            wayButton(.city, title: "مدينة أختارها", note: "تبقى ثابتة", id: "settings.way.city")
            wayButton(.automatic, title: "موقعي تلقائيًا", note: "بإذن iOS", id: "settings.way.automatic")
        }
        .padding(4)
        .background(WaqarPalette.sand.opacity(0.35), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
    }

    private func wayButton(_ target: Way, title: String, note: String, id: String) -> some View {
        let selected = shownWay == target
        return Button {
            withAnimation(.easeOut(duration: 0.2)) { way = target }
        } label: {
            VStack(spacing: 1) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(note).font(.caption2)
            }
            .foregroundStyle(selected ? WaqarPalette.forest : WaqarPalette.muted)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(selected ? WaqarPalette.cream : Color.clear,
                        in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .shadow(color: .black.opacity(selected ? 0.10 : 0), radius: 3, y: 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - A fixed city

    private var cityCard: some View {
        let chosen = !isAutomatic && session.city != nil
        return VStack(spacing: 0) {
            PrayerLocationField(symbol: "mappin")
            VStack(spacing: 10) {
                VStack(spacing: 2) {
                    Text(chosen ? "مدينتك الآن" : "لم تختر مدينة ثابتة")
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                    Text(chosen ? (session.city ?? "") : "مدينة أختارها")
                        .font(.title.bold())
                        .foregroundStyle(WaqarPalette.ink)
                        .multilineTextAlignment(.center)
                }
                .accessibilityElement(children: .combine)
                if chosen {
                    Label("مدينة مختارة، لا تتغير عند السفر", systemImage: "checkmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WaqarPalette.forest)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 4)
                        .background(WaqarPalette.sageSoft, in: Capsule())
                } else {
                    Text("اختر مدينة لتبقى محفوظة حتى أثناء السفر. البحث يعمل بدون إنترنت.")
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                NavigationLink {
                    CityPickerView()
                } label: {
                    Text(chosen ? "تغيير المدينة" : "اختيار مدينة")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(LinearGradient(colors: [Color(hex: 0x3F8A63), Color(hex: 0x1F4A35)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.chooseCity")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .padding(.top, 4)
        }
    }

    // MARK: - The automatic location

    private var automaticCard: some View {
        VStack(spacing: 0) {
            PrayerLocationField(symbol: "location.fill")
            VStack(spacing: 10) {
                VStack(spacing: 2) {
                    Text(isAutomatic ? automaticDescription : "غير مستخدم الآن. اختر طريقة لتحديد موقعك.")
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(isAutomatic ? (session.city ?? "موقعي تلقائيًا") : "موقعي تلقائيًا")
                        .font(.title.bold())
                        .foregroundStyle(WaqarPalette.ink)
                        .multilineTextAlignment(.center)
                }
                .accessibilityElement(children: .combine)

                VStack(spacing: 0) {
                    automaticRow(title: "أثناء استخدام التطبيق",
                                 detail: "باختيارك فقط، بدقة المدينة",
                                 selected: isAutomatic && session.locationAuthorization == .whenInUse,
                                 id: "settings.locationWhenInUse") {
                        session.chooseLocation(allowAlways: false)
                    }
                    Divider()
                    automaticRow(title: "دائمًا، للتحديث عند السفر",
                                 detail: "وفق أذونات iOS؛ لا يضمن تحديثًا فوريًا",
                                 selected: isAutomatic && session.locationAuthorization == .always,
                                 id: "settings.locationAlways") {
                        session.chooseLocation(allowAlways: true)
                    }
                }
                .background(WaqarPalette.ivory, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                if permissionRefused {
                    Button {
                        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                        openURL(url)
                    } label: {
                        PrayerSettingsRouteRow(title: "فتح إعدادات الموقع في iOS",
                                               detail: "لا يمكن إعادة طلب إذن مرفوض من داخل التطبيق",
                                               symbol: "gearshape")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings.openSystemSettings")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .padding(.top, 4)
        }
    }

    private func automaticRow(title: String, detail: String, selected: Bool, id: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().stroke(WaqarPalette.sand, lineWidth: 2).opacity(selected ? 0 : 1)
                    if selected {
                        Circle().fill(WaqarPalette.forest)
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 21, height: 21)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WaqarPalette.ink)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var automaticDescription: String {
        switch session.placeStatus {
        case .notSet: return "اسمح بتحديد موقعك لعرض المواقيت."
        case .locating: return "جاري تحديد المدينة…"
        case .lastKnown: return "يُستخدم آخر موقع موثوق محفوظ."
        case .unavailable(let message): return message
        case .resolved: return "يُحدَّد من موقعك، بدقة المدينة"
        }
    }
}

/// The top of a location card: decorative contour rings (not a map) behind a round glyph.
private struct PrayerLocationField: View {
    let symbol: String

    var body: some View {
        ZStack {
            LinearGradient(colors: [WaqarPalette.sageSoft, WaqarPalette.cream], startPoint: .top, endPoint: .bottom)
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                for step in 1...6 {
                    let width = CGFloat(step) * size.width * 0.16
                    let height = CGFloat(step) * size.height * 0.30
                    let ring = Path(ellipseIn: CGRect(x: center.x - width / 2, y: center.y - height / 2,
                                                      width: width, height: height))
                    context.stroke(ring, with: .color(WaqarPalette.forest.opacity(0.20)), lineWidth: 1.2)
                }
            }
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(LinearGradient(colors: [Color(hex: 0x3F8A63), Color(hex: 0x1F4A35)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
                .shadow(color: Color(hex: 0x1F4A35).opacity(0.35), radius: 6, y: 4)
        }
        .frame(height: 96)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Calculation controls remain REAL bindings to the previous WaqarSession store.
/// The approved screen's time-correction row is intentionally NOT fabricated:
/// no underlying global prayer-time offset setting currently exists.
struct PrayerTimesSettingsView: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ZStack(alignment: .bottomLeading) {
                    WaqarSkyline()
                    LinearGradient(colors: [WaqarPalette.forestDeep.opacity(0.12),
                                            WaqarPalette.forestDeep.opacity(0.90)],
                                   startPoint: .top, endPoint: .bottom)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("مواقيت الصلاة")
                            .font(.title2.bold())
                        Text(session.city ?? "حدّد موقعك لعرض المواقيت")
                            .font(.subheadline)
                    }
                    .foregroundStyle(.white)
                    .padding(20)
                }
                .frame(height: 162)
                .clipShape(RoundedRectangle(cornerRadius: 24))

                Text("طريقة حساب المواقيت")
                    .font(.headline)
                    .foregroundStyle(WaqarPalette.ink)

                VStack(spacing: 0) {
                    Picker(selection: Binding(
                        get: { session.calculationSettings.method },
                        set: { session.setCalculationMethod($0) }
                    )) {
                        Text("تلقائي (أم القرى داخل المملكة)")
                            .tag(WaqarCalculationMethod?.none)
                        ForEach(WaqarCalculationMethod.allCases, id: \.self) { method in
                            Text(methodLabel(method)).tag(Optional(method))
                        }
                    } label: {
                        Label("طريقة الحساب", systemImage: "slider.horizontal.3")
                    }
                    .pickerStyle(.navigationLink)
                    .accessibilityIdentifier("settings.method")

                    Divider().padding(.vertical, 10)

                    Picker(selection: Binding(
                        get: { session.calculationSettings.asr },
                        set: { session.setAsrMethod($0) }
                    )) {
                        ForEach(WaqarAsrMethod.allCases, id: \.self) { method in
                            Text(method.arabicName).tag(method)
                        }
                    } label: {
                        Label("حساب وقت العصر", systemImage: "sun.max")
                    }
                    .pickerStyle(.navigationLink)
                    .accessibilityIdentifier("settings.asr")
                }
                .tint(WaqarPalette.forest)
                .foregroundStyle(WaqarPalette.ink)
                .padding(16)
                .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 20))

                Text(methodExplanation)
                    .font(.caption)
                    .foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)

                Text("مواقيت اليوم")
                    .font(.headline)
                    .foregroundStyle(WaqarPalette.ink)

                if let day = session.today {
                    VStack(spacing: 0) {
                        ForEach(WaqarPrayer.allCases, id: \.self) { prayer in
                            HStack(spacing: 12) {
                                Image(systemName: (prayer == .fajr || prayer == .isha) ? "moon" : "sun.max")
                                    .foregroundStyle(WaqarPalette.forest)
                                    .frame(width: 24)
                                Text(prayer.arabicName)
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                if let time = day.times[prayer] {
                                    Text(WaqarDates.time(time, timeZone: session.currentTimeZone))
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(WaqarPalette.muted)
                                }
                            }
                            .foregroundStyle(WaqarPalette.ink)
                            .padding(.vertical, 12)
                            if prayer != .isha { Divider() }
                        }
                        if let sunrise = day.sunrise {
                            Divider()
                            HStack {
                                Label("الشروق", systemImage: "sunrise")
                                Spacer()
                                Text(WaqarDates.time(sunrise, timeZone: session.currentTimeZone))
                            }
                            .font(.subheadline)
                            .foregroundStyle(WaqarPalette.muted)
                            .padding(.vertical, 12)
                        }
                    }
                    .padding(.horizontal, 16)
                    .background(WaqarPalette.cream,
                                in: RoundedRectangle(cornerRadius: 20))
                } else {
                    WaqarEmptyState(symbol: "clock.badge.questionmark",
                                    title: "المواقيت غير متاحة",
                                    explanation: "حدّد مدينة موثوقة وطريقة الحساب المناسبة أولًا.")
                }

                PrayerSettingsInfoPanel(
                    title: "كيف تُحسب هذه الأوقات؟",
                    bodyText: "المواقيت تقديرية وفق موقعك وطريقة الحساب المختارة. لا توجد خاصية لتعديل كل وقت يدويًا حاليًا، ولا يعرض وقار أوقات إقامة مسجد بعينه.",
                    symbol: "info.circle")
            }
            .padding(16)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("مواقيت الصلاة")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var suggested: WaqarCalculationMethod? {
        if case .needsUserChoice(let suggested) = session.methodResolution { return suggested }
        return WaqarMethodPolicy.suggestedMethod(countryCode: session.place?.countryCode)
    }

    private func methodLabel(_ method: WaqarCalculationMethod) -> String {
        if method == suggested && session.place?.countryCode?.uppercased() != "SA" {
            return method.arabicName + " — مقترحة لبلدك"
        }
        return method.arabicName
    }

    private var methodExplanation: String {
        switch session.methodResolution {
        case .resolved(let method, source: .saudiDefault):
            return "داخل المملكة تُستخدم " + method.arabicName + " تلقائيًا، ويمكنك تغييرها."
        case .resolved(let method, source: .userChoice):
            return "الطريقة المحفوظة: " + method.arabicName + "."
        case .needsUserChoice:
            return "خارج المملكة لا يفترض وقار طريقة حساب؛ اختر طريقة معتمدة لبلدك."
        }
    }
}

/// This screen only exposes advanced REAL settings, with no duplicate shortcut tiles.
struct PrayerAdvancedSettingsView: View {
    @EnvironmentObject private var session: WaqarSession

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PrayerSettingsInfoPanel(
                    title: "إعدادات متقدمة",
                    bodyText: "خصّص حساب المواقيت في خطوط العرض العليا، وحدّد مواعيد الإقامة لمسجدك عند الحاجة.",
                    symbol: "slider.horizontal.3")

                Text("حساب الفجر والعشاء")
                    .font(.headline)
                    .foregroundStyle(WaqarPalette.ink)

                VStack(alignment: .leading, spacing: 8) {
                    Picker(selection: Binding(
                        get: { session.calculationSettings.highLatitude },
                        set: { session.setHighLatitudeRule($0) }
                    )) {
                        ForEach(WaqarHighLatitudeRule.allCases, id: \.self) { rule in
                            Text(rule.arabicName).tag(rule)
                        }
                    } label: {
                        Label("خطوط العرض العليا", systemImage: "globe.europe.africa")
                    }
                    .pickerStyle(.navigationLink)
                    .tint(WaqarPalette.forest)
                    .accessibilityIdentifier("settings.highLatitude")

                    Text("يُستخدم هذا التقدير فقط عندما لا يمكن حساب الشفق بصورة معتادة.")
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WaqarPalette.cream,
                            in: RoundedRectangle(cornerRadius: 19))

                if session.highLatitudeApproximation {
                    PrayerSettingsInfoPanel(
                        title: "حساب تقريبي مستخدم اليوم",
                        bodyText: "الفجر أو العشاء مقدّر بسبب خط العرض الحالي؛ راجع الطريقة المستخدمة.")
                }
                if session.ramadanIshaRule {
                    PrayerSettingsInfoPanel(
                        title: "قاعدة العشاء في رمضان",
                        bodyText: "طبّقت طريقة الحساب المختارة قاعدتها الخاصة للعشاء في رمضان.")
                }

                Text("إقامة الصلاة")
                    .font(.headline)
                    .foregroundStyle(WaqarPalette.ink)
                NavigationLink {
                    IqamaSettingsView()
                } label: {
                    PrayerSettingsRouteRow(
                        title: "مواعيد الإقامة",
                        detail: "اضبط موعدًا مستقلًا لكل صلاة حسب مسجدك",
                        symbol: "building.columns")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.iqama")

                PrayerSettingsInfoPanel(
                    title: "تنبيه مهم",
                    bodyText: "لا يفترض وقار توقيت الإقامة لأي مسجد. تبقى جميع قواعد الإقامة غير مفعّلة حتى تضبطها بنفسك.",
                    symbol: "exclamationmark.circle")
            }
            .padding(16)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("إعدادات متقدمة")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Focus is controlled by iOS, not by third-party apps via a public silent toggle.
/// This page cannot pretend to activate a system-wide Focus.
struct PrayerFocusGuideView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                PrayerSettingsInfoPanel(
                    title: "الهدوء وقت الصلاة",
                    bodyText: "يمكنك استخدام وضع «التركيز» في الآيفون لتقليل الإشعارات غير الضرورية أثناء الصلاة.",
                    symbol: "moon.stars")

                WaqarSurface {
                    VStack(alignment: .leading, spacing: 13) {
                        Text("ضبط التركيز في iOS")
                            .font(.headline)
                            .foregroundStyle(WaqarPalette.ink)
                        Label("افتح الإعدادات في الآيفون، ثم «التركيز».", systemImage: "1.circle")
                        Label("أنشئ وضع تركيز مخصصًا للصلاة وحدد التطبيقات المسموح بها.", systemImage: "2.circle")
                        Label("اضبط تشغيله من داخل iOS حسب ما يناسبك.", systemImage: "3.circle")
                    }
                    .font(.subheadline)
                    .foregroundStyle(WaqarPalette.muted)
                }

                PrayerSettingsInfoPanel(
                    title: "لا يوجد تبديل وهمي",
                    bodyText: "وقار لا يستطيع تشغيل وضع التركيز على مستوى الآيفون تلقائيًا، ولا يفعّله أو يعطّله دون تدخل المستخدم. الإرشادات هنا فقط.",
                    symbol: "hand.raised")
            }
            .padding(16)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("وضع التركيز")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Sound rights gate is already present in notification settings. Do not present
/// unlicensed full adhan recordings as available sound choices.
struct PrayerSoundInfoView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                VStack(alignment: .leading, spacing: 10) {
                    Label("الصوت المتاح حاليًا", systemImage: "speaker.wave.2")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WaqarPalette.sand)
                    Text("صوت إشعار النظام")
                        .font(.title2.bold())
                    Text("يستخدم وقار صوت إشعارات iOS؛ لا يشغّل الإشعار أذانًا كاملًا.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(LinearGradient(colors: [WaqarPalette.forest, WaqarPalette.forestDeep],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 22))

                NavigationLink {
                    NotificationSettingsView()
                } label: {
                    PrayerSettingsRouteRow(
                        title: "إعدادات التنبيهات",
                        detail: "تحكّم في الأذان والإقامة وتوقيت الإشعارات",
                        symbol: "bell")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.soundNotifications")

                PrayerSettingsInfoPanel(
                    title: "التلاوات الصوتية للأذان",
                    bodyText: "التسجيلات المفضلة لناصر القطامي وياسر الدوسري ليست متاحة للإشعارات حتى يكتمل توثيق حقوق الاستخدام. لن يعرض وقار خيار تشغيل غير متاح.",
                    symbol: "checkmark.shield")
            }
            .padding(16)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("صوت الأذان")
        .navigationBarTitleDisplayMode(.inline)
    }
}
