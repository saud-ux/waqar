import SwiftUI
import WaqarPresentationCore
import WaqarWords

@main
struct WaqarApp: App {
    /// D184: receives the phone's notification address for the reply notification.
    @UIApplicationDelegateAdaptor(WaqarAppDelegate.self) private var appDelegate
    @StateObject private var session = WaqarSession()
    /// Bundled official Quran text (read-only, opened once).
    @StateObject private var quran = WaqarQuranLibrary()
    /// Tab selection and widget deep links (Phase 07).
    @StateObject private var router = WaqarRouter()
    /// One recitation player for the whole app, so listening continues between screens (owner, 2026-11-04).
    @StateObject private var listening = WaqarListening.shared
    /// D215: the language on screen.
    @StateObject private var languages = WaqarLanguages.shared
    /// D240: the control panel's settings: the last good answer kept on the phone (the owner's words included) or
    /// the app's own, asked for again in the background when the app opens.
    @StateObject private var panel = WaqarPanel.shared
    /// D242: the panel's changes heard while the app is open, and the adhan sounds it lists.
    @StateObject private var live = WaqarLive.shared
    @StateObject private var adhanSounds = WaqarAdhanSounds.shared
    /// D243: the panel's language files, kept on the phone.
    @StateObject private var panelLanguages = WaqarPanelLanguages.shared
    @Environment(\.scenePhase) private var scenePhase
    /// «تلقائي · فاتح · داكن · زيتوني» (D31, D129); the dark palettes are «فحمي دافئ» and the olive night.
    @AppStorage(WaqarAppearance.key) private var appearance = WaqarAppearance.system.rawValue

    var body: some Scene {
        WindowGroup {
            WaqarRootView()
                // «داكن» and «زيتوني» are both the dark appearance; this is what tells them apart.
                .environment(\.waqarOlive, WaqarAppearance(rawValue: appearance)?.isOlive == true)
                // D243: the control panel's colours, drawn again on the open pages when they change.
                .environment(\.waqarPanelLook, session.panelLook)
                .environmentObject(session)
                .environmentObject(quran)
                .environmentObject(router)
                .environmentObject(listening)
                // D215: a new language rebuilds every page, as none of them watches its own words.
                .id(languages.current)
                .environmentObject(languages)
                .environment(\.layoutDirection, .waqar)
                .modifier(WaqarWindowDirection(direction: .waqar))
                // D6: Saudi Arabic formatting with Arabic-Indic digits for system-rendered times/counters.
                .environment(\.locale, WaqarArabic.locale)
                .tint(WaqarPalette.forest)
                .preferredColorScheme(WaqarAppearance(rawValue: appearance)?.scheme)
                // Design 96: the widgets follow the appearance too.
                .onChange(of: appearance, initial: true) { _, new in WaqarWidgetLook.save(new) }
                .task {
                    // The daily-Quran reminder names the resume point with the official surah name.
                    let library = quran
                    session.surahName = { number in WaqarWords.surah(number) ?? library.surah(number)?.nameArabic }
                    // The Lock Screen names the surah being recited.
                    listening.surahName = { number in WaqarWords.surah(number) ?? library.surah(number)?.nameArabic }
                    // «دعاء اليوم» and «آية اليوم» widgets read ayat from the official mushaf.
                    session.verseText = { key in library.verse(key) }
                    await session.loadPersistedData()
                    // D184: a phone that has sent notes keeps its reply notification address current.
                    WaqarMyFeedback.shared.registerPushAtLaunch()
                }
                .task { await panel.refresh() }
                .task { panelLanguages.sync() }
                .task {
                    // D242: the recordings the panel lists are downloaded in the background; then listen.
                    adhanSounds.use(panel.config.adhanSounds)
                    live.start()
                }
        }
        .onChange(of: languages.current) { _, _ in session.languageChanged() }
        // D242: the owner's words, published while the app is open, show on the open pages.
        .onChange(of: panel.config.strings) { _, _ in wordsChanged() }
        .onChange(of: panel.config.adhanSounds) { _, new in adhanSounds.use(new) }
        .onChange(of: adhanSounds.list) { _, _ in session.adhanSoundsChanged() }
        // D243: the adhkar, share texts, daily lists, occasions, reciters or languages changed on the panel.
        .onChange(of: panel.config.raw.filter { WaqarPanelContent.keys.contains($0.key) }) { _, _ in panelContentChanged() }
        .onChange(of: panelLanguages.version) { _, _ in wordsChanged() }
        // D243: reminders, prayer offsets, Umrah points, cities, colours and the «من وقار» widget, live.
        .onChange(of: panel.config.raw) { _, _ in session.applyPanel() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                session.refreshWhenOpened()
                // D240: at most every 15 seconds (D242).
                Task { await panel.refresh() }
                live.start()
            } else if phase == .background {
                live.stop()
            }
        }
    }

    /// D242: tr() reads the owner's words already (WaqarPanel hands them over); the pages only need to draw
    /// again. Rebuilding the root, as for a new language, would send everyone back to the first page, so instead
    /// every object the pages watch tells them to redraw where they are.
    private func wordsChanged() {
        session.wordsChanged()
        router.objectWillChange.send()
        quran.objectWillChange.send()
        listening.objectWillChange.send()
        languages.objectWillChange.send()
    }

    /// D243: the open pages draw the change where they are, the widgets take it, and the language files follow.
    private func panelContentChanged() {
        wordsChanged()
        listening.publishWidget(force: true)
        panelLanguages.sync()
    }
}

