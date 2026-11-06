import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// Owner-approved prayer-settings design 05, refined to the final three-screen reference.
/// Overview contains six UNIQUE entrances. Current values and today's schedule are READ-ONLY
/// previews, not a duplicated list of the same actions or unapproved settings.
struct PrayerSettingsView: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.dynamicTypeSize) private var typeSize

    private let columnGap: CGFloat = 10
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: columnGap),
              count: typeSize.isAccessibilitySize ? 1 : 3)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PrayerSettingsCurrentHero()
                    .accessibilityIdentifier("settings.placeSummary")

                LazyVGrid(columns: columns, spacing: 10) {
                    NavigationLink {
                        PrayerLocationSettingsView()
                    } label: {
                        shortcut("الموقع", symbol: "mappin.and.ellipse", detail: "المدينة والمنطقة")
                    }
                    .accessibilityIdentifier("settings.location")

                    NavigationLink {
                        PrayerTimesSettingsView()
                    } label: {
                        shortcut("مواقيت الصلاة", symbol: "clock", detail: "الحساب والمواقيت")
                    }
                    .accessibilityIdentifier("settings.prayerTimes")

                    NavigationLink {
                        NotificationSettingsView()
                    } label: {
                        shortcut("التنبيهات", symbol: "bell", detail: "الأذان والإقامة")
                    }
                    .accessibilityIdentifier("settings.notifications")

                    NavigationLink {
                        PrayerFocusGuideView()
                    } label: {
                        shortcut("وضع التركيز", symbol: "moon.stars", detail: "الهدوء وقت الصلاة")
                    }
                    .accessibilityIdentifier("settings.focus")

                    NavigationLink {
                        PrayerSoundInfoView()
                    } label: {
                        shortcut("صوت الأذان", symbol: "speaker.wave.2", detail: "الصوت المتاح")
                    }
                    .accessibilityIdentifier("settings.sound")

                    NavigationLink {
                        PrayerAdvancedSettingsView()
                    } label: {
                        shortcut("إعدادات متقدمة", symbol: "slider.horizontal.3", detail: "الإقامة والدقة")
                    }
                    .accessibilityIdentifier("settings.advanced")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.shortcuts")

                PrayerSettingsTodayPreview()
                    .accessibilityIdentifier("settings.todayPreview")
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("إعدادات الصلاة")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func shortcut(_ name: String, symbol: String, detail: String) -> some View {
        VStack(spacing: 9) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .regular))
                .foregroundStyle(WaqarPalette.forest)
                .frame(height: 34)
                .accessibilityHidden(true)
            Text(name)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.72)
                .multilineTextAlignment(.center)
            Text(detail)
                .font(.system(size: 10))
                .foregroundStyle(WaqarPalette.muted)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(WaqarPalette.ink)
        .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize ? 112 : 105)
        .padding(.horizontal, 5)
        .padding(.vertical, 7)
        .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20)
            .stroke(WaqarPalette.sand.opacity(0.47), lineWidth: 0.7))
        .shadow(color: WaqarPalette.forestDeep.opacity(0.07), radius: 8, y: 4)
        .contentShape(RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// A calm mosque panorama and a truthful snapshot of the currently saved settings.
/// It has no competing navigation buttons: all navigation lives in the six tiles below.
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
        ZStack(alignment: .bottom) {
            WaqarSkyline()
                .frame(height: 232)
            LinearGradient(
                colors: [.clear, WaqarPalette.forestDeep.opacity(0.15),
                         WaqarPalette.forestDeep.opacity(0.95)],
                startPoint: .top, endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 8) {
                Label("إعداداتك الحالية", systemImage: "checkmark.seal")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WaqarPalette.sand)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(session.city ?? "حدّد المدينة")
                        .font(.title3.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    Text(locationDetail)
                        .font(.caption2)
                        .lineLimit(1)
                }
                HStack(spacing: 6) {
                    Image(systemName: "slider.horizontal.3")
                    Text(calculation).lineLimit(2)
                }
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.88))
            }
            .foregroundStyle(.white)
            .padding(17)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WaqarPalette.forestDeep.opacity(0.62))
        }
        .frame(height: 232)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(WaqarPalette.sand.opacity(0.6)))
        .shadow(color: WaqarPalette.forestDeep.opacity(0.14), radius: 12, y: 6)
        .accessibilityElement(children: .combine)
    }
}

/// Actual, calculated times only. No fixed example values and no second clickable
/// «مواقيت الصلاة» destination: this is a quiet non-interactive preview.
private struct PrayerSettingsTodayPreview: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "calendar")
                Text("معاينة اليوم")
                    .font(.headline)
                Spacer(minLength: 0)
                Text(session.city ?? "دون مدينة")
                    .font(.caption)
                    .lineLimit(1)
            }
            .foregroundStyle(.white)

            if let day = session.today {
                let prayers = WaqarPrayer.allCases
                if typeSize.isAccessibilitySize {
                    VStack(spacing: 9) {
                        ForEach(prayers, id: \.self) { prayer in
                            HStack {
                                Text(prayer.arabicName)
                                Spacer()
                                if let time = day.times[prayer] {
                                    Text(WaqarDates.time(time, timeZone: session.currentTimeZone))
                                }
                            }
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(WaqarPalette.ink)
                    .padding(15)
                    .background(WaqarPalette.cream, in: RoundedRectangle(cornerRadius: 17))
                } else {
                    HStack(spacing: 5) {
                        ForEach(prayers, id: \.self) { prayer in
                            VStack(spacing: 7) {
                                Text(prayer.arabicName)
                                    .font(.caption2.weight(.semibold))
                                Image(systemName: (prayer == .fajr || prayer == .isha) ? "moon" : "sun.max")
                                    .font(.system(size: 16))
                                    .foregroundStyle(WaqarPalette.forest)
                                if let time = day.times[prayer] {
                                    Text(WaqarDates.time(time, timeZone: session.currentTimeZone))
                                        .font(.system(size: 10, weight: .semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                }
                            }
                            .foregroundStyle(WaqarPalette.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .padding(.horizontal, 2)
                            .background(WaqarPalette.cream,
                                        in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        }
                    }
                }
            } else {
                Text("ستظهر مواقيت اليوم بعد تحديد المدينة وطريقة الحساب.")
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 10)
            }
            Text("الأوقات محسوبة لموقعك وطريقة الحساب المحفوظة، وليست مواعيد إقامة المساجد.")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background {
            ZStack(alignment: .bottomTrailing) {
                LinearGradient(colors: [WaqarPalette.forest, WaqarPalette.forestDeep],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                WaqarMosqueSilhouette(minaretHeights: [55, 38],
                                      trailingMinaretHeights: [62, 44],
                                      domeWidth: 86, domeHeight: 86, spacing: 11)
                    .foregroundStyle(WaqarPalette.sage.opacity(0.16))
                    .frame(width: 230, height: 110)
                    .accessibilityHidden(true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
