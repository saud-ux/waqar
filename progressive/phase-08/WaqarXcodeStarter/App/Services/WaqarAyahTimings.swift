import Foundation

/// MP3Quran per-ayah timings for the recordings the app streams (`mp3quran_ayah_timings.json`,
/// made by progressive/phase-08/tools/fetch_ayah_timings.py). A reciter is included only when the
/// timed recording is the same moshaf folder as its verified tracks, so the full player follows the
/// recitation verse by verse for those reciters and never guesses for the others.
enum WaqarAyahTimings {
    struct Surah: Decodable {
        /// Each ayah's start in milliseconds, ayah 1 first.
        let starts: [Int]
        /// The last ayah's end in milliseconds.
        let end: Int
    }

    private struct File: Decodable {
        struct Reciter: Decodable {
            let moshaf: Int
            let surahs: [String: Surah]
        }
        let reciters: [String: Reciter]
    }

    private static let file: File? = {
        guard let url = Bundle.main.url(forResource: "mp3quran_ayah_timings", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(File.self, from: data)
    }()

    /// Timings for this exact recording, or nil when none were published for it.
    static func timings(reciterKey: String, moshaf: Int, surah: Int) -> Surah? {
        guard let reciter = file?.reciters[reciterKey], reciter.moshaf == moshaf else { return nil }
        return reciter.surahs[String(surah)]
    }

    /// The ayah being recited at `seconds`, or nil before ayah 1 (the isti'adha and Basmala).
    static func ayah(at seconds: Double, in surah: Surah) -> Int? {
        let ms = Int(seconds * 1000)
        guard let first = surah.starts.first, ms >= first else { return nil }
        var low = 0, high = surah.starts.count - 1
        while low < high {
            let mid = (low + high + 1) / 2
            if surah.starts[mid] <= ms { low = mid } else { high = mid - 1 }
        }
        return low + 1
    }
}
