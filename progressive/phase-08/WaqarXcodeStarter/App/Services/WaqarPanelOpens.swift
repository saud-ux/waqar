import Foundation
import WaqarPresentationCore

/// D243: where a tap on something the owner placed goes (`opens` in docs/backend/app-config/D243-apps.md). Home
/// cards, More link rows, page buttons and the announcement all read it here. Unknown or bad → `.none`.
enum WaqarOpens: Hashable {
    case none, quran, adhkar, qibla, prayerTimes, ramadan, umrah, shareCards, walletCards, notifications, adhanSound, calendar
    // D267
    case widgets, location, names
    /// One of the app's own links, such as `waqar://quran/page/293`.
    case app(URL)
    case page(String)
    case link(URL)

    static let places: [String: WaqarOpens] = [
        "none": .none, "quran": .quran, "adhkar": .adhkar, "qibla": .qibla, "prayer_times": .prayerTimes,
        "ramadan": .ramadan, "umrah": .umrah, "share_cards": .shareCards, "wallet_cards": .walletCards,
        "notifications": .notifications, "adhan_sound": .adhanSound, "calendar": .calendar,
        "widgets": .widgets, "location": .location, "names": .names,
    ]

    static func parse(_ value: Any?) -> WaqarOpens {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) else { return .none }
        if let known = places[text] { return known }
        if text.hasPrefix("page:") {
            let id = String(text.dropFirst(5))
            return WaqarPanelPages.isID(id) ? .page(id) : .none
        }
        if text.hasPrefix("waqar://") {
            guard let url = URL(string: text), WaqarDeepLink.parse(url) != nil else { return .none }
            return .app(url)
        }
        // The same check as D240's announcement link.
        if let url = WaqarRemoteConfig.safeLink(text) { return .link(url) }
        return .none
    }

    var isLink: Bool {
        if case .link = self { return true }
        return false
    }

    /// The D243 switch that must be on for this place to open, if any.
    var feature: String? {
        switch self {
        case .ramadan: return WaqarPanelSwitches.ramadan
        case .umrah: return WaqarPanelSwitches.umrah
        case .shareCards: return WaqarPanelSwitches.shareCards
        case .walletCards: return WaqarPanelSwitches.walletCards
        default: return nil
        }
    }

    /// True when a tap can go there now: not "none", its switch on, and a page that exists and is not hidden.
    func opens(in config: WaqarAppConfig) -> Bool {
        switch self {
        case .none: return false
        case .page(let id): return config.panelPages.contains { $0.id == id }
        default: return feature.map(config.allows) ?? true
        }
    }
}

extension WaqarAppConfig {
    /// D243: the announcement's `opens`, nil when it has none (then D240's `link` is used). It wins over `link`.
    var announcementOpens: WaqarOpens? {
        guard announcement != nil, let fields = value("announcement") as? [String: Any], fields["opens"] != nil else { return nil }
        return WaqarOpens.parse(fields["opens"])
    }
}