/// D184: Apple hands the app its notification address here once registration succeeds.
@MainActor
final class WaqarAppDelegate: NSObject, UIApplicationDelegate {
    /// D238: the widget and Live Activity buttons that run in the app find the player and the Umrah here,
    /// also when the system starts the app in the background for them.
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        WaqarWidgetBridge.install()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        WaqarMyFeedback.shared.registerPush(deviceToken)
    }

    /// Without an address the reply still shows in «ملاحظاتي» with «جديد»; nothing to tell the person.
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {}
}

struct WaqarRootView: View {
    @AppStorage("waqar.didShowLocationChoice") private var didShowLocationChoice = false
    @State private var showLocationChoice = false
    @State private var showLanguageWelcome = false
    @State private var pickedLanguage: WaqarLanguage?
    @EnvironmentObject private var languages: WaqarLanguages
    @State private var showCityPicker = false
    @State private var cityPickerAfterChoice = false
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    var body: some View {
        // Tab-bar changes fade (D205); Home shortcuts fly their icon (D20).
        TabView(selection: WaqarReveal.tabSelection(router)) {
            HomeScreen(tab: WaqarReveal.tabSelection(router))
                .tabItem { Label(tr("الرئيسية"), systemImage: "house.fill") }.tag(WaqarTab.home)
            QuranScreen()
                .tabItem { Label(tr("القرآن"), systemImage: "book.closed.fill") }.tag(WaqarTab.quran)
            AdhkarScreen()
                .tabItem { Label(tr("الأذكار"), systemImage: "hands.sparkles.fill") }.tag(WaqarTab.adhkar)
            // D23: Qibla took the Prayer tab's place; the prayer screen opens from Home («المواقيت»).
            NavigationStack { QiblaScreen(showsBack: false) }
                .tabItem { Label(tr("القبلة"), systemImage: "location.north.circle.fill") }.tag(WaqarTab.qibla)
            MoreScreen()
                .tabItem { Label(tr("المزيد"), systemImage: "square.grid.2x2.fill") }.tag(WaqarTab.more)
        }
        .background(WaqarPalette.ivory)
        .modifier(WaqarTabBarPlayer { router.openPlayer() })
        .onAppear {
            // D110: the Friday reminder's buttons (share the Friday card, open al-Kahf).
            WaqarNotificationResponder.shared.install(router: router) { [library] in
                guard library.isAvailable, let kahf = library.surah(18) else { return nil }
                return .reader(page: kahf.firstPage, focus: WaqarVerseKey(surah: 18, ayah: 1))
            }
            // The Quran tab opens on the mushaf at the last reading position (D21).
            router.quranTabHome = { [library, session] in
                guard library.isAvailable else { return nil }
                let position = session.readingPosition
                return .mushaf(page: position?.pageNumber ?? 1,
                               focus: position.map { WaqarVerseKey(surah: $0.surahNumber, ayah: $0.ayahNumber) })
            }
            // Home first, no mandatory onboarding: the choice is a small, dismissible sheet over Home.
            // D215: a new user picks the language before it.
            if !didShowLocationChoice {
                if languages.isChosen { showLocationChoice = true } else { showLanguageWelcome = true }
            }
        }
        // Closed without a choice, it is the phone's language. A new language rebuilds this page, whose
        // `onAppear` then asks for the location; with the same one it is asked here.
        .sheet(isPresented: $showLanguageWelcome, onDismiss: {
            let before = languages.current
            languages.choose(pickedLanguage ?? before)
            if languages.current == before, !didShowLocationChoice { showLocationChoice = true }
        }) {
            WaqarLanguageWelcome(languages: languages.offered) { pickedLanguage = $0; showLanguageWelcome = false }
        }
        .sheet(isPresented: $showLocationChoice, onDismiss: {
            if cityPickerAfterChoice {
                cityPickerAfterChoice = false
                showCityPicker = true
            }
        }) {
            locationChoice
        }
        // D237: the same «تنزلق بنعومة» sheet as Home's city button.
        .sheet(isPresented: $showCityPicker) {
            CityPickerView(asSheet: true)
                .environment(\.layoutDirection, .waqar)
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(24)
                .presentationBackground(WaqarHorizonPalette.page)
        }
        .sheet(item: $router.dailyDuaSelection) { selection in
            WaqarDailyDuaDetailView(localDay: selection.day)
                .environment(\.layoutDirection, .waqar)
        }
        .onOpenURL { url in
            router.open(url, readingPosition: session.readingPosition)
        }
    }

