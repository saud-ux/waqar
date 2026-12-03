import SwiftUI
import WaqarPresentationCore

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
    @StateObject private var listening = WaqarListening()
    @Environment(\.scenePhase) private var scenePhase
    /// «تلقائي · فاتح · داكن · زيتوني» (D31, D129); the dark palettes are «فحمي دافئ» and the olive night.
    @AppStorage(WaqarAppearance.key) private var appearance = WaqarAppearance.system.rawValue

    var body: some Scene {
        WindowGroup {
            WaqarRootView()
                // D129: «داكن» and «زيتوني» are both the dark appearance, so switching between them
                // changes no trait; a fresh tree makes every colour resolve to the new palette.
                .id(WaqarAppearance(rawValue: appearance)?.isOlive == true ? "olive" : "plain")
                .environmentObject(session)
                .environmentObject(quran)
                .environmentObject(router)
                .environmentObject(listening)
                .environment(\.layoutDirection, .rightToLeft)
                // D6: Saudi Arabic formatting with Arabic-Indic digits for system-rendered times/counters.
                .environment(\.locale, WaqarArabic.locale)
                .tint(WaqarPalette.forest)
                .preferredColorScheme(WaqarAppearance(rawValue: appearance)?.scheme)
                .task {
                    // The daily-Quran reminder names the resume point with the official surah name.
                    let library = quran
                    session.surahName = { number in library.surah(number)?.nameArabic }
                    // The Lock Screen names the surah being recited.
                    listening.surahName = { number in library.surah(number)?.nameArabic }
                    // «دعاء اليوم» and «آية اليوم» widgets read ayat from the official mushaf.
                    session.verseText = { key in library.verse(key) }
                    await session.loadPersistedData()
                    // D184: a phone that has sent notes keeps its reply notification address current.
                    WaqarMyFeedback.shared.registerPushAtLaunch()
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session.refreshWhenOpened() }
        }
    }
}

/// D184: Apple hands the app its notification address here once registration succeeds.
@MainActor
final class WaqarAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        WaqarMyFeedback.shared.registerPush(deviceToken)
    }

    /// Without an address the reply still shows in «ملاحظاتي» with «جديد»; nothing to tell the person.
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {}
}

struct WaqarRootView: View {
    @AppStorage("waqar.didShowLocationChoice") private var didShowLocationChoice = false
    @State private var showLocationChoice = false
    @State private var showCityPicker = false
    @State private var cityPickerAfterChoice = false
    @EnvironmentObject private var session: WaqarSession
    @EnvironmentObject private var library: WaqarQuranLibrary
    @EnvironmentObject private var router: WaqarRouter
    var body: some View {
        // Tab-bar changes use the circular reveal; Home shortcuts fly their icon (D20).
        TabView(selection: WaqarReveal.tabSelection(router)) {
            HomeScreen(tab: WaqarReveal.tabSelection(router))
                .tabItem { Label("الرئيسية", systemImage: "house.fill") }.tag(WaqarTab.home)
            QuranScreen()
                .tabItem { Label("القرآن", systemImage: "book.closed.fill") }.tag(WaqarTab.quran)
            AdhkarScreen()
                .tabItem { Label("الأذكار", systemImage: "hands.sparkles.fill") }.tag(WaqarTab.adhkar)
            // D23: Qibla took the Prayer tab's place; the prayer screen opens from Home («المواقيت»).
            NavigationStack { QiblaScreen(showsBack: false) }
                .tabItem { Label("القبلة", systemImage: "location.north.circle.fill") }.tag(WaqarTab.qibla)
            MoreScreen()
                .tabItem { Label("المزيد", systemImage: "square.grid.2x2.fill") }.tag(WaqarTab.more)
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
            if !didShowLocationChoice { showLocationChoice = true }
        }
        .sheet(isPresented: $showLocationChoice, onDismiss: {
            if cityPickerAfterChoice {
                cityPickerAfterChoice = false
                showCityPicker = true
            }
        }) {
            locationChoice
        }
        .sheet(isPresented: $showCityPicker) {
            NavigationStack { CityPickerView() }
                .environment(\.layoutDirection, .rightToLeft)
        }
        .sheet(item: $router.dailyDuaSelection) { selection in
            WaqarDailyDuaDetailView(localDay: selection.day)
                .environment(\.layoutDirection, .rightToLeft)
        }
        .onOpenURL { url in
            router.open(url, readingPosition: session.readingPosition)
        }
    }

    /// No permission is requested until the user taps one of the first two choices.
    private var locationChoice: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("مواقيت الصلاة في مدينتك").font(.title2.weight(.bold))
                Text("اختر كيف يتعرف وقار على موقعك. يمكنك تغييره لاحقًا من إعدادات الصلاة.")
                    .foregroundStyle(WaqarPalette.muted)
                Button {
                    finishChoice()
                    session.chooseLocation(allowAlways: false)
                } label: {
                    Text("تحديد الموقع أثناء الاستخدام").foregroundStyle(.white).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                Button {
                    finishChoice()
                    session.chooseLocation(allowAlways: true)
                } label: {
                    Text("السماح بالتحديثات أثناء السفر (دائمًا)").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Text("مع «دائمًا» قد يحدّث iOS مدينتك بعد السفر، دون ضمان تحديث فوري.")
                    .font(.caption).foregroundStyle(WaqarPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    cityPickerAfterChoice = true
                    finishChoice()
                } label: {
                    Text("اختيار المدينة يدويًا").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Button("ليس الآن") { finishChoice() }
                    .foregroundStyle(WaqarPalette.muted)
            }
            .tint(WaqarPalette.forest)
            .padding(25)
        }
        // .large keeps every choice reachable at accessibility text sizes.
        .presentationDetents([.medium, .large])
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func finishChoice() {
        didShowLocationChoice = true
        showLocationChoice = false
    }
}

/// The user's appearance choice (D31): follow the iPhone, or always light, or always dark; and
/// since D129 «زيتوني», the dark appearance in a deep green-olive instead of warm charcoal.
enum WaqarAppearance: String, CaseIterable, Identifiable {
    case system, light, dark, olive
    static let key = "waqar.appearance"
    var isOlive: Bool { self == .olive }
    /// Read by the dynamic colours; safe from any thread.
    static var oliveIsChosen: Bool { UserDefaults.standard.string(forKey: key) == WaqarAppearance.olive.rawValue }
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return "تلقائي"
        case .light: return "فاتح"
        case .dark: return "داكن"
        case .olive: return "زيتوني"
        }
    }
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark, .olive: return .dark
        }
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
                    Text("دعاء اليوم")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(WaqarPalette.forest)
                    if let item, let dua = item.dua {
                        Text(dua)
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
                        Text("لا يتوفر دعاء موثّق لهذا اليوم بعد. افتح وقار لتحديث المحتوى.")
                            .foregroundStyle(WaqarPalette.muted)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .background(WaqarPalette.ivory.ignoresSafeArea())
            .navigationTitle("دعاء اليوم")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("إغلاق") { dismiss() }
                }
            }
        }
    }
}
