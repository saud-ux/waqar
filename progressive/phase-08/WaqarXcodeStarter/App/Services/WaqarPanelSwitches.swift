import Foundation

/// D243: the feature switches added to D240's `features` key. Missing = on; only a JSON false turns one off.
enum WaqarPanelSwitches {
    /// The «العمرة» row in More.
    static let umrah = "umrah"
    /// The «رمضان» row in More and the Ramadan card on Home.
    static let ramadan = "ramadan"
    /// Every way into the share cards page.
    static let shareCards = "share_cards"
    /// The «بطاقات المحفظة» row in More.
    static let walletCards = "wallet_cards"
    /// «شارك الذكر» on the adhkar page.
    static let dhikrShare = "dhikr_share"
    /// The feedback card in More.
    static let feedback = "feedback"
    /// The listening side of the Quran tab (the mushaf stays).
    static let recitations = "recitations"
    static let names = [umrah, ramadan, shareCards, walletCards, dhikrShare, feedback, recitations]

    /// The D243 switches that are off.
    static func off(_ value: Any?) -> Set<String> {
        guard let fields = value as? [String: Any] else { return [] }
        return Set(names.filter { WaqarRemoteConfig.flag(fields[$0]) == false })
    }
}

extension WaqarAppConfig {
    /// D243: false only when the panel turned `name` off; D240's three names keep working through `isOn`.
    func allows(_ name: String) -> Bool {
        if WaqarAppConfig.featureNames.contains(name) { return isOn(name) }
        return !WaqarPanelSwitches.off(value("features")).contains(name)
    }

    /// D243: the adhkar page's «مشاركة» shows while it leads somewhere: «شارك الذكر», or else the cards page.
    var showsDhikrShare: Bool { allows(WaqarPanelSwitches.dhikrShare) || allows(WaqarPanelSwitches.shareCards) }
}
