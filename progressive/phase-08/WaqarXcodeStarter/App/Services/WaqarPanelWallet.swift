import Foundation

/// D243 `wallet_cards`: the list on «بطاقات المحفظة» (names, «متى», colours, order, hiding). The pass a person adds is
/// still the signed file from waqarapp.com.
enum WaqarPanelWallet {
    /// The listed cards first, then the others in the app's order, minus the hidden; never empty.
    static func cards(_ value: Any?) -> [WaqarWalletCard] {
        let own = WaqarWalletPasses.cards
        guard let list = value as? [Any] else { return own }
        var listed: [WaqarWalletCard] = []
        var seen = Set<String>()
        for entry in list {
            guard let fields = entry as? [String: Any], let id = fields["id"] as? String, !seen.contains(id),
                  let card = WaqarWalletPasses.card(id) else { continue }
            seen.insert(id)
            guard WaqarRemoteConfig.flag(fields["hidden"]) != true else { continue }
            // A bad field keeps the app's own for that field.
            let name = WaqarPanelHome.text(fields["name"], max: 60)
            let when = WaqarPanelHome.text(fields["when"], max: 80)
            listed.append(WaqarWalletCard(id: id, name: name ?? card.name, when: when ?? card.when,
                                          color: color(fields["color"]) ?? card.color,
                                          ownersName: name != nil, ownersWhen: when != nil))
        }
        let result = listed + own.filter { !seen.contains($0.id) }
        return result.isEmpty ? own : result
    }

    /// "#RRGGBB" → 0xRRGGBB.
    static func color(_ value: Any?) -> UInt32? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              text.range(of: "^#[0-9A-Fa-f]{6}$", options: .regularExpression) != nil else { return nil }
        return UInt32(text.dropFirst(), radix: 16)
    }
}

extension WaqarAppConfig {
    /// D243: the Wallet cards to show, in order.
    var walletCards: [WaqarWalletCard] { WaqarPanelWallet.cards(value("wallet_cards")) }
}
