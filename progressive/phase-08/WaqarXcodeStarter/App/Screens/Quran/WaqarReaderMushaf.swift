import Foundation

/// D253 (owner, 2026-12-25): the reader has two mushafs, chosen in its «⋯» menu and remembered.
/// «مصحف المدينة» keeps every page on one screen, so each screen ends where a verse ends, and its text has one size.
/// «مصحف بخط متغيّر» is the reader as it was: four sizes, the system's large text, and a page that may take more than
/// one screen. D261 (2026-12-26): «مصحف المدينة» is now the 1421H print, fifteen printed lines in each page's own
/// QPC V2 font (`WaqarMadinahPrint`), and the one-screen page above while a page's font is not on the phone.
/// Android keeps the choice under the same name with the same two values.
enum WaqarReaderMushaf: String, CaseIterable {
    case madinah
    case adjustable

    /// The person's choice, kept on the phone.
    static let storageKey = "waqar.reader.mushaf"
    /// The adjustable mushaf's text size, kept while the Madinah mushaf is read.
    static let fontScaleKey = "waqar.reader.fontScale"

    /// In Arabic; the menu passes it through `tr`.
    var arabicTitle: String {
        switch self {
        case .madinah: return "مصحف المدينة"
        case .adjustable: return "مصحف بخط متغيّر"
        }
    }

    /// The size the pages are laid out at. The Madinah mushaf is always 1, the size at which a page is as large as
    /// one screen allows: neither the kept text size nor the system's large text changes it.
    func scale(fontScale: Double, systemScale: Double) -> Double {
        switch self {
        case .madinah: return 1
        case .adjustable: return fontScale * systemScale
        }
    }

    /// D253: the mushaf of someone who has not chosen one. «مصحف المدينة», except for a reader who had already
    /// picked a text size other than the usual one before the two mushafs came: nothing changes under them.
    static func initial(storedFontScale: Double?) -> WaqarReaderMushaf {
        guard let scale = storedFontScale, scale != 1 else { return .madinah }
        return .adjustable
    }

    /// D253: decides the mushaf once, the first time the reader opens after the update, and keeps the answer, so a
    /// later change of the text size never moves anyone from one mushaf to the other.
    static func settle(in defaults: UserDefaults = .standard) {
        guard defaults.string(forKey: storageKey).flatMap(WaqarReaderMushaf.init(rawValue:)) == nil else { return }
        let stored: Double? = defaults.object(forKey: fontScaleKey) == nil ? nil : defaults.double(forKey: fontScaleKey)
        defaults.set(initial(storedFontScale: stored).rawValue, forKey: storageKey)
    }
}
