import SwiftUI
import WaqarLocalStateCore
import WaqarPresentationCore

/// App navigation driven by `waqar://` links (widgets). Foreign schemes are ignored; malformed
/// `waqar://` links open a tab (see `WaqarDeepLink.parse`), never a guessed page.
@MainActor
final class WaqarRouter: ObservableObject {
    @Published var tab: WaqarTab = .home
    /// A reader route the Quran tab pushes once (cleared when the destination is dismissed).
    @Published var quranRoute: QuranRoute?
    /// Request to present the real Qibla compass when a widget opens waqar://qibla.
    @Published var qiblaRequested = false
    /// The mushaf route the Quran tab opens on (D21), from the saved reading position; nil while the
    /// official text is unavailable. Set by the root view, which owns the session and the library.
    var quranTabHome: (() -> QuranRoute?)?

    /// Opening the Quran tab yourself (tab bar or a Home shortcut) lands on the mushaf at the last
    /// reading position, unless a reader is already open there. Pushed without animation: the tab
    /// transition is the only one. Widget links keep their own routes (see `open`).
    func showQuranTabHome() {
        guard quranRoute == nil, let route = quranTabHome?() else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { quranRoute = route }
    }

    func open(_ url: URL, readingPosition: WaqarQuranReadingPosition?) {
        guard let link = WaqarDeepLink.parse(url) else { return }
        qiblaRequested = false
        tab = link.tab
        switch link {
        case .quranPage(let page):
            quranRoute = .reader(page: page, focus: nil)
        case .quranResume:
            // No saved position: the Quran tab itself is the honest destination.
            quranRoute = readingPosition.map {
                QuranRoute.reader(page: $0.pageNumber, focus: WaqarVerseKey(surah: $0.surahNumber, ayah: $0.ayahNumber))
            }
        case .tab(.quran):
            // waqar://quran and malformed Quran links (e.g. an out-of-range page) show the Quran tab
            // itself: any open reader closes, so no page is guessed or kept from an earlier link.
            quranRoute = nil
        case .qibla:
            qiblaRequested = true
        case .tab:
            break
        }
    }
}
