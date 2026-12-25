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
    @AppStorage(WaqarAppearance.key) private var appearance = WaqarAppearance.light.rawValue
    @AppStorage(WaqarUmrahProgress.storageKey) private var umrahProgress = WaqarUmrahProgress().rawValue
    /// D206: saved in the App Group, where the widget extension reads it.
    @AppStorage(WaqarLockWidgetTextSize.storageKey, store: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
    private var lockWidgetTextSize = WaqarLockWidgetTextSize.standard.rawValue
    /// D240: the control panel can hide the «بطاقات للمشاركة» row. D243: it orders, renames and hides the rows too.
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
                    // D243: the rows in the panel's order (`more_rows`); without it the app's own order below,
                    // grouped under «الصلاة», «المواسم والأماكن» and «التطبيق» as before.
                    ForEach(WaqarPanelMore.blocks(panel.config.moreRows.filter(isShown))) { block in
                        moreBlock(block)
                    }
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
            // D243: where the owner's link rows lead.
            .waqarPanelDestinations()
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

    /// D243: what the panel's switches leave in More (D240's «بطاقات للمشاركة» switch too), and Wallet only where this
    /// phone can add passes. The owner's rows show while they lead somewhere.
    private func isShown(_ row: WaqarMoreRow) -> Bool {
        let config = panel.config
        if let opens = row.opens { return opens.isOpen(in: config) }
        switch row.id {
        case "ramadan": return config.allows(WaqarPanelSwitches.ramadan)
        case "umrah": return config.allows(WaqarPanelSwitches.umrah)
        case "share_cards": return config.isOn(WaqarAppConfig.moreShareCards) && config.allows(WaqarPanelSwitches.shareCards)
        // D187: the seven adhkar cards for Apple Wallet, where this phone can add passes.
        case "wallet_cards": return config.allows(WaqarPanelSwitches.walletCards) && PKAddPassesViewController.canAddPasses()
        case "feedback": return config.allows(WaqarPanelSwitches.feedback)
        default: return true
        }
    }

    @ViewBuilder private func moreBlock(_ block: WaqarMoreBlock) -> some View {
        switch block {
        case .heading(let group):
            sectionTitle(tr(group))
        case .card(let id):
            moreCard(id)
        case .rows(let rows):
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { divider }
                    moreRow(row)
                }
            }
            .buttonStyle(.plain)
            .waqarHorizonCard(radius: 22)
        }
    }

    @ViewBuilder private func moreCard(_ id: String) -> some View {
        switch id {
        case "calendar":
            WaqarCalendarLeaf()
                .zIndex(1)
        case "language":
            // D215: the app's language, right before «المظهر».
            WaqarLanguageCard { icon("globe", top: 0x7C8FB5, bottom: 0x4A5C86) }
        case "appearance":
            appearanceCard
        case "lock_widget_text":
            // D206 (owner, 2026-12-08): the Lock Screen widgets' text size, right under «المظهر».
            lockWidgetTextCard
        case "feedback":
            // D92 (owner, 2026-11-25): beta feedback, sent from the page itself,
            // between «المظهر» and «الحقوق والتراخيص».
            WaqarFeedbackCard()
        default:
            EmptyView()
        }
    }

    /// One row by its id, with the owner's words when the panel gives them. The prayer settings are shown here directly
    /// (owner, 2026-11-19, D68, D69); D30: Ramadan all year; D61: the Umrah steps and counter; D101: story cards of an
    /// ayah, dua or dhikr (D145: above «المظهر»).
    @ViewBuilder private func moreRow(_ item: WaqarMoreRow) -> some View {
        let title = item.title
        let detail = item.subtitle
        switch item.id {
        case "prayer_times":
            // Today's times with the sunnah rawatib (owner, 2026-11-19, D71; replaces the «أُدّيت» screen).
            NavigationLink { PrayerTimesSettingsView() } label: {
                row(title ?? tr("مواقيت الصلاة"), detail: detail ?? tr("أوقات اليوم والسنن الرواتب"), symbol: "clock.fill",
                    top: 0xD6A954, bottom: 0xA5742C)
            }
            .accessibilityIdentifier("more.prayerTimes")
        case "location":
            NavigationLink { PrayerLocationSettingsView() } label: {
                row(title ?? tr("الموقع"), detail: detail ?? locationDetail, symbol: "mappin.and.ellipse",
                    top: 0x3F8A63, bottom: 0x1F4A35)
            }
            .accessibilityIdentifier("settings.location")
        case "notifications":
            NavigationLink { NotificationSettingsView() } label: {
                row(title ?? tr("التنبيهات"), detail: detail ?? notificationStatus, symbol: "bell.fill",
                    top: 0xE0858A, bottom: 0xB04E63)
            }
            .accessibilityIdentifier("more.notifications")
        case "adhan_sound":
            NavigationLink { PrayerSoundInfoView() } label: {
                row(title ?? tr("صوت الأذان"), detail: detail ?? session.adhanSound.title, symbol: "speaker.wave.2",
                    top: 0x58B0AC, bottom: 0x27727A)
            }
            .accessibilityIdentifier("settings.sound")
        case "ramadan":
            NavigationLink { RamadanScreen() } label: {
                row(title ?? tr("رمضان"), detail: detail ?? ramadanDetail, symbol: "moon.stars.fill",
                    top: 0x5B5FA3, bottom: 0x2D2F66)
            }
            .accessibilityIdentifier("more.ramadan")
        case "umrah":
            NavigationLink { UmrahScreen() } label: {
                row(title ?? tr("العمرة"), detail: detail ?? umrahDetail, symbol: "figure.walk",
                    top: 0xD6A954, bottom: 0xA5742C)
            }
            .accessibilityIdentifier("more.umrah")
        case "share_cards":
            NavigationLink { WaqarShareScreen() } label: {
                row(title ?? tr("بطاقات للمشاركة"), detail: detail ?? tr("آية أو دعاء أو ذكر بصورة للستوري"),
                    symbol: "square.and.arrow.up.fill", top: 0xE0858A, bottom: 0xB04E63)
            }
            .accessibilityIdentifier("more.shareCards")
        case "wallet_cards":
            NavigationLink { WaqarWalletCardsScreen() } label: {
                row(title ?? tr("بطاقات المحفظة"), detail: detail ?? tr("أذكار على بطاقات في Apple Wallet"),
                    symbol: "wallet.pass.fill", top: 0x2F7A66, bottom: 0x0A5D4D)
            }
            .accessibilityIdentifier("more.walletCards")
        case "licenses":
            NavigationLink { SourcesView() } label: {
                row(title ?? tr("الحقوق والتراخيص"), detail: detail ?? tr("القرآن، التلاوات، الأذكار، المدن والخطوط"),
                    symbol: "doc.text.fill", top: 0x58B0AC, bottom: 0x27727A)
            }
            .accessibilityIdentifier("more.sources")
        default:
            // D243: the owner's row, in the words written on the panel.
            if let opens = item.opens {
                WaqarOpensButton(opens) { _ in
                    row(title ?? "", detail: detail ?? "", symbol: opens.isLink ? "link" : "sparkles",
                        top: 0x7C8FB5, bottom: 0x4A5C86)
                }
                .accessibilityIdentifier("more.\(item.id)")
            }
        }
    }

    /// D31, D129: «فاتح · داكن · زيتوني» (D252: no «تلقائي»), chosen on the page; «داكن» is «فحمي دافئ», «زيتوني» the olive night.
    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                icon("circle.lefthalf.filled", top: 0xC39A72, bottom: 0x87592F)
                Text(tr("المظهر"))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(P.ink)
            }
            // D231: the change fades softly, «تلاشي هادئ» (the old look fades away over the new one).
            Picker(tr("المظهر"), selection: Binding(get: { WaqarAppearance.of(appearance).rawValue }, set: { new in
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
                if !detail.isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(P.muted)
                        .lineLimit(2)
                }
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
