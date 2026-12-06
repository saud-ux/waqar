import Foundation

/// Prayer-time calculation methods offered to the user. Raw values match Adhan Swift's
/// `CalculationMethod` cases so the app adapter maps them one-to-one, except `morocco`, which
/// Adhan does not define: the adapter builds its parameters (Fajr 19°, Isha 17°, Dhuhr +5 min).
public enum WaqarCalculationMethod: String, CaseIterable, Codable, Hashable, Sendable {
    case ummAlQura, muslimWorldLeague, egyptian, karachi, dubai, kuwait, qatar
    case singapore, turkey, tehran, northAmerica, moonsightingCommittee
    /// Morocco's Ministry of Habous and Islamic Affairs (D147).
    case morocco

    public var arabicName: String {
        switch self {
        case .ummAlQura: return "أم القرى (مكة المكرمة)"
        case .muslimWorldLeague: return "رابطة العالم الإسلامي"
        case .egyptian: return "الهيئة المصرية العامة للمساحة"
        case .karachi: return "جامعة العلوم الإسلامية بكراتشي"
        case .dubai: return "الإمارات (دبي)"
        case .kuwait: return "الكويت"
        case .qatar: return "قطر"
        case .singapore: return "سنغافورة وماليزيا وإندونيسيا"
        case .turkey: return "تركيا (تقريب لطريقة ديانت)"
        case .tehran: return "معهد الجيوفيزياء بجامعة طهران"
        case .northAmerica: return "أمريكا الشمالية (ISNA)"
        case .moonsightingCommittee: return "لجنة رؤية الهلال"
        case .morocco: return "وزارة الأوقاف المغربية"
        }
    }
}

/// Asr shadow ratio: standard (Shafi, Maliki, Hanbali) = 1, Hanafi = 2.
public enum WaqarAsrMethod: String, CaseIterable, Codable, Hashable, Sendable {
    case standard, hanafi
    public var arabicName: String { self == .standard ? "الجمهور (ظل المثل)" : "الحنفي (ظل المثلين)" }
}

/// How Fajr and Isha are approximated when twilight does not end (high latitudes).
public enum WaqarHighLatitudeRule: String, CaseIterable, Codable, Hashable, Sendable {
    case automatic, middleOfTheNight, seventhOfTheNight, twilightAngle
    public var arabicName: String {
        switch self {
        case .automatic: return "تلقائي (حسب خط العرض)"
        case .middleOfTheNight: return "منتصف الليل"
        case .seventhOfTheNight: return "سُبع الليل"
        case .twilightAngle: return "زاوية الشفق"
        }
    }
}

/// The user's calculation preferences. `method == nil` means "automatic", which is only defined
/// inside Saudi Arabia (owner-approved Umm al-Qura). Persisted as JSON.
public struct WaqarCalculationSettings: Codable, Equatable, Sendable {
    public var method: WaqarCalculationMethod?
    public var asr: WaqarAsrMethod
    public var highLatitude: WaqarHighLatitudeRule

    public init(method: WaqarCalculationMethod? = nil, asr: WaqarAsrMethod = .standard,
                highLatitude: WaqarHighLatitudeRule = .automatic) {
        self.method = method
        self.asr = asr
        self.highLatitude = highLatitude
    }
}

public enum WaqarMethodSource: String, Codable, Sendable {
    /// Inside Saudi Arabia with no explicit choice: the owner-approved Umm al-Qura default.
    case saudiDefault
    /// Chosen by the user (anywhere, including Saudi Arabia).
    case userChoice
    /// Inside Morocco with no explicit choice: the Ministry of Habous method (owner, D147).
    case moroccoDefault
    /// Inside the United Kingdom with no explicit choice: the Moonsighting Committee method, the
    /// closest to the London Unified Prayer Timetable (owner, D179).
    case ukDefault
    /// Inside Kuwait with no explicit choice: the Kuwait method (Fajr 18°, Isha 17.5°), which matches
    /// the official Al-Ojeiri calendar within a minute for every prayer all year (owner, D187).
    case kuwaitDefault
    /// Inside the UAE with no explicit choice: the UAE (Dubai) method, within 1–2 minutes of the
    /// official Awqaf timetable for Abu Dhabi and Dubai, Asr 1–3 minutes later (owner, D187).
    case uaeDefault
}