    /// No permission is requested until the user taps one of the first two choices.
    private var locationChoice: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(tr("مواقيت الصلاة في مدينتك")).font(.title2.weight(.bold))
                Text(tr("اختر كيف يتعرف وقار على موقعك. يمكنك تغييره لاحقًا من إعدادات الصلاة."))
                    .foregroundStyle(WaqarPalette.muted)
                Button {
                    finishChoice()
                    session.chooseLocation(allowAlways: false)
                } label: {
                    Text(tr("تحديد الموقع أثناء الاستخدام")).foregroundStyle(.white).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                Button {
                    finishChoice()
                    session.chooseLocation(allowAlways: true)
                } label: {
                    Text(tr("السماح بالتحديثات أثناء السفر (دائمًا)")).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Text(tr("مع «دائمًا» قد يحدّث iOS مدينتك بعد السفر، دون ضمان تحديث فوري."))
                    .font(.caption).foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    cityPickerAfterChoice = true
                    finishChoice()
                } label: {
                    Text(tr("اختيار المدينة يدويًا")).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Button(tr("ليس الآن")) { finishChoice() }
                    .foregroundStyle(WaqarPalette.muted)
            }
            .tint(WaqarPalette.forest)
            .padding(25)
        }
        // .large keeps every choice reachable at accessibility text sizes.
        .presentationDetents([.medium, .large])
        .environment(\.layoutDirection, .waqar)
    }

    private func finishChoice() {
        didShowLocationChoice = true
        showLocationChoice = false
    }
}

 
/// Full and unabridged text for the exact daily dua selected from the Lock Screen / Home widget.
/// Widget data is read from the same App Group snapshot that rendered the tapped widget,
/// so the content is not silently replaced with another day's prayer.
private struct WaqarDailyDuaDetailView: View {
    let localDay: String
    @Environment(\.dismiss) private var dismiss

    private var item: WaqarWidgetDailyText? {
        WaqarWidgetStorage.load(from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))?
            .dailyTexts?.first { $0.localDay == localDay }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .center, spacing: 20) {
                    Image(systemName: "hands.sparkles")
                        .font(.title)
                        .foregroundStyle(WaqarPalette.forest)
                        .accessibilityHidden(true)
                    Text(tr("دعاء اليوم"))
                        .font(.title2.weight(.bold))
                        .foregroundStyle(WaqarPalette.forest)
                    if let item, let dua = item.dua {
                        Text(dua)
                            .arabicContent()
                            .font(item.duaIsQuran ? .custom("kfgqpchafsv3", size: 29, relativeTo: .title2)
                                                  : .system(size: 23, weight: .medium))
                            .multilineTextAlignment(.center)
                            .lineSpacing(11)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                            .accessibilityIdentifier("dua.detail.fullText")
                        if let reference = item.duaReference {
                            Text(reference)
                                .font(.subheadline)
                                .foregroundStyle(WaqarPalette.muted)
                        }
                    } else {
                        Text(tr("لا يتوفر دعاء موثّق لهذا اليوم بعد. افتح وقار لتحديث المحتوى."))
                            .foregroundStyle(WaqarPalette.muted)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .background(WaqarPalette.ivory.ignoresSafeArea())
            .navigationTitle(tr("دعاء اليوم"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(tr("إغلاق")) { dismiss() }
                }
            }
        }
    }
}

/// D215: the navigation bars, the tab bar and the swipe back belong to UIKit, which takes its direction
/// from the language the app was launched in. This gives the window that of the language on screen.
private struct WaqarWindowDirection: ViewModifier {
    let direction: LayoutDirection

    func body(content: Content) -> some View {
        content
            .onAppear(perform: apply)
            .onChange(of: direction) { _, _ in apply() }
    }

    private func apply() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.traitOverrides.layoutDirection = direction == .rightToLeft ? .rightToLeft : .leftToRight
        }
    }
}
