import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// Prayer settings, option «ب — قائمة ملوّنة» of docs/design-proposals/2026-11-10-prayer-settings/
/// (owner, 2026-11-10, D49; replaces the tile layout of D44). A compact summary of the saved
/// settings, the six UNIQUE entrances as one list with coloured icons and each one's current
/// value, and today's real times as a quiet READ-ONLY strip. No setting is added or duplicated.
struct PrayerSettingsView: View {
    @EnvironmentObject private var session: WaqarSession
    private typealias P = WaqarHorizonPalette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PrayerSettingsCurrentHero()
                    .accessibilityIdentifier("settings.placeSummary")

                VStack(spacing: 0) {
                    NavigationLink { PrayerLocationSettingsView() } label: {
                        row("الموقع", detail: locationDetail, symbol: "mappin.and.ellipse", top: 0x3F8A63, bottom: 0x1F4A35)
                    }
                    .accessibilityIdentifier("settings.location")
                    divider
                    NavigationLink { PrayerTimesSettingsView() } label: {
                        row("مواقيت الصلاة", detail: "أوقات اليوم والصلاة الحالية", symbol: "clock", top: 0xD6A954, bottom: 0xA5742C)
                    }
                    .accessibilityIdentifier("settings.prayerTimes")
                    divider
                    NavigationLink { NotificationSettingsView() } label: {
                        row("التنبيهات", detail: notificationDetail, symbol: "bell", top: 0xE0858A, bottom: 0xB04E63)
                    }
                    .accessibilityIdentifier("settings.notifications")
                    divider
                    NavigationLink { PrayerFocusGuideView() } label: {
                        row("وضع التركيز", detail: "إرشادات الهدوء وقت الصلاة", symbol: "moon.stars", top: 0x5B5FA3, bottom: 0x2D2F66)
                    }
                    .accessibilityIdentifier("settings.focus")
                    divider
                    NavigationLink { PrayerSoundInfoView() } label: {
                        row("صوت الأذان", detail: session.adhanSound.arabicName, symbol: "speaker.wave.2", top: 0x58B0AC, bottom: 0x27727A)
                    }
                    .accessibilityIdentifier("settings.sound")
                    divider
                    NavigationLink { PrayerAdvancedSettingsView() } label: {
                        row("إعدادات متقدمة", detail: calculationDetail + " · الإقامة", symbol: "slider.horizontal.3", top: 0xC39A72, bottom: 0x87592F)
                    }
                    .accessibilityIdentifier("settings.advanced")
                }
                .buttonStyle(.plain)
                .background(P.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .shadow(color: P.shadow.opacity(0.05), radius: 1, y: 1)
                .shadow(color: P.shadow.opacity(0.08), radius: 12, y: 6)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("settings.shortcuts")

                PrayerSettingsTodayPreview()
                    .accessibilityIdentifier("settings.todayPreview")
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle("إعدادات الصلاة")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var divider: some View { Divider().overlay(P.track).padding(.leading, 68) }

    /// One entrance: a coloured icon, the name, the value saved now, and a chevron.
    private func row(_ name: String, detail: String, symbol: String, top: UInt32, bottom: UInt32) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: 42, height: 42)
                .background(LinearGradient(colors: [Color(hex: top), Color(hex: bottom)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(P.ink)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(P.muted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.left")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(P.muted)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Current values (read from the saved settings; nothing is invented)

    private var locationDetail: String {
        guard let city = session.city else { return "لم يُحدّد الموقع بعد" }
        return city + " · " + (session.locationMode == .automatic ? "تلقائي" : "مدينة مختارة")
    }

    private var calculationDetail: String {
        switch session.methodResolution {
        case .resolved(let method, _): return method.arabicName
        case .needsUserChoice: return "يلزم اختيار طريقة الحساب"
        }
    }

    private var notificationDetail: String {
        switch session.notificationAuthorization {
        case .notDetermined: return "لم يُطلب الإذن بعد"
        case .denied: return "متوقفة من إعدادات iOS"
        default:
            let count = session.enabledNoticeKinds.count
            return count == 0 ? "لا تنبيهات مفعّلة" : "المفعّل الآن: \(count)"
        }
    }
}

/// A truthful snapshot of the currently saved settings: the city, and the method, how the place
/// was set and its time zone as tags. No navigation of its own: that lives in the list below.
private struct PrayerSettingsCurrentHero: View {
    @EnvironmentObject private var session: WaqarSession

    private var calculation: String {
        switch session.methodResolution {
        case .resolved(let method, _): return method.arabicName
        case .needsUserChoice: return "يلزم اختيار طريقة الحساب"
        }
    }

    private var locationDetail: String {
        switch session.placeStatus {
        case .notSet: return "لم يُحدّد الموقع بعد"
        case .locating: return "جارٍ تحديد الموقع"
        case .lastKnown: return "آخر موقع معروف"
        case .unavailable: return "الموقع غير متاح"
        case .resolved: return session.locationMode == .automatic ? "موقع تلقائي" : "مدينة مختارة"
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return VStack(alignment: .leading, spacing: 6) {
            Text("إعداداتك الحالية")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color(hex: 0xE3C995))
            Text(session.city ?? "حدّد المدينة")
                .font(.title.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { tags }
                VStack(alignment: .leading, spacing: 6) { tags }
            }
            .padding(.top, 2)
        }
        .foregroundStyle(Color(hex: 0xFFF8EA))
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            shape
                .fill(LinearGradient(colors: [Color(hex: 0x2B5A3C), Color(hex: 0x143524)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .topTrailing) {
                    Circle().fill(Color.white.opacity(0.07))
                        .frame(width: 150, height: 150)
                        .offset(x: 46, y: -60)
                }
                .overlay(alignment: .bottomTrailing) {
                    Circle().fill(Color.white.opacity(0.05))
                        .frame(width: 96, height: 96)
                        .offset(x: -30, y: 44)
                }
                .clipShape(shape)
        }
        .shadow(color: Color(hex: 0x143524).opacity(0.28), radius: 12, y: 6)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var tags: some View {
        tag(calculation)
        tag(locationDetail)
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .lineLimit(1)
            .padding(.horizontal, 11)
            .padding(.vertical, 4)
            .background(Color.white.opacity(0.16), in: Capsule())
    }
}

/// Actual, calculated times only. No fixed example values and no second clickable
/// «مواقيت الصلاة» destination: this is a quiet non-interactive strip.
private struct PrayerSettingsTodayPreview: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.dynamicTypeSize) private var typeSize
    private typealias P = WaqarHorizonPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("أوقات اليوم")
                .font(.headline)
                .foregroundStyle(P.ink)

            if let day = session.today {
                let prayers = WaqarPrayer.allCases
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: 8))
                    : AnyLayout(HStackLayout(spacing: 4))
                layout {
                    ForEach(prayers, id: \.self) { prayer in
                        VStack(spacing: 3) {
                            Text(prayer.arabicName)
                                .font(.caption)
                                .foregroundStyle(P.muted)
                            if let time = day.times[prayer] {
                                Text(Self.clock(time, timeZone: session.currentTimeZone))
                                    .font(WaqarBrandFont.time(size: 16, relativeTo: .body, weight: .medium,
                                                              fallback: .body.monospacedDigit().weight(.semibold)))
                                    .foregroundStyle(P.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                    .accessibilityLabel(WaqarDates.time(time, timeZone: session.currentTimeZone))
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            } else {
                Text("ستظهر مواقيت اليوم بعد تحديد المدينة وطريقة الحساب.")
                    .font(.subheadline)
                    .foregroundStyle(P.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("الأوقات محسوبة لموقعك وطريقة الحساب المحفوظة، وليست مواعيد إقامة المساجد.")
                .font(.caption2)
                .foregroundStyle(P.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(P.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: P.shadow.opacity(0.08), radius: 12, y: 6)
    }

    /// «2:44» without the day-period marker, to fit five times in one row.
    private static func clock(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = timeZone
        formatter.dateFormat = "h:mm"
        return formatter.string(from: date)
    }
}
