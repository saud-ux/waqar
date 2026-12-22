import PassKit
import SwiftUI
import WidgetKit
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords

/// More tab, layout «أ — مجموعات مرتبة» of docs/design-proposals/2026-11-10-more/ (owner,
/// 2026-11-10, D51): the calendar leaf stays exactly as it is; below it the rows are grouped under
/// «الصلاة», «المواسم والأماكن» and «التطبيق», with coloured icons, and the appearance as a segmented
/// choice on the page itself (the nearby-mosques link was removed in D144). It develops:
/// More tab, design «ج — اليوم الهجري» (D24, 2026-11-03): the Hijri date as a calendar leaf (D25) that
/// opens the Umm al-Qura calendar; the real settings follow as one compact list; features not built
/// yet stay marked «قريبًا» (spec §22).
struct MoreScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var router: WaqarRouter
    @AppStorage(WaqarAppearance.key) private var appearance = WaqarAppearance.system.rawValue
    @AppStorage(WaqarUmrahProgress.storageKey) private var umrahProgress = WaqarUmrahProgress().rawValue
    /// D206: saved in the App Group, where the widget extension reads it.
    @AppStorage(WaqarLockWidgetTextSize.storageKey, store: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
    private var lockWidgetTextSize = WaqarLockWidgetTextSize.standard.rawValue
    /// D240: the control panel can hide the «بطاقات للمشاركة» row.
    @ObservedObject private var panel = WaqarPanel.shared
    private typealias P = WaqarHorizonPalette

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(tr("المزيد"))
                        .font(.largeTitle.weight(.bold))
                        .padding(.horizontal, 4)
                        .accessibilityAddTraits(.isHeader)
                    WaqarCalendarLeaf()
                        .zIndex(1)
                    sectionTitle(tr("الصلاة"))
                    prayerGroup
                    sectionTitle(tr("المواسم والأماكن"))
                    seasonsGroup
                    sectionTitle(tr("التطبيق"))
                    // Owner, 2026-11-26 (D145): «بطاقات للمشاركة» comes first, above «المظهر».
                    shareCardsCard
                    // D215: the app's language, right before «المظهر».
                    WaqarLanguageCard { icon("globe", top: 0x7C8FB5, bottom: 0x4A5C86) }
                    appearanceCard
                    // D206 (owner, 2026-12-08): the Lock Screen widgets' text size, right under «المظهر».
                    lockWidgetTextCard
                    // D92 (owner, 2026-11-25): beta feedback, sent from the page itself,
                    // between «المظهر» and «الحقوق والتراخيص».
                    WaqarFeedbackCard()
                    appGroup
                    if let message = session.errorMessage {
                        Label(message, systemImage: "exclamationmark.triangle")
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .waqarHorizonCard(radius: 20)
                    }
                    Text(tr("الإصدار {}", appVersion))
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
            .scrollDismissesKeyboard(.interactively)
            .background(P.page.ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0).background(P.page).accessibilityHidden(true)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $router.showPrayerTimes) {
                PrayerTimesSettingsView()
            }
            .navigationDestination(item: $router.shareRequest) { request in
                WaqarShareScreen(initialKind: request.kind, pinned: request.pinned)
            }
            .navigationDestination(isPresented: $router.showMyFeedback) {
                WaqarMyFeedbackView()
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
    /// «الصلاة والموقع» page; one row per destination. «وضع التركيز» and «إعدادات متقدمة» were then
    /// removed (owner, 2026-11-19, D69): iqama is set from «التنبيهات», and the calculation method
    /// from the prayer screen's «اختر طريقة الحساب» card when one must be chosen.
    private var prayerGroup: some View {
        VStack(spacing: 0) {
            // Today's times with the sunnah rawatib (owner, 2026-11-19, D71; replaces the «أُدّيت» screen).
            NavigationLink { PrayerTimesSettingsView() } label: {
                row(tr("مواقيت الصلاة"), detail: tr("أوقات اليوم والسنن الرواتب"), symbol: "clock.fill",
                    top: 0xD6A954, bottom: 0xA5742C)
            }
            .accessibilityIdentifier("more.prayerTimes")
            divider
            NavigationLink { PrayerLocationSettingsView() } label: {
                row(tr("الموقع"), detail: locationDetail, symbol: "mappin.and.ellipse",
                    top: 0x3F8A63, bottom: 0x1F4A35)
            }
            .accessibilityIdentifier("settings.location")
            divider
            NavigationLink { NotificationSettingsView() } label: {
                row(tr("التنبيهات"), detail: notificationStatus, symbol: "bell.fill",
                    top: 0xE0858A, bottom: 0xB04E63)
            }
            .accessibilityIdentifier("more.notifications")
            divider
            NavigationLink { PrayerSoundInfoView() } label: {
                row(tr("صوت الأذان"), detail: session.adhanSound.title, symbol: "speaker.wave.2",
                    top: 0x58B0AC, bottom: 0x27727A)
            }
            .accessibilityIdentifier("settings.sound")
        }
        .buttonStyle(.plain)
        .waqarHorizonCard(radius: 22)
    }

    private var seasonsGroup: some View {
        VStack(spacing: 0) {
            // D30: Ramadan is available all year (a countdown before the month, the board during it).
            NavigationLink { RamadanScreen() } label: {
                row(tr("رمضان"), detail: ramadanDetail, symbol: "moon.stars.fill",
                    top: 0x5B5FA3, bottom: 0x2D2F66)
            }
            .accessibilityIdentifier("more.ramadan")
            divider
            // D61: the Umrah steps with the tawaf and sa'i round counter.
            NavigationLink { UmrahScreen() } label: {
                row(tr("العمرة"), detail: umrahDetail, symbol: "figure.walk",
                    top: 0xD6A954, bottom: 0xA5742C)
            }
            .accessibilityIdentifier("more.umrah")
        }
        .buttonStyle(.plain)
        .waqarHorizonCard(radius: 22)
    }

    /// D31, D129: «تلقائي · فاتح · داكن · زيتوني», chosen on the page; «داكن» is «فحمي دافئ», «زيتوني» the olive night.
    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                icon("circle.lefthalf.filled", top: 0xC39A72, bottom: 0x87592F)
                Text(tr("المظهر"))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(P.ink)
            }
            // D231: the change fades softly, «تلاشي هادئ» (the old look fades away over the new one).
            Picker(tr("المظهر"), selection: Binding(get: { appearance }, set: { new in
                WaqarAppearanceTransition.change(from: appearance, to: new) {
                    WaqarAppearance.willChoose(new)
                    appearance = new
                }
            })) {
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

    /// D206 (owner, 2026-12-08, «اعتمد 1»): one text size for every Waqar widget on the Lock Screen,
    /// «صغير · متوسط · كبير»; «كبير» is today's size (D199). A change redraws the widgets at once.
    private var lockWidgetTextCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                icon("textformat.size", top: 0x7C8FB5, bottom: 0x4A5C86)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("خط ويدجت شاشة القفل"))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(P.ink)
                    Text(tr("لكل ويدجتات وقار على شاشة القفل"))
                        .font(.caption)
                        .foregroundStyle(P.muted)
                }
            }
            Picker(tr("خط ويدجت شاشة القفل"), selection: Binding(
                get: { WaqarLockWidgetTextSize(rawValue: lockWidgetTextSize) ?? .standard },
                set: { new in
                    guard new.rawValue != lockWidgetTextSize else { return }
                    lockWidgetTextSize = new.rawValue
                    WidgetCenter.shared.reloadAllTimelines()
                })) {
                ForEach(WaqarLockWidgetTextSize.allCases) { size in
                    Text(size.title).tag(size)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("more.lockWidgetTextSize")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .waqarHorizonCard(radius: 22)
    }

    /// D101: story cards of an ayah, dua or dhikr on the owner's photo templates. D240: the control panel can
    /// hide that row (the share page still opens from Home and the Friday reminder); with nothing left, no card.
    @ViewBuilder private var shareCardsCard: some View {
        let sharing = panel.config.isOn(WaqarAppConfig.moreShareCards)
        let wallet = PKAddPassesViewController.canAddPasses()
        if sharing || wallet {
            VStack(spacing: 0) {
                if sharing {
                    NavigationLink { WaqarShareScreen() } label: {
                        row(tr("بطاقات للمشاركة"), detail: tr("آية أو دعاء أو ذكر بصورة للستوري"), symbol: "square.and.arrow.up.fill",
                            top: 0xE0858A, bottom: 0xB04E63)
                    }
                    .accessibilityIdentifier("more.shareCards")
                }
                // D187: the seven adhkar cards for Apple Wallet, where this phone can add passes.
                if wallet {
                    if sharing { divider }
                    NavigationLink { WaqarWalletCardsScreen() } label: {
                        row(tr("بطاقات المحفظة"), detail: tr("أذكار على بطاقات في Apple Wallet"), symbol: "wallet.pass.fill",
                            top: 0x2F7A66, bottom: 0x0A5D4D)
                    }
                    .accessibilityIdentifier("more.walletCards")
                }
            }
            .buttonStyle(.plain)
            .waqarHorizonCard(radius: 22)
        }
    }

    private var appGroup: some View {
        VStack(spacing: 0) {
            NavigationLink { SourcesView() } label: {
                row(tr("الحقوق والتراخيص"), detail: tr("القرآن، التلاوات، الأذكار، المدن والخطوط"),
                    symbol: "doc.text.fill", top: 0x58B0AC, bottom: 0x27727A)
            }
            .accessibilityIdentifier("more.sources")
        }
        .buttonStyle(.plain)
        .waqarHorizonCard(radius: 22)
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
            Image(systemName: "chevron.forward")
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
            return tr("اليوم {} · عدّاد الإفطار وورد اليوم", WaqarArabic.digits(ramadan.day))
        }
        guard let until = WaqarRamadan.untilRamadan(now: .now, timeZone: zone) else { return tr("عدّاد الإفطار وخطة الختمة") }
        return tr("رمضان {} · خطة الختمة", WaqarHijriCalendar.distance(until.days))
    }

    /// The saved Umrah position, so the row says where a tap resumes.
    private var umrahDetail: String {
        let progress = WaqarUmrahProgress(rawValue: umrahProgress) ?? WaqarUmrahProgress()
        if progress.finished { return tr("تمّت العمرة") }
        if progress == WaqarUmrahProgress() { return tr("خطوات العمرة وعدّاد أشواط الطواف والسعي") }
        if let round = progress.currentRound {
            return tr("{} · الشوط {} من 7", progress.step.fullName, WaqarArabic.digits(round))
        }
        return tr("متابعة: {}", progress.step.fullName)
    }

    private var locationDetail: String {
        guard let city = session.city else { return tr("لم يُحدّد الموقع بعد") }
        return city + " · " + (session.locationMode == .automatic ? tr("تلقائي") : tr("مدينة مختارة"))
    }

    private var notificationStatus: String {
        switch session.notificationAuthorization {
        case .notDetermined: return tr("لم يُطلب الإذن بعد")
        case .denied: return tr("متوقفة من إعدادات iOS")
        default: return tr("مسموح · المجدول الآن: {}", WaqarArabic.digits(session.scheduledNoticeCount))
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return WaqarArabic.digits("\(version) (\(build))")
    }
}
