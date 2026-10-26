import Foundation

/// A small dependency-free, Codable example to hand to Claude Code.
/// This is NOT a completed production audio client or a snapshot of live data.
public struct MP3QuranCatalog: Decodable {
    public let reciters: [MP3QuranReciter]
}

public struct MP3QuranReciter: Decodable {
    public let id: Int
    public let name: String
    public let moshaf: [MP3QuranMoshaf]
}

public struct MP3QuranMoshaf: Decodable {
    public let id: Int
    public let name: String
    public let server: String
    public let surah_total: Int
    public let surah_list: String

    /// Treat surah_list as source-of-truth, rather than assuming 114 items.
    public var availableSurahNumbers: Set<Int> {
        Set(surah_list.split(separator: ",").compactMap { part in
            guard let number = Int(part.trimmingCharacters(in: .whitespacesAndNewlines)),
                  (1...114).contains(number) else { return nil }
            return number
        })
    }

    public func offersSurah(_ number: Int) -> Bool {
        availableSurahNumbers.contains(number)
    }

    public var isHafs: Bool {
        let normal = name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "ar"))
        return normal.contains("حفص") || normal.contains("hafs")
    }

    /// The service must validate the returned CDN's actual file naming and content type
    /// before it creates streaming URLs; a base `server` alone is not a validated track.
    public var validatedServerBaseURL: URL? {
        guard let url = URL(string: server), url.scheme == "https",
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }
}

public enum ApprovedReciters {
    public static let namesArabic: [String] = [
        "ياسر الدوسري", "عمر بن ضياء", "هزاع البلوشي",
        "ماهر المعيقلي", "عبدالله البعيجان"
    ]
}
