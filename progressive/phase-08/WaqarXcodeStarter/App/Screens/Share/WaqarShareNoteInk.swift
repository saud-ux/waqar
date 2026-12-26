import Foundation

/// The colour of the Friday line «اقرأ سورة الكهف، وأكثر من الصلاة على النبي ﷺ.» on «سماء المدينة»
/// (owner, 2026-12-26): black, as D251 set it, or white. Chosen on the share page beside the D224 line
/// switch, remembered, and the same on the preview, the shared 1080×1920 picture and Home's Friday card.
/// Every other template keeps its own colour (Foundation only, so the unit tests compile it).
enum WaqarShareNoteInk: String, CaseIterable, Identifiable {
    case black, white

    static let storageKey = "waqar.share.fridayNoteInk"
    /// The only template whose Friday line takes the user's colour.
    static let templateID = "11-madinah-sky"

    var id: String { rawValue }
    var rgb: UInt32 { self == .black ? 0x000000 : 0xFFFFFF }

    /// Anything not stored, or not known, is black: the look before the choice existed.
    init(stored: String) { self = Self(rawValue: stored) ?? .black }

    static func offers(templateID: String) -> Bool { templateID == Self.templateID }

    /// The line's colour (and its divider's): the choice where the template offers it, else the template's own.
    static func rgb(templateID: String, own: UInt32, choice: Self) -> UInt32 {
        offers(templateID: templateID) ? choice.rgb : own
    }

    /// White on the pale sky gets a soft dark shadow so it reads; black and every other template get none.
    static func shadowed(templateID: String, choice: Self) -> Bool {
        offers(templateID: templateID) && choice == .white
    }
}
