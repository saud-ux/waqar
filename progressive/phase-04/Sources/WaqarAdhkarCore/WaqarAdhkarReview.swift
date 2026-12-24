import Foundation
import WaqarWords

/// Auditable review stage of one candidate, derived ONLY from recorded fields
/// (`review`, `rights`, `publishApproved`). An automated check can never advance it:
/// `scholarReviewed` needs a named human reviewer and date on both text and repetition.
public enum WaqarAdhkarReviewStatus: String, Codable, CaseIterable, Sendable {
    case candidate = "candidate"
    case sourceVerified = "source_verified"
    case rightsCleared = "rights_cleared"
    case scholarReviewed = "scholar_reviewed"
    case approvedForRelease = "approved_for_release"
    case rejected = "rejected"
}

public extension AdhkarItem {
    var reviewStatus: WaqarAdhkarReviewStatus {
        if review.textStatus == "rejected" || review.repeatStatus == "rejected" || rights.status == "rejected" {
            return .rejected
        }
        if mayPublish(verifiedQuranCorpus: true) { return .approvedForRelease }
        let humanReviewed = review.textStatus == "approved" && review.repeatStatus == "approved"
            && !(review.reviewer ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !(review.reviewDate ?? "").isEmpty
        if humanReviewed { return .scholarReviewed }
        if rights.status == "cleared_for_app_distribution" { return .rightsCleared }
        if review.textStatus == "source_verified" { return .sourceVerified }
        return .candidate
    }
}

/// The eight owner-approved user-facing sections: six since D16, plus «الرقية الشرعية» and
/// «أدعية المرض» (D193). Source categories are mapped explicitly; an unmapped source category is
/// reported, never guessed.
public enum WaqarAdhkarSection: String, CaseIterable, Identifiable, Sendable {
    case morning, evening, afterPrayer, sleepAndWaking, mosque, variousDuas, ruqyah, sickness, karb
    public var id: String { rawValue }

    /// Its name in the language on screen.
    public var title: String { tr(titleArabic) }

    public var titleArabic: String {
        switch self {
        case .morning: return "أذكار الصباح"
        case .evening: return "أذكار المساء"
        case .afterPrayer: return "أذكار بعد الصلاة"
        case .sleepAndWaking: return "أذكار النوم والاستيقاظ"
        case .mosque: return "أذكار المسجد"
        case .variousDuas: return "أدعية متنوعة"
        case .ruqyah: return "الرقية الشرعية"
        case .sickness: return "أدعية المرض"
        case .karb: return "أدعية الكرب"
        }
    }

    /// Source category ids (from `waqar_adhkar_candidates_ar.json`) shown in this section.
    public var sourceCategoryIDs: Set<String> {
        switch self {
        case .morning: return ["morning"]
        case .evening: return ["evening"]
        case .afterPrayer: return ["after_prayer"]
        case .sleepAndWaking: return ["sleep", "wake"]
        case .mosque: return ["mosque_going", "mosque_entry", "mosque_exit"]
        case .variousDuas: return ["restroom_entry", "restroom_exit", "wudu_before", "wudu_after", "home_exit",
                                   "home_entry", "distress", "travel", "iftar", "rain", "food"]
        // D196: the owner's list: 18 passages of the Quran (official text), then the prophetic ruqyah from
        // Hisn al-Muslim (ch. 49, 124, 48, 104, 30, 128, 28) and Riyad al-Salihin 902 and 908.
        case .ruqyah: return ["ruqyah_quran", "ruqyah_visit", "ruqyah_pain", "ruqyah_prophet", "ruqyah_sunnah",
                              "ruqyah_stop", "ruqyah_fear", "ruqyah_shayatin", "ruqyah_sleep", "ruqyah_jibril"]
        // D193: what the sick person says for themselves: the prayer of Ayyub (Al-Anbiya 83), the
        // dua for pain in the body (Hisn ch. 124), asking for wellbeing (ch. 27) and for an affliction (ch. 53).
        // D195: al-Fatiha, Ayat al-Kursi and the three Quls read over oneself, and the sourced duas for
        // distress (ch. 35), worry (ch. 34), a hard matter (ch. 43), «حسبنا الله» (ch. 36) and the hawqala (ch. 130).
        case .sickness: return ["sick_quran", "pain", "sick_wellbeing", "sick_distress", "sick_worry", "sick_hardship",
                                "sick_trust", "sick_hawqala", "calamity"]
        // D249: distress (Hisn ch. 35), worry (ch. 34), a hard matter (ch. 43), «حسبنا الله» (ch. 36), the
        // hawqala (ch. 130) and an affliction (ch. 53): the words approved in D195, in a section of their own.
        case .karb: return ["karb_distress", "karb_worry", "karb_hardship", "karb_trust", "karb_hawqala", "karb_calamity"]
        }
    }

    public static func section(forSourceCategory id: String) -> WaqarAdhkarSection? {
        allCases.first { $0.sourceCategoryIDs.contains(id) }
    }
}

public extension AdhkarCatalog {
    /// Source categories that no user-facing section claims (must be empty).
    func unmappedCategoryIDs() -> [String] {
        categories.map(\.id).filter { WaqarAdhkarSection.section(forSourceCategory: $0) == nil }
    }

    /// All candidates of a section, whatever their status (for counts and the reviewer report only).
    func candidates(in section: WaqarAdhkarSection) -> [AdhkarItem] {
        entries.filter { section.sourceCategoryIDs.contains($0.categoryId) }
    }

    /// The ONLY entries the app may display: approved for release by the full gate.
    /// Quran-passage entries also require a verified Quran corpus to be available.
    func releasedItems(in section: WaqarAdhkarSection, verifiedQuranCorpus: Bool) -> [AdhkarItem] {
        candidates(in: section).filter {
            $0.mayPublish(verifiedQuranCorpus: verifiedQuranCorpus)
                && WaqarDhikrPresentation.isSuitable($0, in: section)
        }
    }
}
