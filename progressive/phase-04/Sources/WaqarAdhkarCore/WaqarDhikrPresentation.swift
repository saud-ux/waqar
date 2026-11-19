import Foundation

/// Presentation-only selection of the *words to recite* from the approved Hisn al-Muslim
/// source. The full, unmodified source, review, rights and repetitions stay in JSON.
/// A source note such as «وإذا أمسى قال» is an editorial instruction, not a dhikr to
/// recite aloud; show the appropriate recorded formula instead of both alternatives.
///
/// Never edit Quran verses here. Quran segments always come from the verified Mushaf.
/// Explicit selection is required: the app must not guess which prayer just finished.
public enum WaqarAfterPrayerContext: String, CaseIterable, Identifiable, Sendable {
    case fajr, dhuhr, asr, maghrib, isha
    public var id: String { rawValue }
    public var nameAr: String {
        switch self {
        case .fajr: return "الفجر"
        case .dhuhr: return "الظهر"
        case .asr: return "العصر"
        case .maghrib: return "المغرب"
        case .isha: return "العشاء"
        }
    }
    public var isDawnOrSunset: Bool { self == .fajr || self == .maghrib }
}

public enum WaqarDhikrPresentation {
    /// The source mirrors three explicitly morning-only H93/H94/H95 entries in the
    /// evening category even though their own note says «إذا أصبح» and has no night
    /// alternative. Preserve them in the catalogue for audit, but not in the evening
    /// recitation sequence. The remaining evening entries stay in source order.
    public static func isSuitable(_ item: AdhkarItem, in section: WaqarAdhkarSection) -> Bool {
        guard WaqarAdhkarSection.section(forSourceCategory: item.categoryId) == section else { return false }
        return section != .evening || !["EVENING_H93", "EVENING_H94", "EVENING_H95"].contains(item.id)
    }

    public static func title(for item: AdhkarItem, in section: WaqarAdhkarSection) -> String {
        guard section == .evening else { return item.titleAr }
        switch item.id {
        case "EVENING_H77": return "أمسينا وأمسى الملك لله"
        case "EVENING_H78": return "اللهم بك أمسينا وبك أصبحنا"
        case "EVENING_H80": return "اللهم إني أمسيت أشهدك"
        case "EVENING_H81": return "اللهم ما أمسى بي من نعمة"
        case "EVENING_H89": return "أمسينا وأمسى الملك لله رب العالمين"
        case "EVENING_H90": return "أمسينا على فطرة الإسلام"
        default: return item.titleAr
        }
    }

