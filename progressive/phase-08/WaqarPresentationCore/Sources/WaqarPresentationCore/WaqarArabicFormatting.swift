import Foundation

/// Visible numbers use Western digits (0123456789) everywhere: owner decision of 2026-11-10 (D46),
/// which replaces D6's Arabic-Indic digits. The mushaf text and its ayah marks are not touched.
/// Use only for text shown to people, never for identifiers, storage keys or URLs.
public enum WaqarArabic {
    /// Locale for system-formatted dates and times: Saudi Arabic with Western digits.
    public static let locale = Locale(identifier: "ar_SA@numbers=latn")

    private static let arabicIndic: [Character] = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]

    /// `value` in Western digits (604 → "604").
    public static func digits(_ value: Int) -> String { String(value) }

    /// `text` with any Arabic-Indic digit written as a Western one; other characters are unchanged.
    public static func digits(_ text: String) -> String {
        String(text.map { character in
            guard let index = arabicIndic.firstIndex(of: character) else { return character }
            return Character(String(index))
        })
    }

    /// Whole-number percentage with the Arabic percent sign: 0.28 → "٢٨٪". Clamped to 0...100.
    public static func percent(_ fraction: Double) -> String {
        let value = fraction.isFinite ? Int((min(max(fraction, 0), 1) * 100).rounded()) : 0
        return digits(value) + "%"
    }

    /// Home numbers only (D15): Arabic-Indic digits and the Arabic percent sign back to Western ones,
    /// e.g. "٢٨٪" → "28%", "٤:٥٠ ص" → "4:50 ص". Other characters are unchanged.
    public static func westernDigits(_ text: String) -> String {
        String(text.map { character in
            if character == "٪" { return "%" }
            guard let index = arabicIndic.firstIndex(of: character) else { return character }
            return Character(String(index))
        })
    }

    /// Home countdown (D15) in Western digits, laid out like `Text(_, style: .timer)`:
    /// 1514 → "25:14", 5114 → "1:25:14", 5 → "0:05". Negative values count as zero.
    public static func countdownClock(_ seconds: Int) -> String {
        let total = max(0, seconds)
        let (hours, minutes, secs) = (total / 3600, total / 60 % 60, total % 60)
        func two(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
        return hours > 0 ? "\(hours):\(two(minutes)):\(two(secs))" : "\(minutes):\(two(secs))"
    }

    /// Truthful progress percentage that never exaggerates: "٠٪" only for no progress,
    /// "أقل من ١٪" for positive progress below 1%, otherwise rounded DOWN, "١٠٠٪" only when complete.
    public static func progressPercent(_ fraction: Double) -> String {
        guard fraction.isFinite, fraction > 0 else { return "0%" }
        if fraction >= 1 { return "100%" }
        if fraction < 0.01 { return "أقل من 1%" }
        return digits(min(99, Int((fraction * 100).rounded(.down)))) + "%"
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

    /// How far a prayer time is from now, in whole minutes (seconds dropped, never rounded up),
    /// for the tap-to-reveal line under Home's day times. Positive = still ahead, negative = passed:
    /// 8100 → "بعد ساعتين و١٥ دقيقة", -10800 → "منذ ٣ ساعات", -30 → "منذ أقل من دقيقة".
    /// Nouns take the genitive after «بعد/منذ» (ساعتين، دقيقتين).
    public static func relativeTime(seconds: Int) -> String {
        let prefix = seconds >= 0 ? "بعد" : "منذ"
        let totalMinutes = abs(seconds) / 60
        guard totalMinutes > 0 else { return "\(prefix) أقل من دقيقة" }
        let (hours, minutes) = (totalMinutes / 60, totalMinutes % 60)
        var parts: [String] = []
        if hours > 0 {
            parts.append(count(hours, singular: "ساعة", dual: "ساعتين", plural: "ساعات", one: "ساعة"))
        }
        if minutes > 0 {
            parts.append(count(minutes, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق", one: "دقيقة"))
        }
        return "\(prefix) " + parts.joined(separator: " و")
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
