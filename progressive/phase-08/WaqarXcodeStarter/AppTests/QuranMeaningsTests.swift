import WaqarPresentationCore
import WaqarWords
import XCTest

/// D234: the Quran's meanings in English from QuranEnc (Rowwad Translation Center), word for word and complete.
final class QuranMeaningsTests: XCTestCase {
    private var bundle: Bundle { Bundle(for: QuranMeaningsTests.self) }

    private func english() throws -> WaqarQuranMeanings {
        try XCTUnwrap(WaqarQuranMeanings.load(.english, bundle: bundle))
    }

    func testTheFileIsRowwadFromQuranEncWithItsVersion() throws {
        let meanings = try english()
        XCTAssertEqual(meanings.language, "en")
        XCTAssertEqual(meanings.version, "1.0.22")
        XCTAssertEqual(meanings.publisher, "Rowwad Translation Center")
        XCTAssertEqual(meanings.source, "QuranEnc.com")
        XCTAssertEqual(meanings.lastUpdate, 1796818402)
        XCTAssertEqual(meanings.credit, "English Translation - Rowwad Translation Center · v1.0.22 · Source: QuranEnc.com")
        XCTAssertNil(WaqarQuranMeanings.load(.arabic, bundle: bundle), "Arabic has the Quran itself")
    }

    func testAFewVersesWordForWord() throws {
        let meanings = try english()
        XCTAssertEqual(meanings.meaning(surah: 1, ayah: 1)?.text, "In the name of Allah, the Most Compassionate, the Most Merciful.")
        XCTAssertEqual(meanings.meaning(surah: 1, ayah: 1)?.notes, "")
        XCTAssertEqual(meanings.meaning(surah: 1, ayah: 2)?.text, "All praise is due to Allah[1], the Lord[2] of the worlds[3],")
        XCTAssertTrue(meanings.meaning(surah: 2, ayah: 255)?.text.hasPrefix("Allah: none has the right to be worshiped except Him") == true)
        XCTAssertEqual(meanings.meaning(surah: 114, ayah: 6)?.text, "from among jinn and mankind[1].”")
        XCTAssertNil(meanings.meaning(surah: 1, ayah: 8))
        XCTAssertNil(meanings.meaning(surah: 115, ayah: 1))
    }

    func testEveryVerseOfTheMushafHasItsMeaning() throws {
        let meanings = try english()
        XCTAssertEqual(meanings.count, 6236)
        // The surah lengths of the Hafs mushaf, as the official database counts them.
        let ayat = [7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, 112, 78, 118, 64, 77,
                    227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55,
                    78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25,
                    22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6]
        XCTAssertEqual(ayat.reduce(0, +), 6236)
        for (index, count) in ayat.enumerated() {
            for ayah in 1...count {
                XCTAssertFalse(meanings.meaning(surah: index + 1, ayah: ayah)?.text.isEmpty ?? true, "\(index + 1):\(ayah)")
            }
            XCTAssertNil(meanings.meaning(surah: index + 1, ayah: count + 1), "surah \(index + 1) has more")
        }
    }

    func testTheCardTitleHasItsEnglish() throws {
        WaqarWords.use(.english, from: bundle)
        defer { WaqarWords.use(.arabic) }
        XCTAssertEqual(tr("المعنى · {} {}", "Al-Baqarah", "255"), "Meaning · Al-Baqarah 255")
        XCTAssertEqual(tr("لغة معاني القرآن"), "Language of the Quran's meanings")
    }

    /// D282: At-Tafsir Al-Muyassar is in the app, whole, and says which verses it explains together.
    func testAlMuyassarIsInTheApp() throws {
        let tafsir = try XCTUnwrap(WaqarQuranMeanings.load(.moyassar, bundle: bundle))
        XCTAssertTrue(tafsir.isComplete)
        XCTAssertEqual(tafsir.key, WaqarTafsirKey.moyassar.rawValue)
        XCTAssertEqual(tafsir.version, WaqarEncBundled.moyassarVersion)
        XCTAssertEqual(tafsir.explained(surah: 3, ayah: 8)?.ayat, 8...8)
        XCTAssertEqual(tafsir.explained(surah: 3, ayah: 4)?.ayat, 3...4)
        XCTAssertEqual(tafsir.explained(surah: 3, ayah: 3), tafsir.explained(surah: 3, ayah: 4))
        XCTAssertNil(WaqarQuranMeanings.load(.saadi, bundle: bundle), "As-Sa'di is downloaded")
    }
}
