import PassKit
import SwiftUI
import WaqarPresentationCore
import WaqarWords

/// D243: a screen an `opens` pushes onto the stack it is tapped in (Home or More).
enum WaqarPanelRoute: Hashable {
    case prayerTimes, ramadan, umrah, shareCards, walletCards, notifications, adhanSound, calendar, widgets, location, names
    case page(String)
}

extension WaqarOpens {
    var route: WaqarPanelRoute? {
        switch self {
        case .prayerTimes: return .prayerTimes
        case .ramadan: return .ramadan
        case .umrah: return .umrah
        case .shareCards: return .shareCards
        case .walletCards: return .walletCards
        case .notifications: return .notifications
        case .adhanSound: return .adhanSound
        case .calendar: return .calendar
        case .widgets: return .widgets
        case .location: return .location
        case .names: return .names
        case .page(let id): return .page(id)
        case .none, .quran, .adhkar, .qibla, .link, .app: return nil
        }
    }

    /// Like `opens(in:)`, and Wallet only where this phone can add passes.
    @MainActor func isOpen(in config: WaqarAppConfig) -> Bool {
        guard opens(in: config) else { return false }
        // «أسماء الله الحسنى» can still be hidden in a build of the App Store.
        if self == .names { return WaqarNames.shared.shown != nil }
        return self != .walletCards || PKAddPassesViewController.canAddPasses()
    }
}

/// D243: the one place an `opens` becomes navigation. A tab is chosen, an https address goes to the browser, and the
/// app's screens and the owner's pages are pushed (the stack needs `.waqarPanelDestinations()`). Where it cannot open
/// now (`none`, a switch off, a hidden page), `label(false)` is drawn and a tap does nothing.
struct WaqarOpensButton<Label: View>: View {
    let opens: WaqarOpens
    let label: (Bool) -> Label

    @EnvironmentObject private var router: WaqarRouter
    @EnvironmentObject private var session: WaqarSession
    @ObservedObject private var panel = WaqarPanel.shared
    @Environment(\.openURL) private var openURL

    init(_ opens: WaqarOpens, @ViewBuilder label: @escaping (Bool) -> Label) {
        self.opens = opens
        self.label = label
    }

    var body: some View {
        if !opens.isOpen(in: panel.config) {
            label(false)
        } else if let route = opens.route {
            NavigationLink(value: route) { label(true) }
                .buttonStyle(.plain)
        } else {
            Button(action: go) { label(true) }
                .buttonStyle(.plain)
        }
    }

    private func go() {
        // The tab bar's own change (its fade, and the mushaf at the reading position for the Quran).
        let tab = WaqarReveal.tabSelection(router)
        switch opens {
        case .link(let url): openURL(url)
        case .app(let url): router.open(url, readingPosition: session.readingPosition)
        case .quran: tab.wrappedValue = .quran
        case .adhkar: tab.wrappedValue = .adhkar
        case .qibla: tab.wrappedValue = .qibla
        default: break
        }
    }
}

extension View {
    /// D243: the screens an `opens` can push, registered once on a stack's first page.
    func waqarPanelDestinations() -> some View {
        navigationDestination(for: WaqarPanelRoute.self) { route in WaqarPanelDestination(route: route) }
    }
}

private struct WaqarPanelDestination: View {
    let route: WaqarPanelRoute

    var body: some View {
        switch route {
        case .prayerTimes: PrayerTimesSettingsView().waqarPage(.prayer)
        case .ramadan: RamadanScreen().waqarPage(.ramadan)
        case .umrah: UmrahScreen().waqarPage(.umrah)
        case .shareCards: WaqarShareScreen().waqarPage(.share)
        case .walletCards: WaqarWalletCardsScreen().waqarPage(.more)
        case .notifications: NotificationSettingsView().waqarPage(.settings)
        case .adhanSound: PrayerSoundInfoView().waqarPage(.settings)
        case .calendar: WaqarHijriCalendarView().waqarPage(.calendar)
        case .widgets: WaqarWidgetsHubScreen().waqarPage(.widgets)
        case .location: PrayerLocationSettingsView().waqarPage(.prayer)
        case .names: if let names = WaqarNames.shared.shown { WaqarNameScreen(names: names, only: nil).waqarPage(.names) }
        case .page(let id): WaqarPanelPageScreen(id: id).waqarPage(.more)
        }
    }
}

/// D243: an owner's picture from `panel-files`, full width; nothing until it is on the phone.
struct WaqarPanelPicture: View {
    let path: String
    var radius: CGFloat = 16
    @ObservedObject private var images = WaqarPanelImages.shared

    var body: some View {
        // Read so the picture draws once it arrives.
        let _ = images.revision
        if let image = images.image(path) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                .accessibilityHidden(true)
        }
    }
}
