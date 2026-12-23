import Foundation

public extension ResolvedReciter {
    /// D243: a reciter the owner adds from the control panel (id "r-…"): every surah, read from `server`
    /// (an mp3quran.net address checked by the app), shown as listed.
    static func panelReciter(key: String, name: String, server: String) -> ResolvedReciter {
        ResolvedReciter(ownerKey: key, nameArabic: name, status: .listed, providerReciterID: nil, providerMoshafID: nil,
                        providerMoshafName: nil, providerServer: server, availableSurahs: Array(1...114),
                        metadataWarning: nil)
    }
}
