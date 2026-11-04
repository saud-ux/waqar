import SwiftUI
import WaqarPresentationCore

@main
struct WaqarApp: App {
    @StateObject private var session = WaqarSession()
    /// Bundled official Quran text (read-only, opened once).
    @StateObject private var quran = WaqarQuranLibrary()
    /// Tab selection and widget deep links (Phase 07).
    @StateObject private var router = WaqarRouter()
    /// One recitation player for the whole app, so listening continues between screens (owner, 2026-11-04).
    @StateObject private var listening = WaqarListening()
    @Environment(\.scenePhase) private var scenePhase
    /// «تلقائي · فاتح · داكن» (D31); the dark palette is «فحمي دافئ».
    @AppStorage(WaqarAppearance.key) private var appearance = WaqarAppearance.system.rawValue

    var body: some Scene {
        WindowGroup {
            WaqarRootView()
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
                    // «دعاء اليوم» and «آية اليوم» widgets read ayat from the official mushaf.
                    session.verseText = { key in library.verse(key) }
                    await session.loadPersistedData()
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session.refreshWhenOpened() }
        }
    }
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
        .onAppear {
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

/// The user's appearance choice (D31): follow the iPhone, or always light, or always dark.
enum WaqarAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    static let key = "waqar.appearance"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return "تلقائي"
        case .light: return "فاتح"
        case .dark: return "داكن"
        }
    }
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
