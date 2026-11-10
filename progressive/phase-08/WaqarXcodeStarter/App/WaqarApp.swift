import SwiftUI
import UIKit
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

    init() {
        Self.styleTabBar()
    }

    /// The native tab bar (kept on every tab but Home for VoiceOver and the UI tests) takes the card
    /// colour and the muted/accent tokens, so it reads as part of the ivory design in both
    /// appearances instead of the default system grey (2026-11-10).
    private static func styleTabBar() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(WaqarHorizonPalette.card)
        appearance.shadowColor = UIColor(WaqarHorizonPalette.track)
        let normal = UIColor(WaqarHorizonPalette.muted)
        let selected = UIColor(WaqarHorizonPalette.accent)
        for item in [appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance,
                     appearance.compactInlineLayoutAppearance] {
            item.normal.iconColor = normal
            item.normal.titleTextAttributes = [.foregroundColor: normal]
            item.selected.iconColor = selected
            item.selected.titleTextAttributes = [.foregroundColor: selected]
        }
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }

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
        .background(WaqarHorizonPalette.page)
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
        .sheet(item: $router.dailyDuaSelection) { selection in
            WaqarDailyDuaDetailView(localDay: selection.day)
                .environment(\.layoutDirection, .rightToLeft)
        }
        .onOpenURL { url in
            router.open(url, readingPosition: session.readingPosition)
        }
    }

    /// No permission is requested until the user taps one of the first two choices.
    /// Redesigned 2026-11-10: a short welcome, then each way of setting the place as its own card
    /// with an icon and one line of explanation. The titles and the order are unchanged.
    private var locationChoice: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: "location.fill")
                    .font(.title2)
                    .foregroundStyle(WaqarHorizonPalette.onAccent)
                    .frame(width: 56, height: 56)
                    .background(WaqarHorizonPalette.accent, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .accessibilityHidden(true)
                Text("مواقيت الصلاة في مدينتك")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(WaqarHorizonPalette.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("اختر كيف يتعرف وقار على موقعك. يمكنك تغييره لاحقًا من إعدادات الصلاة.")
                    .font(.subheadline)
                    .foregroundStyle(WaqarHorizonPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 4)
                locationOption("تحديد الموقع أثناء الاستخدام", symbol: "location.fill", prominent: true) {
                    finishChoice()
                    session.chooseLocation(allowAlways: false)
                }
                locationOption("السماح بالتحديثات أثناء السفر (دائمًا)", symbol: "airplane", prominent: false) {
                    finishChoice()
                    session.chooseLocation(allowAlways: true)
                }
                Text("مع «دائمًا» قد يحدّث iOS مدينتك بعد السفر، دون ضمان تحديث فوري.")
                    .font(.caption).foregroundStyle(WaqarHorizonPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                locationOption("اختيار المدينة يدويًا", symbol: "building.2.fill", prominent: false) {
                    cityPickerAfterChoice = true
                    finishChoice()
                }
                Button("ليس الآن") { finishChoice() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WaqarHorizonPalette.muted)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding(24)
        }
        .background(WaqarHorizonPalette.page.ignoresSafeArea())
        // .large keeps every choice reachable at accessibility text sizes.
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .environment(\.layoutDirection, .rightToLeft)
    }

    /// One choice of the location sheet. The first is filled with the accent; the others are cards.
    private func locationOption(_ title: String, symbol: String, prominent: Bool,
                                action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.body.weight(.semibold))
                    .frame(width: 28)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.body.weight(.semibold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Image(systemName: "chevron.left")
                    .font(.footnote.weight(.semibold))
                    .opacity(0.6)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(prominent ? WaqarHorizonPalette.onAccent : WaqarHorizonPalette.ink)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(prominent ? WaqarHorizonPalette.accent : WaqarHorizonPalette.card,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: WaqarHorizonPalette.shadow.opacity(0.08), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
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
