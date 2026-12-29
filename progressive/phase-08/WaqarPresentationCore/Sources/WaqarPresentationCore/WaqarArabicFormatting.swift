import Foundation
import WaqarWords

/// Visible numbers use Western digits (0123456789) everywhere: owner decision of 2026-11-10 (D46),
/// which replaces D6's Arabic-Indic digits. The mushaf text and its ayah marks are not touched.
/// Use only for text shown to people, never for identifiers, storage keys or URLs.
public enum WaqarArabic {
    /// Locale for system-formatted dates and times: Saudi Arabic with Western digits, or the language
    /// on screen (D215).
    public static var locale: Locale {
        switch WaqarWords.language {
        case .arabic: return Locale(identifier: "ar_SA@numbers=latn")
        case .english: return Locale(identifier: "en_US")
        // Persian's own calendar is the solar Hijri one; the app writes Gregorian and Umm al-Qura dates (D282).
        case let language where language.code == "fa": return Locale(identifier: "fa@calendar=gregorian;numbers=latn")
        case let language: return Locale(identifier: "\(language.code)@numbers=latn")
        }
    }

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
        if fraction < 0.01 { return tr("أقل من 1%") }
        return digits(min(99, Int((fraction * 100).rounded(.down)))) + "%"
    }

    /// Counted noun following Arabic number agreement:
    /// 1 → singular + "واحدة/واحد", 2 → dual, 3–10 → plural, 11–99 → singular;
    /// above 100 the last two digits decide (e.g. 604 → plural, 611 → singular).
    /// Another language has the number and its own form for it (`WaqarWords.counted`).
    public static func count(_ value: Int, singular: String, dual: String, plural: String,
                             one: String? = nil) -> String {
        guard WaqarWords.isArabic else { return "\(digits(value)) \(unit(value, singular: singular, plural: plural))" }
        switch value {
        case 1: return one ?? "\(singular) واحدة"
        case 2: return dual
        default: return "\(digits(value)) \(unit(value, singular: singular, plural: plural))"
        }
    }

    /// The word beside a number that is written apart.
    public static func unit(_ value: Int, singular: String, plural: String) -> String {
        if WaqarWords.isArabic { return (3...10).contains(abs(value) % 100) ? plural : singular }
        return WaqarWords.counted(value, singular: singular, plural: plural)
    }

    /// «يوم»، «يومين»، «5 أيام»، «97 يومًا»: the span after «بعد» or «قبل».
    public static func days(_ value: Int) -> String {
        if WaqarWords.isArabic, value > 10 { return "\(digits(value)) يومًا" }
        return count(value, singular: "يوم", dual: "يومين", plural: "أيام", one: "يوم")
    }

    private static let hijriMonths = ["محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى", "جمادى الآخرة",
                                      "رجب", "شعبان", "رمضان", "شوال", "ذو القعدة", "ذو الحجة"]

    /// The Hijri month's name in the language on screen (1…12).
    public static func hijriMonthName(_ month: Int) -> String {
        hijriMonths.indices.contains(month - 1) ? tr(hijriMonths[month - 1]) : ""
    }

    /// The Hijri month's name in another language; nil in Arabic, which keeps the system's own.
    public static func hijriMonth(_ month: Int) -> String? {
        guard !WaqarWords.isArabic, hijriMonths.indices.contains(month - 1) else { return nil }
        return tr(hijriMonths[month - 1])
    }

    /// A Gregorian day in full: «29 ديسمبر 2026», and in the other languages in their own order and form: «29. Dezember 2026»,
    /// «29 декабря 2026 г.». A month with its year and no day is another form (`monthAndYear`).
    public static func fullDay(_ date: Date, timeZone: TimeZone) -> String {
        gregorian(date, timeZone, WaqarWords.language == .arabic || WaqarWords.language == .english ? nil : "dMMMMy", fixed: "d MMMM y")
    }

    /// «ديسمبر 2026», «декабрь 2026»: the month standing by itself, as a header.
    public static func monthAndYear(_ date: Date, timeZone: TimeZone) -> String { gregorian(date, timeZone, nil, fixed: "LLLL y") }

    /// The month alone, as a header.
    public static func monthAlone(_ date: Date, timeZone: TimeZone) -> String { gregorian(date, timeZone, nil, fixed: "LLLL") }

    private static func gregorian(_ date: Date, _ timeZone: TimeZone, _ template: String?, fixed: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        if let template { formatter.setLocalizedDateFormatFromTemplate(template) } else { formatter.dateFormat = fixed }
        return digits(formatter.string(from: date))
    }

    /// «ص» or «م», the 24-hour `hour`'s half of the day.
    public static func half(hour: Int) -> String { hour < 12 ? tr("ص") : tr("م") }

    /// How far a prayer time is from now, in whole minutes (seconds dropped, never rounded up),
    /// for the tap-to-reveal line under Home's day times. Positive = still ahead, negative = passed:
    /// 8100 → "بعد ساعتين و١٥ دقيقة", -10800 → "منذ ٣ ساعات", -30 → "منذ أقل من دقيقة".
    /// Nouns take the genitive after «بعد/منذ» (ساعتين، دقيقتين).
    public static func relativeTime(seconds: Int) -> String {
        let totalMinutes = abs(seconds) / 60
        guard totalMinutes > 0 else { return seconds >= 0 ? tr("بعد أقل من دقيقة") : tr("منذ أقل من دقيقة") }
        let (hours, minutes) = (totalMinutes / 60, totalMinutes % 60)
        var parts: [String] = []
        if hours > 0 {
            parts.append(count(hours, singular: "ساعة", dual: "ساعتين", plural: "ساعات", one: "ساعة"))
        }
        if minutes > 0 {
            parts.append(count(minutes, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق", one: "دقيقة"))
        }
        let span = parts.joined(separator: tr(" و"))
        return seconds >= 0 ? tr("بعد {}", span) : tr("منذ {}", span)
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

/// D275 (owner, 2026-12-29: «مشكله الالوان والخطوط»): a surah's name for a widget's own typeface, without the mushaf's marks:
/// the system's face sets them apart from their letters («الشَّرۡح ِ»). Only names; the Quran's text is never passed here.
public enum WaqarPlainName {
    public static func of(_ name: String) -> String {
        var plain = String.UnicodeScalarView()
        for scalar in name.unicodeScalars {
            switch scalar.value {
            case 0x0653 where plain.last == "\u{0627}":
                plain.removeLast()
                plain.append("\u{0622}")
            case 0x0640, 0x064B...0x065F, 0x0670, 0x06D6...0x06ED: continue
            case 0x0671: plain.append("\u{0627}")
            default: plain.append(scalar)
            }
        }
        // «سبأ» and «النبأ», as the names are said by themselves.
        return String(plain).split(separator: " ", omittingEmptySubsequences: false)
            .map { $0.hasSuffix("بإ") ? $0.dropLast() + "أ" : $0 }.joined(separator: " ")
    }
}

extension WaqarWidgetSnapshot {
    /// The surah of the saved place, in plain letters.
    public var quranSurahPlain: String? { quranSurahName.map(WaqarPlainName.of) }
}
