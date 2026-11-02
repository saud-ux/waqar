import Foundation

/// Owner decision D6: visible numbers use Arabic-Indic digits (٠١٢٣٤٥٦٧٨٩).
/// Use only for text shown to people, never for identifiers, storage keys or URLs.
public enum WaqarArabic {
    /// Locale for system-formatted dates and times: Saudi Arabic with Arabic-Indic digits.
    public static let locale = Locale(identifier: "ar_SA@numbers=arab")

    private static let arabicIndic: [Character] = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]

    /// Converts the ASCII digits of `value` to Arabic-Indic digits ("604" → "٦٠٤").
    public static func digits(_ value: Int) -> String { digits(String(value)) }

    /// Converts every ASCII digit in `text`; other characters are unchanged.
    public static func digits(_ text: String) -> String {
        String(text.map { character in
            guard let ascii = character.asciiValue, (48...57).contains(ascii) else { return character }
            return arabicIndic[Int(ascii - 48)]
        })
    }

    /// Whole-number percentage with the Arabic percent sign: 0.28 → "٢٨٪". Clamped to 0...100.
    public static func percent(_ fraction: Double) -> String {
        let value = fraction.isFinite ? Int((min(max(fraction, 0), 1) * 100).rounded()) : 0
        return digits(value) + "٪"
    }

    /// Locale for the Home numbers in Western digits (owner decision D15, an exception to D6).
    public static let westernDigitsLocale = Locale(identifier: "ar_SA@numbers=latn")

    /// Home numbers only (D15): Arabic-Indic digits and the Arabic percent sign back to Western ones,
    /// e.g. "٢٨٪" → "28%", "٤:٥٠ ص" → "4:50 ص". Other characters are unchanged.
    public static func westernDigits(_ text: String) -> String {
        String(text.map { character in
            if character == "٪" { return "%" }
            guard let index = arabicIndic.firstIndex(of: character) else { return character }
            return Character(String(index))
        })
    }

    /// Truthful progress percentage that never exaggerates: "٠٪" only for no progress,
    /// "أقل من ١٪" for positive progress below 1%, otherwise rounded DOWN, "١٠٠٪" only when complete.
    public static func progressPercent(_ fraction: Double) -> String {
        guard fraction.isFinite, fraction > 0 else { return "٠٪" }
        if fraction >= 1 { return "١٠٠٪" }
        if fraction < 0.01 { return "أقل من ١٪" }
        return digits(min(99, Int((fraction * 100).rounded(.down)))) + "٪"
    }

    /// Counted noun following Arabic number agreement:
    /// 1 → singular + "واحدة/واحد", 2 → dual, 3–10 → plural, 11–99 → singular;
    /// above 100 the last two digits decide (e.g. 604 → plural, 611 → singular).
    public static func count(_ value: Int, singular: String, dual: String, plural: String,
                             one: String? = nil) -> String {
        switch value {
        case 1: return one ?? "\(singular) واحدة"
        case 2: return dual
        default:
            let lastTwo = abs(value) % 100
            let noun = (3...10).contains(lastTwo) ? plural : singular
            return "\(digits(value)) \(noun)"
        }
    }

    /// "صفحة" with correct agreement: 1 → "صفحة واحدة", 2 → "صفحتان", 3 → "٣ صفحات", 604 → "٦٠٤ صفحات".
    public static func pages(_ value: Int) -> String {
        count(value, singular: "صفحة", dual: "صفحتان", plural: "صفحات")
    }

    /// "آية" with correct agreement: 1 → "آية واحدة", 2 → "آيتان", 7 → "٧ آيات", 286 → "٢٨٦ آية".
    public static func ayahs(_ value: Int) -> String {
        count(value, singular: "آية", dual: "آيتان", plural: "آيات")
    }
}