public enum WaqarMethodResolution: Equatable, Sendable {
    case resolved(WaqarCalculationMethod, source: WaqarMethodSource)
    /// Outside Saudi Arabia, or the country is unknown, and the user has not chosen a method.
    /// No times are shown until they do. `suggested` is only highlighted in the picker.
    case needsUserChoice(suggested: WaqarCalculationMethod?)
}

/// No worldwide default has been approved by the owner (decision D10, item 6), so outside
/// Saudi Arabia, Morocco (D147), the United Kingdom (D179), Kuwait and the UAE (D187) the user must pick a method. The regional suggestions below are a PROPOSAL shown
/// as a hint in the picker; they are never applied silently. See docs/phases/PHASE_06_REPORT.md.
public enum WaqarMethodPolicy {
    public static let saudiCountryCode = "SA"
    public static let moroccoCountryCode = "MA"
    public static let ukCountryCode = "GB"
    public static let kuwaitCountryCode = "KW"
    public static let uaeCountryCode = "AE"

    public static func resolve(countryCode: String?, settings: WaqarCalculationSettings) -> WaqarMethodResolution {
        if let chosen = settings.method { return .resolved(chosen, source: .userChoice) }
        if countryCode?.uppercased() == saudiCountryCode { return .resolved(.ummAlQura, source: .saudiDefault) }
        if countryCode?.uppercased() == moroccoCountryCode { return .resolved(.morocco, source: .moroccoDefault) }
        if countryCode?.uppercased() == ukCountryCode { return .resolved(.moonsightingCommittee, source: .ukDefault) }
        if countryCode?.uppercased() == kuwaitCountryCode { return .resolved(.kuwait, source: .kuwaitDefault) }
        if countryCode?.uppercased() == uaeCountryCode { return .resolved(.dubai, source: .uaeDefault) }
        return .needsUserChoice(suggested: suggestedMethod(countryCode: countryCode))
    }

    /// Proposed regional hint (not owner-approved, never applied automatically).
    public static func suggestedMethod(countryCode: String?) -> WaqarCalculationMethod? {
        guard let code = countryCode?.uppercased(), !code.isEmpty else { return nil }
        switch code {
        case "SA": return .ummAlQura
        case "MA": return .morocco
        case "AE": return .dubai
        case "KW": return .kuwait
        case "QA": return .qatar
        case "EG": return .egyptian
        case "PK": return .karachi
        case "SG", "MY", "ID", "BN": return .singapore
        case "TR": return .turkey
        case "IR": return .tehran
        case "US", "CA", "GB": return .moonsightingCommittee
        default: return .muslimWorldLeague
        }
    }
}

/// A computed day plus the facts the UI must disclose about how it was computed.
public struct WaqarDayCalculation: Sendable {
    public let day: WaqarPrayerDay
    public let method: WaqarCalculationMethod
    /// Fajr or Isha came from a high-latitude approximation, not from the twilight angle.
    public let highLatitudeApproximation: Bool
    /// Umm al-Qura's Ramadan rule applied (Isha = Maghrib + 120 minutes).
    public let ramadanIshaRule: Bool

    public init(day: WaqarPrayerDay, method: WaqarCalculationMethod,
                highLatitudeApproximation: Bool, ramadanIshaRule: Bool) {
        self.day = day
        self.method = method
        self.highLatitudeApproximation = highLatitudeApproximation
        self.ramadanIshaRule = ramadanIshaRule
    }
}
