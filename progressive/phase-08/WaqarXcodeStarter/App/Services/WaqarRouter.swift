import SwiftUI
import WaqarLocalStateCore
import WaqarPresentationCore

/// What the share page opens on (D110, D112).
struct WaqarShareRequest: Hashable {
    let kind: WaqarShareKind
    let pinned: WaqarShareItem?
}

/// Identifies the exact snapshot day selected from the daily dua widget.
struct WaqarDuaSelection: Identifiable {
    let day: String
    var id: String { day }
}

/// App navigation driven by `waqar://` links (widgets) and the dhikr links of waqarapp.com (D230, Universal
/// Links, delivered to `onOpenURL` like any URL). Foreign schemes are ignored; malformed
/// `waqar://` links open a tab (see `WaqarDeepLink.parse`), never a guessed page.
@MainActor
final class WaqarRouter: ObservableObject {
    @Published var tab: WaqarTab = .home
    /// A reader route the Quran tab pushes once (cleared when the destination is dismissed).
    /// HomeScreen's daily verse and widget deep links set this before the tab switch, so the
    /// Quran tab's NavigationStack renders with the route already present and pushes the reader
    /// on its first appearance.
    /// The Quran tab's navigation path. Everything in that tab is pushed onto this one path, so a
    /// page opened from the mushaf (index, search, recitations) lands on top of it. The mushaf used
    /// to be shown by its own destination above the path, and pages pushed from it then opened
    /// underneath, out of sight until the mushaf was closed.
    @Published var quranPath: [QuranRoute] = []
    /// The page the Quran tab opens on; setting it replaces the tab's path with that one page.
    var quranRoute: QuranRoute? {
        get { quranPath.first }
        set { quranPath = newValue.map { [$0] } ?? [] }
    }
    /// A full prayer timetable in the More navigation stack (not the Home tab).
    @Published var showPrayerTimes = false
    /// D266: «اسم اليوم», asked for by its daily reminder; Home opens it once and clears it.
    @Published var nameRequest = false
    /// D293: «حديث اليوم», asked for by its widget; Home opens it once and clears it.
    @Published var hadithRequest = false
    /// D184: «ملاحظاتي» in More, opened by a reply notification.
    @Published var showMyFeedback = false
    /// D185: the adhkar section a Lock Screen circle, card or control opened; the adhkar page
    /// selects it once and clears it.
    @Published var adhkarSectionRequest: WaqarLockAdhkarSection?
    /// D272: «التسبيح» from its control; the adhkar page opens it once and clears it.
    @Published var tasbihRequest = false
    /// The exact local-day dua tapped on a widget, presented with untruncated text.
    @Published var dailyDuaSelection: WaqarDuaSelection?
    /// A share page opened from outside More: the Friday reminder (D110), «آية اليوم» on Home and the
    /// adhkar page (D112).
    @Published var shareRequest: WaqarShareRequest?
    /// The dhikr on the adhkar page that can be shared now; nil for Quran passages or other tabs.
    @Published var adhkarShareItem: WaqarShareItem?
    /// D230: bumped by «مشاركة» on the adhkar page (its header or the tab bar accessory); the page opens
    /// «شارك الذكر» for the dhikr on screen.
    @Published var dhikrShareRequest = 0
    /// D230: the dhikr a `https://waqarapp.com/d/<ID>` link opened; the adhkar page shows it once and clears it.
    @Published var dhikrRequest: String?
    /// D230: the share cards page is open over the adhkar page («خصّص البطاقة»), so the tab bar accessory
    /// shows the cards page's own folded button there, as in «المزيد».
    @Published var adhkarCardsOpen = false
    /// D172: the share cards page's folded «مشاركة» button, while the card is out of sight; the
    /// tab bar accessory shows it. Nil when the page is closed or its own buttons are showing.
    @Published var shareCardAccessory: WaqarShareCardAccessory?
    /// D172: bumped when that accessory is tapped, so the page opens its share buttons.
    @Published var shareCardPeek = 0
    /// The mushaf route the Quran tab opens on (D21), from the saved reading position; nil while the
    /// official text is unavailable. Set by the root view, which owns the session and the library.
    var quranTabHome: (() -> QuranRoute?)?
    /// Bumped when the Home tab is tapped while open: Home closes the pushed prayer screen.
    @Published var homeReselected = 0
    /// Bumped to open the full recitation player from the tab bar player (D78): the Quran tab opens it.
    @Published var playerRequest = 0
    /// Set while the recitations index is on screen: it shows its own full player instead.
    var presentPlayerHere: (() -> Void)?

    func openPlayer() {
        if let present = presentPlayerHere { present(); return }
        tab = .quran
        playerRequest += 1
    }

    /// Opening the Quran tab yourself (tab bar or a Home shortcut) lands on the mushaf at the last
    /// reading position, unless a reader is already open there. Pushed without animation: the tab
    /// transition is the only one. Widget links keep their own routes (see `open`).
    func showQuranTabHome() {
        // Don't override a route already set for the tab (e.g. daily verse from HomeScreen).
        guard quranRoute == nil, let route = quranTabHome?() else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { quranRoute = route }
    }

    /// Opens «بطاقات للمشاركة» in More with `kind` chosen, and `pinned` as the card's text if given.
    func openShare(_ kind: WaqarShareKind, pinned: WaqarShareItem? = nil) {
        tab = .more
        showPrayerTimes = false
        shareRequest = WaqarShareRequest(kind: kind, pinned: pinned)
    }

    /// D184: opens «ملاحظاتي» in More, where the reply is.
    func openMyFeedback() {
        tab = .more
        showPrayerTimes = false
        shareRequest = nil
        showMyFeedback = true
    }

    /// D266: opens «اسم اليوم» over Home.
    func openName() {
        tab = .home
        nameRequest = true
    }

    /// Opens the mushaf at `route` in the Quran tab.
    func openQuran(_ route: QuranRoute) {
        tab = .quran
        quranRoute = route
    }

    func open(_ url: URL, readingPosition: WaqarQuranReadingPosition?) {
        guard let link = WaqarDeepLink.parse(url) else { return }
        tab = link.tab
        showPrayerTimes = false
        dailyDuaSelection = nil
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
        case .prayerTimes:
            showPrayerTimes = true
        case .dailyDua(let day):
            dailyDuaSelection = WaqarDuaSelection(day: day)
        case .nameOfDay:
            nameRequest = true
        case .hadithOfDay:
            hadithRequest = true
        case .adhkarSection(let section):
            adhkarSectionRequest = section
        case .tasbih:
            tasbihRequest = true
        case .dhikr(let id):
            dhikrRequest = id
        case .qibla, .tab:
            break   // waqar://qibla opens the Qibla tab (D23)
        }
    }
}
