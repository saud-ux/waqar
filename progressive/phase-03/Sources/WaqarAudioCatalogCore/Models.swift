import Foundation

/// No Quran audio files are bundled; this library manages provider metadata only.
public enum WaqarApprovedAudio {
    /// Owner-approved order is contractual. Do not silently replace a reciter.
    /// D132 (owner, 2026-11-26): محمد صديق المنشاوي replaced عمر بن ضياء, who was never in the source.
    /// D175 (owner, 2026-11-30): علي جابر added last (MP3Quran reciter 76, Hafs murattal, 114 surahs).
    /// D207 (owner, 2026-12-13): بدر التركي replaced هزاع البلوشي in the same place (MP3Quran reciter 254, Hafs murattal, 114 surahs).
    public static let reciters: [ApprovedReciter] = [
        .init(key: "yasser_aldossary", nameArabic: "ياسر الدوسري", aliases: ["ياسر الدوسري"]),
        .init(key: "muhammad_alminshawi", nameArabic: "محمد صديق المنشاوي", aliases: ["محمد صديق المنشاوي"]),
        .init(key: "badr_alturki", nameArabic: "بدر التركي", aliases: ["بدر التركي"]),
        .init(key: "maher_almuaiqly", nameArabic: "ماهر المعيقلي", aliases: ["ماهر المعيقلي", "ماهر المعيقلى"]),
        .init(key: "abdullah_albuayjan", nameArabic: "عبدالله البعيجان", aliases: ["عبدالله البعيجان", "عبد الله البعيجان"]),
        .init(key: "ali_jaber", nameArabic: "علي جابر", aliases: ["علي جابر"])
    ]
    public static let adhanVoicesArabic: [String] = ["ناصر القطامي", "ياسر الدوسري"]
    public static let endpoint = URL(string: "https://www.mp3quran.net/api/v3/reciters?language=ar")!
}

public struct ApprovedReciter: Codable, Equatable, Sendable {
    public let key: String
    public let nameArabic: String
    public let aliases: [String]
}

public struct ProviderCatalog: Codable, Sendable {
    public let reciters: [ProviderReciter]
}
public struct ProviderReciter: Codable, Sendable {
    public let id: Int
    public let name: String
    public let moshaf: [ProviderMoshaf]?
}
public struct ProviderMoshaf: Codable, Sendable {
    public let id: Int
    public let name: String
    public let server: String?
    public let surah_total: Int?
    public let surah_list: String?
    public let moshaf_type: Int?

    public var isHafs: Bool {
        let arabic = normalizedArabicName(name)
        return arabic.contains("حفص") || name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en")).contains("hafs")
    }
    /// A partial/invalid list must never be interpreted as a full Mushaf.
    public var validatedSurahs: Set<Int>? {
        guard let raw = surah_list, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        var ids = Set<Int>()
        for token in raw.split(separator: ",", omittingEmptySubsequences: false) {
            guard let id = Int(token.trimmingCharacters(in: .whitespacesAndNewlines)), (1...114).contains(id) else { return nil }
            ids.insert(id)
        }
        return ids.isEmpty ? nil : ids
    }
    public var hasSafeProviderBaseURL: Bool {
        guard let server, let url = URL(string: server), url.scheme == "https", url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil, let host = url.host?.lowercased() else { return false }
        return host == "mp3quran.net" || host.hasSuffix(".mp3quran.net")
    }
}

/// Arabic normalization is for catalog matching ONLY, not for sacred Quran text.
public func normalizedArabicName(_ value: String) -> String {
    let chars = value.unicodeScalars.filter { scalar in
        let n=scalar.value
        return !((0x064B...0x065F).contains(n) || n == 0x0670 || n == 0x0640)
    }
    var output = String(String.UnicodeScalarView(chars))
    output = output.replacingOccurrences(of: "أ", with: "ا")
                   .replacingOccurrences(of: "إ", with: "ا")
                   .replacingOccurrences(of: "آ", with: "ا")
                   .replacingOccurrences(of: "ى", with: "ي")
                   .replacingOccurrences(of: "ـ", with: "")
    return output.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
}

public enum ReciterListingStatus: String, Codable, Sendable {
    case listed, missingFromCatalog, ambiguousName, noHafsRecording, invalidSurahList, unsafeServer
}

/// Availability in this structure is metadata-only; it does not authorize audio use.
public struct ResolvedReciter: Codable, Sendable {
    public let ownerKey: String
    public let nameArabic: String
    public let status: ReciterListingStatus
    public let providerReciterID: Int?
    public let providerMoshafID: Int?
    public let providerMoshafName: String?
    public let providerServer: String?
    public let availableSurahs: [Int]
    public let metadataWarning: String?
    public var canShowSurahSelector: Bool { status == .listed }
    public func offersSurah(_ number: Int) -> Bool { canShowSurahSelector && availableSurahs.contains(number) }
    /// Even if the catalog lists a surah, playback is gated by separate verified rights and exact track URL.
    public var canStreamWithoutSeparateRightsReview: Bool { false }
}

public enum WaqarReciterResolver {
    public static func resolve(_ source: ProviderCatalog) -> [ResolvedReciter] {
        WaqarApprovedAudio.reciters.map { owner in
            let aliases = Set(owner.aliases.map(normalizedArabicName))
            let matches = source.reciters.filter { aliases.contains(normalizedArabicName($0.name)) }
            func result(_ status: ReciterListingStatus, _ reciter: ProviderReciter? = nil,
                        _ moshaf: ProviderMoshaf? = nil, _ ids: [Int] = [], _ warning: String? = nil) -> ResolvedReciter {
                ResolvedReciter(ownerKey: owner.key, nameArabic: owner.nameArabic, status: status,
                                providerReciterID: reciter?.id, providerMoshafID: moshaf?.id,
                                providerMoshafName: moshaf?.name, providerServer: status == .listed ? moshaf?.server : nil,
                                availableSurahs: ids, metadataWarning: warning)
            }
            guard !matches.isEmpty else { return result(.missingFromCatalog) }
            guard matches.count == 1, let match = matches.first else { return result(.ambiguousName) }
            let hafs = (match.moshaf ?? []).filter(\.isHafs)
            guard !hafs.isEmpty else { return result(.noHafsRecording, match) }
            let candidates = hafs.compactMap { m -> (ProviderMoshaf, [Int])? in
                guard let ids = m.validatedSurahs else { return nil }; return (m, ids.sorted())
            }
            guard !candidates.isEmpty else { return result(.invalidSurahList, match) }
            // Prefer widest verified catalog coverage; stable deterministic tie-break by Mushaf ID.
            let chosen = candidates.sorted { lhs, rhs in
                lhs.1.count == rhs.1.count ? lhs.0.id < rhs.0.id : lhs.1.count > rhs.1.count
            }[0]
            guard chosen.0.hasSafeProviderBaseURL else { return result(.unsafeServer, match, chosen.0) }
            let mismatch = chosen.0.surah_total.map { $0 != chosen.1.count } ?? false
            return result(.listed, match, chosen.0, chosen.1,
                          mismatch ? "provider_surah_total_mismatch_use_surah_list" : nil)
        }
    }
}
