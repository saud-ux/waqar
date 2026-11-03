import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// Prayer tab (approved reference 04). Times appear only when computed for a real place in that
/// place's own time zone. The tracker records only "performed" (أُدّيت) for the five obligatory
/// prayers per local day; sunrise is a time marker with no tracker.
struct PrayerScreen: View {
    @EnvironmentObject private var session: WaqarSession
    /// Since D23 the screen is pushed from Home («المواقيت»), under the navigation bar's title.
    var embedded = false

    var body: some View {
        WaqarPage(embedded: embedded) {
            if !embedded { WaqarHeaderBanner(title: "الصلاة") }
            locationCard
            if needsMethodChoice { methodCard }
            WaqarNextPrayerCard(next: session.upcoming, timeZone: session.currentTimeZone,
                                emptyMessage: WaqarPrayerEmptyMessage.text(for: session))
            WaqarSectionTitle(title: "مواقيت اليوم")
            VStack(spacing: 8) {
                ForEach(session.dayTimeEntries()) { entry in row(entry) }
            }
            Text("أُدّيت اليوم: \(WaqarArabic.digits(session.performedTodayCount)) من ٥")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WaqarPalette.ink)
                .accessibilityIdentifier("prayer.performedSummary")
            NavigationLink { QiblaScreen() } label: {
                WaqarSurface {
                    HStack(spacing: 12) {
                        Image(systemName: "location.north.circle.fill")
                            .font(.title2)
                            .foregroundStyle(WaqarPalette.forest)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("القبلة").font(.headline)
                            Text("عرض البوصلة واتجاه القبلة من موقعك")
                                .font(.caption).foregroundStyle(WaqarPalette.muted)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.left")
                            .foregroundStyle(WaqarPalette.muted)
                    }
                    .foregroundStyle(WaqarPalette.ink)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("prayer.qibla")
        }
        .navigationTitle(embedded ? "مواقيت الصلاة" : "")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var locationCard: some View {
        WaqarSurface {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Label(session.city ?? "لم تُحدّد المدينة", systemImage: "location.fill")
                        .font(.title3.weight(.bold))
                        .accessibilityIdentifier("prayer.city")
                    Spacer(minLength: 8)
                    NavigationLink { PrayerSettingsView() } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.title3)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("إعدادات الصلاة")
                    .accessibilityIdentifier("prayer.settings")
                }
                Label(WaqarDates.hijriToday(timeZone: session.currentTimeZone), systemImage: "calendar")
                    .font(.footnote).foregroundStyle(WaqarPalette.muted)
                if let line = methodLine {
                    Text(line)
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("prayer.methodLine")
                }
                if session.highLatitudeApproximation {
                    Label("في خط العرض هذا يُقدَّر الفجر أو العشاء بقاعدة خطوط العرض العليا، فهو تقريبي.", systemImage: "exclamationmark.circle")
                        .font(.caption).foregroundStyle(WaqarPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if session.place == nil || session.days.isEmpty {
                    ViewThatFits {
                        HStack { locationButtons }
                        VStack(alignment: .leading) { locationButtons }
                    }
                    .buttonStyle(.bordered)
                    .tint(WaqarPalette.forest)
                }
            }
            .foregroundStyle(WaqarPalette.ink)
        }
    }

    @ViewBuilder private var locationButtons: some View {
        Button("تحديد الموقع") { session.chooseLocation(allowAlways: false) }
            .accessibilityIdentifier("prayer.useLocation")
        NavigationLink("اختيار المدينة") { CityPickerView() }
            .accessibilityIdentifier("prayer.chooseCity")
    }

    private var needsMethodChoice: Bool {
        guard session.place != nil, case .needsUserChoice = session.methodResolution else { return false }
        return true
    }

    private var methodCard: some View {
        NavigationLink { PrayerSettingsView() } label: {
            WaqarSurface {
                VStack(alignment: .leading, spacing: 6) {
                    Label("اختر طريقة الحساب", systemImage: "list.bullet.rectangle").font(.headline)
                    Text("خارج المملكة لا يفترض وقار طريقة حساب. اختر الطريقة المعتمدة في بلدك لعرض المواقيت.")
                        .font(.caption).foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(WaqarPalette.ink)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("prayer.chooseMethod")
    }

    private var methodLine: String? {
        guard case .resolved(let method, _) = session.methodResolution, !session.days.isEmpty else { return nil }
        var line = "محسوبة بطريقة " + method.arabicName
        if method == .ummAlQura {
            line += "؛ وقد تختلف عن جدول تقويم أم القرى الرسمي بدقيقة"
            if session.ramadanIshaRule { line += "، والعشاء في رمضان بعد المغرب بساعتين" }
        }
        return line + "."
    }

    private func row(_ entry: WaqarDayTimeEntry) -> some View {
        WaqarSurface(padding: 12) {
            HStack(spacing: 12) {
                Image(systemName: entry.symbol)
                    .font(.title3)
                    .foregroundStyle(entry.isNext ? WaqarPalette.forest : WaqarPalette.sage)
                    .frame(width: 30)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.name).font(.headline.weight(entry.isNext ? .bold : .semibold))
                    if let time = entry.time {
                        Text(WaqarDates.time(time, timeZone: session.currentTimeZone))
                            .font(.subheadline.monospacedDigit())
                    } else {
                        Text("غير متاح حتى تحديد الموقع")
                            .font(.caption).foregroundStyle(WaqarPalette.muted)
                    }
                    if entry.isNext {
                        WaqarStatusBadge(text: "القادمة")
                    }
                }
                Spacer(minLength: 8)
                if let prayer = entry.prayer {
                    performedButton(prayer: prayer, performed: entry.isPerformed)
                }
            }
            .foregroundStyle(WaqarPalette.ink)
        }
        .overlay(RoundedRectangle(cornerRadius: 20)
            .stroke(entry.isNext ? WaqarPalette.forest.opacity(0.55) : .clear, lineWidth: 1.5))
    }

    private func performedButton(prayer: WaqarPrayer, performed: Bool) -> some View {
        Button {
            Task { await session.setPrayerPerformed(!performed, prayer: prayer) }
        } label: {
            Label("أُدّيت", systemImage: performed ? "checkmark.circle.fill" : "circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(performed ? WaqarPalette.forest : WaqarPalette.muted)
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        // A plain String (not an interpolated LocalizedStringKey) so no bidi-isolation marks are added.
        .accessibilityLabel("أُدّيت صلاة " + prayer.arabicName)
        .accessibilityValue(performed ? "مسجّلة" : "غير مسجّلة")
        .accessibilityAddTraits(performed ? .isSelected : [])
        .accessibilityHint(performed ? "اضغط لإلغاء التسجيل" : "اضغط لتسجيل أداء الصلاة")
    }
}

/// Why no times are shown, in plain Arabic (never invented times).
enum WaqarPrayerEmptyMessage {
    @MainActor
    static func text(for session: WaqarSession) -> String {
        if session.place == nil {
            if case .unavailable(let message) = session.placeStatus { return message }
            if session.placeStatus == .locating { return "جارٍ تحديد موقعك…" }
            return "حدّد موقعك أو اختر مدينتك لعرض المواقيت الفعلية."
        }
        if case .needsUserChoice = session.methodResolution {
            return "اختر طريقة الحساب المعتمدة في بلدك من إعدادات الصلاة."
        }
        if session.calculationUnavailable {
            return "لا تُحسب مواقيت موثوقة لهذا اليوم في موقعك (الشمس لا تشرق أو لا تغرب)."
        }
        return "لا توجد مواقيت محسوبة حاليًا."
    }
}
