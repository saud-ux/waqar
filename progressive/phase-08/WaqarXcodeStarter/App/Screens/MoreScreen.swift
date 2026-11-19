import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// More tab, layout «أ — مجموعات مرتبة» of docs/design-proposals/2026-11-10-more/ (owner,
/// 2026-11-10, D51): the calendar leaf stays exactly as it is; below it the rows are grouped under
/// «الصلاة», «المواسم والأماكن» and «التطبيق», with coloured icons, a working link to the nearby
/// mosques, and the appearance as a segmented choice on the page itself. It develops:
/// More tab, design «ج — اليوم الهجري» (D24, 2026-11-03): the Hijri date as a calendar leaf (D25) that
/// opens the Umm al-Qura calendar; the real settings follow as one compact list; features not built
/// yet stay marked «قريبًا» (spec §22).
struct MoreScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var router: WaqarRouter
    @AppStorage(WaqarAppearance.key) private var appearance = WaqarAppearance.system.rawValue
    @AppStorage(WaqarUmrahProgress.storageKey) private var umrahProgress = WaqarUmrahProgress().rawValue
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
                    sectionTitle("الصلاة")
                    prayerGroup
                    sectionTitle("المواسم والأماكن")
                    seasonsGroup
                    sectionTitle("التطبيق")
                    appearanceCard
                    appGroup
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

    // MARK: - Groups

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(P.muted)
            .padding(.horizontal, 6)
            .padding(.top, 4)
            .padding(.bottom, -6)
            .accessibilityAddTraits(.isHeader)
    }

    /// The prayer settings list, shown here directly (owner, 2026-11-19, D68) instead of behind a
    /// «الصلاة والموقع» page; one row per destination, so «الإشعارات»/«التنبيهات» and the two
    /// «مواقيت الصلاة» entries are no longer listed twice.
    private var prayerGroup: some View {
        VStack(spacing: 0) {
            // The prayer screen (times, «أُدّيت») opens from here since the Home shortcut was removed.
            NavigationLink { PrayerScreen(embedded: true) } label: {
                row("مواقيت الصلاة", detail: "صلوات اليوم وتسجيل الأداء", symbol: "clock.fill",
                    top: 0xD6A954, bottom: 0xA5742C)
            }
            .accessibilityIdentifier("more.prayerTimes")
            divider
            NavigationLink { PrayerLocationSettingsView() } label: {
                row("الموقع", detail: locationDetail, symbol: "mappin.and.ellipse",
                    top: 0x3F8A63, bottom: 0x1F4A35)
            }
            .accessibilityIdentifier("settings.location")
            divider
            NavigationLink { NotificationSettingsView() } label: {
                row("التنبيهات", detail: notificationStatus, symbol: "bell.fill",
                    top: 0xE0858A, bottom: 0xB04E63)
            }
            .accessibilityIdentifier("more.notifications")
            divider
            NavigationLink { PrayerFocusGuideView() } label: {
                row("وضع التركيز", detail: "إرشادات الهدوء وقت الصلاة", symbol: "moon.stars",
                    top: 0x5B5FA3, bottom: 0x2D2F66)
            }
            .accessibilityIdentifier("settings.focus")
            divider
            NavigationLink { PrayerSoundInfoView() } label: {
                row("صوت الأذان", detail: session.adhanSound.arabicName, symbol: "speaker.wave.2",
                    top: 0x58B0AC, bottom: 0x27727A)
            }
            .accessibilityIdentifier("settings.sound")
            divider
            NavigationLink { PrayerAdvancedSettingsView() } label: {
                row("إعدادات متقدمة", detail: calculationDetail + " · الإقامة", symbol: "slider.horizontal.3",
                    top: 0xC39A72, bottom: 0x87592F)
            }
            .accessibilityIdentifier("settings.advanced")
        }
        .buttonStyle(.plain)
        .waqarHorizonCard(radius: 22)
    }

    private var seasonsGroup: some View {
        VStack(spacing: 0) {
            // D30: Ramadan is available all year (a countdown before the month, the board during it).
            NavigationLink { RamadanScreen() } label: {
                row("رمضان", detail: ramadanDetail, symbol: "moon.stars.fill",
                    top: 0x5B5FA3, bottom: 0x2D2F66)
            }
            .accessibilityIdentifier("more.ramadan")
            divider
            // D61: the Umrah steps with the tawaf and sa'i round counter.
            NavigationLink { UmrahScreen() } label: {
                row("العمرة", detail: umrahDetail, symbol: "figure.walk",
                    top: 0xD6A954, bottom: 0xA5742C)
            }
            .accessibilityIdentifier("more.umrah")
            divider
            // The page exists and already opens from Home, so it is a real link here too.
            NavigationLink { WaqarNearbyMosquesView() } label: {
                row("المساجد القريبة", detail: "بحث بالموقع أو المدينة", symbol: "building.columns.fill",
                    top: 0x58B0AC, bottom: 0x27727A)
            }
            .accessibilityIdentifier("more.mosques")
        }
        .buttonStyle(.plain)
        .waqarHorizonCard(radius: 22)
    }

    /// D31: «تلقائي · فاتح · داكن», chosen on the page; the dark palette is «فحمي دافئ».
    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                icon("circle.lefthalf.filled", top: 0xC39A72, bottom: 0x87592F)
                Text("المظهر")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(P.ink)
            }
            Picker("المظهر", selection: $appearance) {
                ForEach(WaqarAppearance.allCases) { option in
                    Text(option.title).tag(option.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("more.appearance")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .waqarHorizonCard(radius: 22)
    }

    private var appGroup: some View {
        NavigationLink { SourcesView() } label: {
            row("الحقوق والتراخيص", detail: "القرآن، التلاوات، الأذكار، المدن والخطوط",
                symbol: "doc.text.fill", top: 0x58B0AC, bottom: 0x27727A)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("more.sources")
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

    private func icon(_ symbol: String, top: UInt32, bottom: UInt32) -> some View {
        Image(systemName: symbol)
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.white)
            .frame(width: 38, height: 38)
            .background(LinearGradient(colors: [Color(hex: top), Color(hex: bottom)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)
    }

    private func row(_ title: String, detail: String, symbol: String, top: UInt32, bottom: UInt32) -> some View {
        HStack(spacing: 12) {
            icon(symbol, top: top, bottom: bottom)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(P.muted)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.left")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(P.muted)
                .accessibilityHidden(true)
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

    /// The saved Umrah position, so the row says where a tap resumes.
    private var umrahDetail: String {
        let progress = WaqarUmrahProgress(rawValue: umrahProgress) ?? WaqarUmrahProgress()
        if progress.finished { return "تمّت العمرة" }
        if progress == WaqarUmrahProgress() { return "خطوات العمرة وعدّاد أشواط الطواف والسعي" }
        if let round = progress.currentRound {
            return "\(progress.step.fullName) · الشوط \(WaqarArabic.digits(round)) من 7"
        }
        return "متابعة: \(progress.step.fullName)"
    }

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