    /// Text segments only; Quran segments are rendered separately, unchanged.
    /// Morning, evening and after-prayer show only the words to recite: the source's notes on how
    /// many times or after which prayer repeat what the counter and the usage note already say
    /// (owner, 2026-11-19: no repeated instructions). Other sections keep the source text.
    public static func recitation(from raw: String, itemID: String,
                                  section: WaqarAdhkarSection) -> String {
        guard section == .morning || section == .evening || section == .afterPrayer else { return raw }

        // H78/H89 record their COMPLETE evening wording after «وإذا أمسى قال».
        // Use the source's own full alternative rather than reconstructing a prayer.
        if section == .evening, ["EVENING_H78", "EVENING_H89"].contains(itemID),
           let recorded = eveningAlternative(in: raw) {
            return recorded
        }

        let spoken: String
        if let open = raw.range(of: "(("),
           let close = raw.range(of: "))", range: open.upperBound..<raw.endIndex) {
            // Excludes editorial footnotes and how-many-times notes after the closing
            // markers. Repeat counts have their own separate, approved UI control.
            spoken = String(raw[open.upperBound..<close.lowerBound])
        } else {
            // These are e.g. «أعوذ بالله ...» and Quran surah separators.
            spoken = raw
        }
        var result = spoken.trimmingCharacters(in: .whitespacesAndNewlines)
        if result == "." || result == "،" || isRepetitionNote(result) { return "" }
        // A Quran separator may be prefixed with a full stop or comma from the source export.
        if result.hasPrefix(". ") || result.hasPrefix("، ") { result.removeFirst(2) }
        if result.hasPrefix("،") { result.removeFirst() }
        // H70's closing «بعد كل صلاة»: the after-prayer note already says when, and how often.
        if section == .afterPrayer, itemID == "AFTER_PRAYER_H70", !result.contains("بسم") { return "" }

        guard section == .evening else { return result }
        // Only the variants explicitly signalled by the same source notes are
        // changed. Do not globally replace religious words.
        switch itemID {
        case "EVENING_H77":
            result = result.replacingOccurrences(of: "أَصْبَحْنَا وَأَصْبَحَ",
                                                  with: "أَمْسَيْنَا وَأَمْسَى")
            result = result.replacingOccurrences(of: "هَذَا الْيَوْمِ",
                                                  with: "هَذِهِ اللَّيْلَةِ")
            result = result.replacingOccurrences(of: "بَعْدَهُ", with: "بَعْدَهَا")
        case "EVENING_H80":
            result = result.replacingOccurrences(of: "أَصْبَحْتُ أُشْهِدُكَ",
                                                  with: "أَمْسَيْتُ أُشْهِدُكَ")
        case "EVENING_H81":
            result = result.replacingOccurrences(of: "مَا أَصْبَحَ بِي",
                                                  with: "مَا أَمْسَى بِي")
        case "EVENING_H90":
            result = result.replacingOccurrences(of: "أَصْبَحْنا عَلَى",
                                                  with: "أَمْسَيْنَا عَلَى")
        default: break
        }
        return result
    }

    /// A segment that only says how many times, e.g. «(ثلاثَ مرَّاتٍ).»: the counter shows that.
    public static func isRepetitionNote(_ text: String) -> Bool {
        let bare = String(String.UnicodeScalarView(text.unicodeScalars.filter {
            !(0x064B...0x0652).contains($0.value) && $0.value != 0x0670
        }))
        return bare.range(of: #"^\(\s*(ثلاث|سبع|عشر|أربع|مائة|مئة)\s*مر(ات|ة|تين)\s*\)\.?$"#,
                          options: .regularExpression) != nil
    }

    /// A single daily Dhikr H96 target spans the morning AND evening display.
    /// Previously they were tracked as two independent 100-count requirements.
    public static func sharedDailyIstighfarCount(morning: Int, evening: Int) -> Int {
        min(100, max(0, morning) + max(0, evening))
    }

    public static func isSharedDailyIstighfar(id: String) -> Bool {
        id == "MORNING_H96" || id == "EVENING_H96"
    }

    /// The alternate H92 wording allows 1 repetition upon fatigue; the default remains ten.
    public static func permitsOneWhenTired(id: String) -> Bool {
        id == "MORNING_H92" || id == "EVENING_H92"
    }

    /// Selects the last prayer whose *calculated adhan time has passed*. Callers supply
    /// the authenticated prayer schedule for today plus yesterday (pre-Fajr fallback).
    /// Never infer whether the user actually performed the prayer.
    public static func lastEnteredPrayer(
        at now: Date,
        entries: [(prayer: WaqarAfterPrayerContext, time: Date)]
    ) -> (prayer: WaqarAfterPrayerContext, time: Date)? {
        entries.filter { $0.time <= now }
            .max(by: { $0.time < $1.time })
    }

    /// For Chapter 25, show only the entries applicable to the prayer the reader selected.
    public static func isSuitableAfterPrayer(_ item: AdhkarItem, prayer: WaqarAfterPrayerContext) -> Bool {
        guard item.categoryId == "after_prayer" else { return false }
        switch item.id {
        case "AFTER_PRAYER_H72": return prayer.isDawnOrSunset
        case "AFTER_PRAYER_H73": return prayer == .fajr
        default: return true
        }
    }

