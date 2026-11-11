import SwiftUI
import WaqarLocalStateCore
import WaqarPresentationCore

/// Identifies the exact snapshot day selected from the daily dua widget.
struct WaqarDuaSelection: Identifiable {
    let day: String
    var id: String { day }
}

/// App navigation driven by `waqar://` links (widgets). Foreign schemes are ignored; malformed
/// `waqar://` links open a tab (see `WaqarDeepLink.parse`), never a guessed page.
@MainActor
final class WaqarRouter: ObservableObject {
    @Published var tab: WaqarTab = .home
    /// The Quran tab's navigation stack. Widget deep links and HomeScreen's daily verse set this
    /// before switching tabs, so the Quran tab's NavigationStack is created with the route already
    /// in its path and renders the reader deterministically on its first appearance. Item-based
    /// navigation (navigationDestination(item:)) silently dropped that push when the Quran tab was
    /// lazily created mid-session by a tap. In-tab NavigationLinks push onto this same path.
    @Published var quranPath: [QuranRoute] = []
    /// A full prayer timetable in the More navigation stack (not the Home tab).
    @Published var showPrayerTimes = false
    /// The exact local-day dua tapped on a widget, presented with untruncated text.
    @Published var dailyDuaSelection: WaqarDuaSelection?
    /// The mushaf route the Quran tab opens on (D21), from the saved reading position; nil while the
    /// official text is unavailable. Set by the root view, which owns the session and the library.
    var quranTabHome: (() -> QuranRoute?)?
    /// Bumped when the Home tab is tapped while open: Home closes the pushed prayer screen.
    @Published var homeReselected = 0

    /// Opening the Quran tab yourself (tab bar or a Home shortcut) lands on the mushaf at the last
    /// reading position, unless a reader is already open there. Pushed without animation: the tab
    /// transition is the only one. Widget links keep their own routes (see `open`).
    func showQuranTabHome() {
        // Don't override a route already set for the tab (e.g. daily verse from HomeScreen).
        guard quranPath.isEmpty, let route = quranTabHome?() else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { quranPath = [route] }
    }

    func open(_ url: URL, readingPosition: WaqarQuranReadingPosition?) {
        guard let link = WaqarDeepLink.parse(url) else { return }
        tab = link.tab
        showPrayerTimes = false
        dailyDuaSelection = nil
        switch link {
        case .quranPage(let page):
            quranPath = [.reader(page: page, focus: nil)]
        case .quranResume:
            // No saved position: the Quran tab itself is the honest destination.
            quranPath = readingPosition.map {
                [QuranRoute.reader(page: $0.pageNumber, focus: WaqarVerseKey(surah: $0.surahNumber, ayah: $0.ayahNumber))]
            } ?? []
        case .tab(.quran):
            // waqar://quran and malformed Quran links (e.g. an out-of-range page) show the Quran tab
            // itself: any open reader closes, so no page is guessed or kept from an earlier link.
            quranPath = []
        case .prayerTimes:
            showPrayerTimes = true
        case .dailyDua(let day):
            dailyDuaSelection = WaqarDuaSelection(day: day)
        case .qibla, .tab:
            break   // waqar://qibla opens the Qibla tab (D23)
        }
    }
}
