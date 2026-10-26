import SwiftUI
import WaqarPresentationCore

@main
struct WaqarApp: App {
    @StateObject private var session = WaqarSession()
    /// Bundled official Quran text (read-only, opened once).
    @StateObject private var quran = WaqarQuranLibrary()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            WaqarRootView()
                .environmentObject(session)
                .environmentObject(quran)
                .environment(\.layoutDirection, .rightToLeft)
                // D6: Saudi Arabic formatting with Arabic-Indic digits for system-rendered times/counters.
                .environment(\.locale, WaqarArabic.locale)
                .tint(WaqarPalette.forest)
                .preferredColorScheme(.light) // Approved light design; dark mode follows later QA.
                .task { await session.loadPersistedData() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session.refreshWhenOpened() }
        }
    }
}

struct WaqarRootView: View {
    @State private var tab: WaqarTab = .home
    @AppStorage("waqar.didShowLocationChoice") private var didShowLocationChoice = false
    @State private var showLocationChoice = false
    @EnvironmentObject private var session: WaqarSession
    var body: some View {
        TabView(selection: $tab) {
            HomeScreen(tab: $tab)
                .tabItem { Label("الرئيسية", systemImage: "house.fill") }.tag(WaqarTab.home)
            QuranScreen()
                .tabItem { Label("القرآن", systemImage: "book.closed.fill") }.tag(WaqarTab.quran)
            AdhkarScreen()
                .tabItem { Label("الأذكار", systemImage: "hands.sparkles.fill") }.tag(WaqarTab.adhkar)
            PrayerScreen()
                .tabItem { Label("الصلاة", systemImage: "moon.stars.fill") }.tag(WaqarTab.prayer)
            MoreScreen()
                .tabItem { Label("المزيد", systemImage: "square.grid.2x2.fill") }.tag(WaqarTab.more)
        }
        .background(WaqarPalette.ivory)
        .onAppear {
            if !didShowLocationChoice { showLocationChoice = true }
        }
        .sheet(isPresented: $showLocationChoice) {
            ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("مواقيت الصلاة في مدينتك").font(.title2.weight(.bold))
                Text("اختر كيف يتعرف وقار على موقعك. يمكنك تغييره لاحقًا من الإعدادات.")
                    .foregroundStyle(WaqarPalette.muted)
                Button("السماح أثناء الاستخدام") {
                    didShowLocationChoice = true
                    showLocationChoice = false
                    session.chooseLocation(allowAlways: false)
                }.buttonStyle(.borderedProminent)
                Button("السماح دائمًا") {
                    didShowLocationChoice = true
                    showLocationChoice = false
                    session.chooseLocation(allowAlways: true)
                }.buttonStyle(.bordered)
                Button("ليس الآن") {
                    didShowLocationChoice = true
                    showLocationChoice = false
                }
                .foregroundStyle(WaqarPalette.muted)
            }
            .tint(WaqarPalette.forest)
            .padding(25)
            }
            // .large keeps all three choices reachable at accessibility text sizes.
            .presentationDetents([.medium, .large])
            .environment(\.layoutDirection, .rightToLeft)
        }
        .onOpenURL { url in
            if let target = WaqarTab.forDeepLink(url) { tab = target }
        }
    }
}
