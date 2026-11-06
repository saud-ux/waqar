import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// More tab, design «ج — اليوم الهجري» (D24, 2026-11-03): the Hijri date as a calendar leaf (D25) that
/// opens the Umm al-Qura calendar; the real settings follow as one compact list; features not built
/// yet stay marked «قريبًا» (spec §22).
struct MoreScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var router: WaqarRouter
    @AppStorage(WaqarAppearance.key) private var appearance = WaqarAppearance.system.rawValue
    private typealias P = WaqarHorizonPalette

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("المزيد")
                        .font(.largeTitle.weight(.bold))
                        .padding(.horizontal, 4)
                        .accessibilityAddTraits(.isHeader)
                    WaqarCalendarLeaf()
                        .zIndex(1)
                    settings
                    comingSoon
                    privacy
                    if let message = session.errorMessage {
                        Label(message, systemImage: "exclamationmark.triangle")
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .waqarHorizonCard(radius: 20)
                    }
                    Text("الإصدار \(appVersion)")
                        .font(.footnote).foregroundStyle(P.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                        .accessibilityIdentifier("more.version")
                }
                .foregroundStyle(P.ink)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(P.page.ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0).background(P.page).accessibilityHidden(true)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $router.showPrayerTimes) {
                PrayerScreen(embedded: true)
            }
        }
    }

    // MARK: - Settings

    private var settings: some View {
        VStack(spacing: 0) {
            // The prayer screen (times, «أُدّيت») opens from here since the Home shortcut was removed.
            NavigationLink { PrayerScreen(embedded: true) } label: {
                row("مواقيت الصلاة", detail: "صلوات اليوم وتسجيل الأداء", symbol: "clock.fill", tint: P.accent)
            }
            .accessibilityIdentifier("more.prayerTimes")
            divider
            NavigationLink { PrayerSettingsView() } label: {
                row("الصلاة والموقع", detail: session.city ?? "لم يُحدّد الموقع بعد",
                    symbol: "location.fill", tint: P.accent)
            }
            .accessibilityIdentifier("more.prayerSettings")
            divider
            NavigationLink { NotificationSettingsView() } label: {
                row("الإشعارات", detail: notificationStatus, symbol: "bell.badge.fill", tint: Color(hex: 0xB5873F))
            }
            .accessibilityIdentifier("more.notifications")
            divider
            // D31: appearance; the dark palette is «فحمي دافئ».
            Menu {
                Picker("المظهر", selection: $appearance) {
                    ForEach(WaqarAppearance.allCases) { option in
                        Text(option.title).tag(option.rawValue)
                    }
                }
            } label: {
                row("المظهر", detail: (WaqarAppearance(rawValue: appearance) ?? .system).title,
                    symbol: "circle.lefthalf.filled", tint: Color(hex: 0x5C5246))
            }
            .accessibilityIdentifier("more.appearance")
            divider
            NavigationLink { SourcesView() } label: {
                row("المصادر والتراخيص", detail: "القرآن، الأذكار، المدن والخطوط",
                    symbol: "doc.text.magnifyingglass", tint: Color(hex: 0x4F6F8F))
            }
            .accessibilityIdentifier("more.sources")
        }
        .buttonStyle(.plain)
        .waqarHorizonCard(radius: 22)
    }

    private var comingSoon: some View {
        VStack(spacing: 0) {
            // D30: Ramadan is available all year (a countdown before the month, the board during it).
            NavigationLink { RamadanScreen() } label: {
                row("رمضان", detail: ramadanDetail, symbol: "moon.stars.fill", tint: Color(hex: 0x2B4E66))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("more.ramadan")
            divider
            row("المساجد القريبة", detail: "بحث حقيقي بالموقع أو المدينة", symbol: "building.columns.fill",
                tint: Color(hex: 0x8A9A94), soon: true)
                .accessibilityElement(children: .combine)
        }
        .waqarHorizonCard(radius: 22)
    }

    private var privacy: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.title3)
                .foregroundStyle(P.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("بياناتك على جهازك فقط").font(.subheadline.weight(.semibold))
                Text("متابعة القرآن والختمة والصلاة تُحفظ على جهازك. لا حساب ولا إعلانات ولا تتبّع.")
                    .font(.footnote)
                    .foregroundStyle(P.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(P.soft, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var divider: some View { Divider().padding(.leading, 64) }

    private func row(_ title: String, detail: String, symbol: String, tint: Color, soon: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(tint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(P.muted)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            if soon {
                Text("قريبًا")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(P.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(P.soft, in: Capsule())
            } else {
                Image(systemName: "chevron.left")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(P.muted)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(P.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private var ramadanDetail: String {
        let zone = session.currentTimeZone
        if let ramadan = WaqarRamadan.day(now: .now, timeZone: zone) {
            return "اليوم \(WaqarArabic.digits(ramadan.day)) · عدّاد الإفطار وورد اليوم"
        }
        guard let until = WaqarRamadan.untilRamadan(now: .now, timeZone: zone) else { return "عدّاد الإفطار وخطة الختمة" }
        return "رمضان \(WaqarHijriCalendar.distance(until.days)) · خطة الختمة"
    }

    private var notificationStatus: String {
        switch session.notificationAuthorization {
        case .notDetermined: return "لم يُطلب الإذن بعد"
        case .denied: return "متوقفة من إعدادات iOS"
        default: return "مسموح · المجدول الآن: \(WaqarArabic.digits(session.scheduledNoticeCount))"
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return WaqarArabic.digits("\(version) (\(build))")
    }
}