    /// Mu'awwidhat (H70): once after Dhuhr/Asr/Isha and three times after Fajr/Maghrib.
    public static func afterPrayerRepetitionTarget(_ item: AdhkarItem, prayer: WaqarAfterPrayerContext) -> Int {
        item.id == "AFTER_PRAYER_H70" && prayer.isDawnOrSunset ? 3 : item.repeatCount
    }

    /// Chapter 25, H66: say istighfar THREE times, then the separate salutation ONCE.
    /// Do not present the whole source paragraph as one 1-tap recitation.
    public static let afterPrayerIstighfarTarget = 4

    public static func afterPrayerIstighfarStep(at completed: Int) -> (text: String, label: String, step: Int, target: Int) {
        if completed < 3 {
            return ("أَسْتَغْفِرُ اللَّهَ", "الاستغفار", max(0, completed), 3)
        }
        return ("اللَّهُمَّ أَنْتَ السَّلَامُ، وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ",
                "دعاء ما بعد الاستغفار", min(completed - 3, 1), 1)
    }

    /// Official Hisn post-prayer tasbih (chapter 25): three DIFFERENT remembrances,
    /// each 33 times, followed by one closing tahlil. A single 33-step counter for the
    /// concatenated source paragraph would be religiously and functionally misleading.
    public static let afterPrayerTasbihTarget = 100

    public static func afterPrayerTasbihStep(at completed: Int) -> (text: String, label: String, step: Int, target: Int) {
        switch max(0, completed) {
        case 0..<33:
            return ("سُبْحَانَ اللَّهِ", "التسبيح", min(completed, 33), 33)
        case 33..<66:
            return ("الْحَمْدُ لِلَّهِ", "التحميد", completed - 33, 33)
        case 66..<99:
            return ("اللَّهُ أَكْبَرُ", "التكبير", completed - 66, 33)
        default:
            return ("لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ",
                    "التهليل الختامي", min(max(completed - 99, 0), 1), 1)
        }
    }

    /// Hisn chapter 28, H106: 33 tasbih + 33 tahmid + 34 takbir, not
    /// one repetition of the whole paragraph (100 individual taps).
    public static let beforeSleepTasbihTarget = 100

    public static func beforeSleepTasbihStep(at completed: Int) -> (text: String, label: String, step: Int, target: Int) {
        switch max(0, completed) {
        case 0..<33:
            return ("سُبْحَانَ اللَّهِ", "التسبيح", min(completed, 33), 33)
        case 33..<66:
            return ("الْحَمْدُ لِلَّهِ", "التحميد", completed - 33, 33)
        default:
            return ("اللَّهُ أَكْبَرُ", "التكبير", min(completed - 66, 34), 34)
        }
    }

    /// Notes taken from the same official Hisn sections, not extra supplications.
    /// They distinguish an internally repeated phrase from a whole-card counter.
    public static func sourceUsageNote(itemID: String) -> String? {
        switch itemID {
        case "AFTER_PRAYER_H66":
            return "الاستغفار ثلاث مرات، ثم دعاء «اللهم أنت السلام»."
        case "AFTER_PRAYER_H69":
            return "يحسب العداد التسبيح 33 مرة، ثم التحميد 33 مرة، ثم التكبير 33 مرة، ثم التهليل مرة واحدة."
        case "SLEEP_H106":
            return "قبل النوم: 33 تسبيحة، ثم 33 تحميدة، ثم 34 تكبيرة. يتغير النص المعروض تلقائيًا عند نهاية كل مرحلة."
        case "AFTER_PRAYER_H72":
            return "خاص بما بعد صلاتَي الفجر والمغرب."
        case "AFTER_PRAYER_H73":
            return "خاص بما بعد صلاة الفجر."
        default:
            return nil
        }
    }

    private static func eveningAlternative(in source: String) -> String? {
        guard let start = source.range(of: "وإذا أمسى قال:"),
              let end = source[start.upperBound...].firstIndex(of: "]") else { return nil }
        let text = String(source[start.upperBound..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || text.contains("...") ? nil : text
    }
}
