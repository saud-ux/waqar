import XCTest
@testable import WaqarAdhkarCore

/// Bundled dataset: Hisn al-Muslim from the hisnmuslim.com API snapshot, approved by the owner (D16).
/// The gate itself is still tested on modified copies: nothing shows without every recorded field.
final class AdhkarCatalogTests: XCTestCase {
    private func catalog() throws -> AdhkarCatalog { try AdhkarCatalog.loadEditorialBundle() }
    private func firstText() throws -> AdhkarItem {
        try XCTUnwrap(catalog().entries.first { $0.segments?.allSatisfy { $0.quran == nil } == true })
    }
    private func firstWithQuran() throws -> AdhkarItem {
        try XCTUnwrap(catalog().entries.first { $0.segments?.contains { $0.quran != nil } == true })
    }

    func testReadBundledArabicUTF8() throws {
        let x = try catalog()
        XCTAssertEqual(x.language, "ar")
        XCTAssertEqual(x.schemaVersion, 2)
        XCTAssertTrue(x.entries.contains { $0.titleAr == "آية الكرسي" })
    }
    func testSchemaValid() throws { XCTAssertEqual(try catalog().errors(), []) }
    func testUniqueIDs() throws { let items = try catalog().entries; XCTAssertEqual(items.count, Set(items.map(\.id)).count) }

    func testCountsPerSection() throws {
        let c = try catalog()
        XCTAssertEqual(c.entries.count, 162)
        XCTAssertEqual(c.categories.count, 47)
        let counts = Dictionary(uniqueKeysWithValues: WaqarAdhkarSection.allCases.map { ($0, c.candidates(in: $0).count) })
        XCTAssertEqual(counts[.morning], 25, "chapter 27 without the evening-only item; the three Quls are three pages (D65)")
        XCTAssertEqual(counts[.evening], 26)
        XCTAssertEqual(counts[.afterPrayer], 11, "tasbih, tahmid, takbir and tahlil are four pages (D66)")
        XCTAssertEqual(counts[.sleepAndWaking], 19, "the bedtime tasbih is three pages (D66)")
        XCTAssertEqual(counts[.mosque], 3)
        XCTAssertEqual(counts[.variousDuas], 20, "with the dua of entering the market (D254)")
        XCTAssertEqual(counts[.hajjUmrah], 10, "four from Hisn al-Muslim (D254) and six from two official Saudi pages (D255)")
        XCTAssertEqual(counts[.ruqyah], 28, "18 passages of the Quran and ten prophetic ruqyah pages (D196)")
        XCTAssertEqual(counts[.sickness], 20, "what the sick person says for themselves (D193, D195)")
    }
    func testEverythingBundledIsReleasedWithAVerifiedQuranCorpus() throws {
        let c = try catalog()
        for section in WaqarAdhkarSection.allCases {
            let eligible = c.candidates(in: section).filter { WaqarDhikrPresentation.isSuitable($0, in: section) }
            XCTAssertEqual(c.releasedItems(in: section, verifiedQuranCorpus: true).count, eligible.count, "\(section)")
        }
        XCTAssertTrue(c.entries.allSatisfy { $0.reviewStatus == .approvedForRelease })
    }
    func testQuranPassagesNeedTheOfficialCorpus() throws {
        let c = try catalog()
        let withQuran = c.entries.filter { $0.segments?.contains { $0.quran != nil } == true }
        XCTAssertEqual(withQuran.count, 40, "16 from Hisn al-Muslim (with Al-Baqarah 201 between the two corners, D254), 18 ruqyah passages (D196), the prayer of Ayyub (D193) and five read by the sick (D195)")
        XCTAssertTrue(withQuran.allSatisfy { !$0.mayPublish(verifiedQuranCorpus: false) }, "never the site's spelling instead")
        XCTAssertEqual(c.releasedItems(in: .morning, verifiedQuranCorpus: false).count, 21)
    }
    func testKnownPassagesAndCounts() throws {
        let a = try catalog().entries
        let kursi = try XCTUnwrap(a.first { $0.id == "MORNING_H75" })
        XCTAssertEqual(kursi.segments?.compactMap(\.quran), [QuranPassage(surah: 2, fromAyah: 255, toAyah: 255)])
        XCTAssertEqual(kursi.repeatCount, 1)
        // D65: al-Ikhlas, al-Falaq and an-Nas are three pages, each three times, in the source's order.
        for section in ["MORNING", "EVENING"] {
            XCTAssertNil(a.first { $0.id == "\(section)_H76" })
            let ids = a.filter { $0.id.hasPrefix("\(section)_H76_") }.map(\.id)
            XCTAssertEqual(ids, ["\(section)_H76_112", "\(section)_H76_113", "\(section)_H76_114"])
            for surah in [112, 113, 114] {
                let qul = try XCTUnwrap(a.first { $0.id == "\(section)_H76_\(surah)" })
                XCTAssertEqual(qul.segments?.compactMap(\.quran).map(\.surah), [surah])
                XCTAssertEqual(qul.repeatCount, 3)
            }
        }
        XCTAssertEqual(a.first { $0.id == "SLEEP_H99" }?.segments?.compactMap(\.quran).map(\.surah), [112, 113, 114],
                       "before sleep the three surahs are one act and stay one page")
        // Official Presidency of Religious Affairs / Hisn al-Muslim, ch. 27:
        // «حسبي الله لا إله إلا هو ...» سبع مرات morning AND evening.
        XCTAssertEqual(a.first { $0.id == "MORNING_H83" }?.repeatCount, 7)
        XCTAssertEqual(a.first { $0.id == "EVENING_H83" }?.repeatCount, 7)
        XCTAssertEqual(a.first { $0.id == "MORNING_H91" }?.repeatCount, 100)
        XCTAssertEqual(a.first { $0.id == "SLEEP_H101" }?.segments?.compactMap(\.quran), [QuranPassage(surah: 2, fromAyah: 285, toAyah: 286)])
        let travel = try XCTUnwrap(a.first { $0.id == "TRAVEL_H207" }?.segments?.compactMap(\.quran).first)
        XCTAssertEqual(travel, QuranPassage(surah: 43, fromAyah: 13, toAyah: 14, fromWord: 12), "starts at «سبحان الذي سخر»")
    }
    func testMorningAndEveningHaveDistinctKeysAndEveningOnlyItemStaysInTheEvening() throws {
        let a = try catalog().entries
        let m = Set(a.filter { $0.categoryId == "morning" }.map(\.id)), e = Set(a.filter { $0.categoryId == "evening" }.map(\.id))
        XCTAssertTrue(m.isDisjoint(with: e))
        XCTAssertFalse(m.contains("MORNING_H97"))
        XCTAssertTrue(e.contains("EVENING_H97"))
    }
    func testMorningAndEveningCountersIndependent() throws {
        let x = try catalog().categories
        XCTAssertEqual(x.first { $0.id == "morning" }?.resetBucket, "morning")
        XCTAssertEqual(x.first { $0.id == "evening" }?.resetBucket, "evening")
    }
    func testSourceRecordedForEveryEntry() throws {
        let d193: Set<String> = ["ruqyah_quran", "ruqyah_sunnah", "sick_quran", "pain", "sick_wellbeing", "calamity",
                                 "sick_distress", "sick_worry", "sick_hardship", "sick_trust", "sick_hawqala",
                                 "ruqyah_visit", "ruqyah_pain", "ruqyah_stop", "ruqyah_fear", "ruqyah_shayatin", "ruqyah_sleep"]
        let d254: Set<String> = ["market", "hajj_talbiyah", "hajj_corners", "hajj_safa_marwa", "hajj_arafah"]
        let quranOnly: Set<String> = ["ruqyah_quran", "sick_quran"]
        // D255: tawaf, Zamzam and sa'i, from «بوابة القاصد» (services.prh.gov.sa) and «نسك» (nusuk.sa).
        let official: Set<String> = ["hajj_tawaf_start", "hajj_tawaf", "hajj_zamzam", "hajj_sai"]
        let pages = ["PRH": "https://services.prh.gov.sa/ar/adiya.php?mode=", "NUSUK": "https://www.nusuk.sa/coming-for-umrah/umrah-duas/"]
        for item in try catalog().entries where official.contains(item.categoryId) {
            let page = try XCTUnwrap(pages.first { item.id.hasSuffix("_" + $0.key) }?.value, item.id)
            XCTAssertEqual(item.source.onlineSource, page)
            XCTAssertEqual(item.rights.evidenceUrl, page)
            XCTAssertEqual(item.source.chapterNumber, 0)
            XCTAssertNil(item.source.onlineItemId)
            XCTAssertFalse(item.source.work.contains("حصن المسلم"), item.id)
            XCTAssertEqual(item.review.reviewer, "مالك التطبيق (saud-ux) — قرار الاعتماد D255")
            XCTAssertEqual(item.review.reviewDate, "2026-12-25")
        }
        // D196: two prophetic ruqyah that Hisn al-Muslim does not have, from Riyad al-Salihin on binbaz.org.sa.
        let riyad: [String: Int] = ["ruqyah_prophet": 902, "ruqyah_jibril": 908]
        for item in try catalog().entries where riyad[item.categoryId] != nil {
            XCTAssertEqual(item.source.chapterNumber, 0)
            XCTAssertEqual(item.source.onlineItemId, riyad[item.categoryId])
            XCTAssertTrue(item.source.onlineSource?.hasPrefix("https://binbaz.org.sa/audios/") == true)
            XCTAssertEqual(item.review.reviewDate, "2026-12-07")
        }
        for item in try catalog().entries where !quranOnly.contains(item.categoryId) && riyad[item.categoryId] == nil
            && !official.contains(item.categoryId) {
            XCTAssertEqual(item.source.onlineSource, "https://hisnmuslim.com/i/ar/\(item.source.chapterNumber)")
            XCTAssertNotNil(item.source.onlineItemId)
            XCTAssertEqual(item.review.reviewDate,
                           d254.contains(item.categoryId) ? "2026-12-25" : d193.contains(item.categoryId) ? "2026-12-07" : "2026-11-02")
            XCTAssertEqual(item.rights.evidenceUrl, "https://hisnmuslim.com/api/husn.json")
        }
        // D193: the ruqyah verses and the prayer of Ayyub are the Quran itself, from the official KFGQPC text only.
        for item in try catalog().entries where quranOnly.contains(item.categoryId) {
            XCTAssertEqual(item.source.chapterNumber, 0)
            XCTAssertNil(item.source.onlineSource)
            XCTAssertEqual(item.rights.evidenceUrl, "https://qurancomplex.gov.sa/quran-dev/")
            XCTAssertTrue(item.segments?.contains { $0.quran != nil } == true)
            XCTAssertTrue(item.segments?.compactMap(\.text).allSatisfy { $0 == "بسم الله الرحمن الرحيم" } == true,
                          "\(item.id): no typed Quran text")
        }
    }
    func testEverySourceCategoryMapsToExactlyOneOfTheSixSections() throws {
        let c = try catalog()
        XCTAssertEqual(c.unmappedCategoryIDs(), [])
        XCTAssertEqual(WaqarAdhkarSection.allCases.map(\.titleArabic),
                       ["أذكار الصباح", "أذكار المساء", "أذكار بعد الصلاة", "أذكار النوم والاستيقاظ", "أذكار المسجد", "أدعية متنوعة",
                        "أدعية الحج والعمرة", "الرقية الشرعية", "أدعية المرض"])
        let all = WaqarAdhkarSection.allCases.flatMap { Array($0.sourceCategoryIDs) }
        XCTAssertEqual(all.count, Set(all).count, "no source category in two sections")
        XCTAssertEqual(WaqarAdhkarSection.allCases.reduce(0) { $0 + c.candidates(in: $1).count }, 162)
    }

    /// D254: «دعاء دخول السوق» and «أدعية الحج والعمرة»: only the words to say, with the counts the items give.
    func testMarketAndHajjUmrah() throws {
        let c = try catalog()
        XCTAssertEqual(c.releasedItems(in: .variousDuas, verifiedQuranCorpus: true).last?.id, "MARKET_H209")
        let hajj = c.releasedItems(in: .hajjUmrah, verifiedQuranCorpus: true)
        XCTAssertEqual(hajj.map(\.id), ["HAJJ_TALBIYAH_H233", "HAJJ_TAWAF_START_NUSUK", "HAJJ_TAWAF_START_PRH", "HAJJ_TAWAF_PRH", "HAJJ_TAWAF_NUSUK",
                                      "HAJJ_CORNERS_H235", "HAJJ_ZAMZAM_PRH", "HAJJ_SAFA_MARWA_H236_1", "HAJJ_SAI_NUSUK", "HAJJ_ARAFAH_H237_1"],
                       "in the order of the rites (D255)")
        XCTAssertEqual(hajj.map(\.repeatCount), [1, 1, 1, 1, 1, 1, 1, 3, 1, 1], "on as-Safa and al-Marwah three times, as the item says")
        let corners = try XCTUnwrap(hajj.first { $0.id == "HAJJ_CORNERS_H235" })
        XCTAssertEqual(corners.segments?.compactMap(\.quran), [QuranPassage(surah: 2, fromAyah: 201, toAyah: 201, fromWord: 4)], "from «ربنا»")
        XCTAssertEqual(corners.segments?.compactMap(\.text), [], "the official text only")
        XCTAssertEqual(c.releasedItems(in: .hajjUmrah, verifiedQuranCorpus: false).count, 9)
        // D255: the pages' own words and spelling, most of them without vowel marks.
        XCTAssertEqual(c.entries.first { $0.id == "HAJJ_ZAMZAM_PRH" }?.segments?.compactMap(\.text),
                       ["اللهم إني أسألك علماً نافعاً ورزقاً واسعاً وشفاء من كل داء"])
        XCTAssertTrue(hajj.filter { !$0.id.contains("_H2") }.allSatisfy { $0.titleAr.hasPrefix("من ") }, "never named as a required dua")
        for item in hajj + c.entries.filter({ $0.id == "MARKET_H209" }) {
            XCTAssertEqual(item.review.reviewer, "مالك التطبيق (saud-ux) — قرار الاعتماد " + (item.source.chapterNumber == 0 ? "D255" : "D254"))
            for text in item.segments?.compactMap(\.text) ?? [] {
                XCTAssertFalse(text.contains("((") || text.contains("))") || text.contains("﴿"), "\(item.id): the words alone")
            }
        }
        XCTAssertTrue(c.entries.first { $0.id == "MARKET_H209" }?.segments?.first?.text?.contains("حَيٌّ لاَ يَمُوتُ") == true)
    }

    /// D193: «الرقية الشرعية» and «أدعية المرض», in order, with the counts their sources give.
    func testRuqyahAndSicknessSections() throws {
        let c = try catalog()
        let ruqyah = c.releasedItems(in: .ruqyah, verifiedQuranCorpus: true)
        // D196: the owner's list, in its order.
        XCTAssertEqual(ruqyah.map(\.id), ["RUQYAH_QURAN_1_1", "RUQYAH_QURAN_2_255", "RUQYAH_QURAN_2_285", "RUQYAH_QURAN_7_117",
                                          "RUQYAH_QURAN_10_79", "RUQYAH_QURAN_20_65", "RUQYAH_QURAN_37_1", "RUQYAH_QURAN_109_1",
                                          "RUQYAH_QURAN_112_1", "RUQYAH_QURAN_113_1", "RUQYAH_QURAN_114_1", "RUQYAH_QURAN_2_137",
                                          "RUQYAH_QURAN_2_155", "RUQYAH_QURAN_10_57", "RUQYAH_QURAN_17_82", "RUQYAH_QURAN_41_44",
                                          "RUQYAH_QURAN_59_21", "RUQYAH_QURAN_21_83",
                                          "RUQYAH_VISIT_H148", "RUQYAH_PAIN_H243_1", "RUQYAH_PAIN_H243_2", "RUQYAH_PROPHET_R902",
                                          "RUQYAH_SUNNAH_H146", "RUQYAH_STOP_H216", "RUQYAH_FEAR_H113", "RUQYAH_SHAYATIN_H247",
                                          "RUQYAH_SLEEP_H107", "RUQYAH_JIBRIL_R908"])
        XCTAssertEqual(ruqyah.first?.segments?.compactMap(\.quran), [QuranPassage(surah: 1, fromAyah: 1, toAyah: 7)])
        XCTAssertEqual(ruqyah.first { $0.id == "RUQYAH_QURAN_21_83" }?.segments?.compactMap(\.quran),
                       [QuranPassage(surah: 21, fromAyah: 83, toAyah: 88)])
        XCTAssertEqual(ruqyah.filter { $0.repeatCount == 3 }.map(\.id),
                       ["RUQYAH_QURAN_112_1", "RUQYAH_QURAN_113_1", "RUQYAH_QURAN_114_1", "RUQYAH_PAIN_H243_1"])
        XCTAssertEqual(ruqyah.filter { $0.repeatCount == 7 }.map(\.id), ["RUQYAH_VISIT_H148", "RUQYAH_PAIN_H243_2"],
                       "«أسأل الله العظيم…» seven times, as its own words say")
        XCTAssertEqual(c.releasedItems(in: .ruqyah, verifiedQuranCorpus: false).count, 10,
                       "without the official text only the prophetic ruqyah shows")
        // «أدعية المرض» are said by the sick person for themselves, not for visiting the sick (owner).
        let sickness = c.releasedItems(in: .sickness, verifiedQuranCorpus: true)
        XCTAssertEqual(sickness.map(\.id), ["SICK_QURAN_21_83", "SICK_QURAN_1_1", "SICK_QURAN_2_255", "SICK_QURAN_112_1",
                                            "SICK_QURAN_113_1", "SICK_QURAN_114_1", "PAIN_H243_1", "PAIN_H243_2",
                                            "SICK_WELLBEING_H82", "SICK_WELLBEING_H84",
                                            "SICK_DISTRESS_H122", "SICK_DISTRESS_H123", "SICK_DISTRESS_H124", "SICK_DISTRESS_H125",
                                            "SICK_WORRY_H120", "SICK_WORRY_H121", "SICK_HARDSHIP_H139", "SICK_TRUST_H128",
                                            "SICK_HAWQALA_H260_1", "CALAMITY_H154"])
        XCTAssertEqual(sickness.map(\.repeatCount), [1, 1, 1, 3, 3, 3, 3, 7, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
                       "the Quls three times; «بسم الله» three, then seven; «عافني في بدني» three")
        XCTAssertEqual(sickness.first { $0.id == "SICK_HAWQALA_H260_1" }?.segments?.compactMap(\.text),
                       ["لاَ حَوْلَ وَلاَ قُوَّةَ إِلاَّ بِاللَّهِ"], "the hawqala alone, without the narration (D195)")
        XCTAssertEqual(sickness.first?.segments?.compactMap(\.quran), [QuranPassage(surah: 21, fromAyah: 83, toAyah: 83, fromWord: 5)],
                       "the sick person's own words, from «أَنِّي مَسَّنِيَ ٱلضُّرُّ»")
        XCTAssertEqual(sickness[7].segments?.compactMap(\.text), ["أَعُوذُ بِاللَّهِ وَقُدْرَتِهِ مِنْ شَرِّ مَا أَجِدُ وَأُحَاذِرُ"])
        XCTAssertEqual(c.releasedItems(in: .sickness, verifiedQuranCorpus: false).count, 14)
        XCTAssertFalse(c.entries.contains { $0.categoryId == "sick_wellbeing" && ![82, 84].contains($0.source.onlineItemId ?? 0) },
                       "only the two wellbeing duas of chapter 27")
    }

    // MARK: - Recitation-specific source presentation (2026-11-06)

    func testNoRepetitionOrTimingNotesInTheRecitedText() throws {
        let c = try catalog()
        for section in [WaqarAdhkarSection.morning, .evening, .afterPrayer] {
            for item in c.releasedItems(in: section, verifiedQuranCorpus: true) {
                for text in item.segments?.compactMap(\.text) ?? [] {
                    let recited = WaqarDhikrPresentation.recitation(from: text, itemID: item.id, section: section)
                    XCTAssertFalse(recited.contains("مرَّاتٍ") || recited.contains("مَرّاتٍ"), "\(item.id): the counter shows the count")
                    XCTAssertFalse(recited.contains("بَعْدَ صَلاةِ") || recited.contains("مِنْ صَلاَةِ"), "\(item.id): the usage note says which prayer")
                }
            }
        }
        XCTAssertTrue(WaqarDhikrPresentation.isRepetitionNote("(ثلاثَ مرَّاتٍ)."))
        XCTAssertFalse(WaqarDhikrPresentation.isRepetitionNote("بسم الله الرحمن الرحيم"))
    }

    func testMorningAndEveningShowOnlyTheWordsToReciteNotNarratorInstructions() throws {
        let c = try catalog()
        for section in [WaqarAdhkarSection.morning, .evening] {
            for item in c.releasedItems(in: section, verifiedQuranCorpus: true) {
                let pieces = item.segments?.compactMap(\.text) ?? [item.bodyAr].compactMap { $0 }
                for text in pieces {
                    let recited = WaqarDhikrPresentation.recitation(from: text, itemID: item.id, section: section)
                    XCTAssertFalse(recited.contains("وإذا أمسى قال"), "do not read source narration \(item.id)")
                    XCTAssertFalse(recited.contains("وإذا أصبح"), "do not read source narration \(item.id)")
                    XCTAssertFalse(recited.contains("(("), "editorial wrappers are not recited \(item.id)")
                    XCTAssertFalse(recited.contains("))"), "editorial wrappers are not recited \(item.id)")
                }
            }
        }
        let morning = try XCTUnwrap(c.entries.first { $0.id == "MORNING_H78" })
        let evening = try XCTUnwrap(c.entries.first { $0.id == "EVENING_H78" })
        let original = try XCTUnwrap(morning.segments?.first?.text)
        let note = try XCTUnwrap(evening.segments?.first?.text)
        let morningText = WaqarDhikrPresentation.recitation(from: original, itemID: morning.id, section: .morning)
        let eveningText = WaqarDhikrPresentation.recitation(from: note, itemID: evening.id, section: .evening)
        XCTAssertTrue(morningText.contains("النُّشُورُ"))
        XCTAssertTrue(eveningText.contains("بك أمسينا"))
        XCTAssertTrue(eveningText.contains("المصير"))
        XCTAssertFalse(eveningText.contains("النُّشُورُ"))
        // Source text in the immutable editorial record is never changed.
        XCTAssertTrue(note.contains("وإذا أمسى قال"))
    }

    func testEveningOnlyUsesEveningAppropriateEntriesAndLabels() throws {
        let c = try catalog()
        let items = c.releasedItems(in: .evening, verifiedQuranCorpus: true)
        XCTAssertEqual(items.count, 23, "26 source candidates minus three morning-only items")
        for id in ["EVENING_H93", "EVENING_H94", "EVENING_H95"] {
            XCTAssertFalse(items.contains { $0.id == id }, "\(id) is explicitly morning only")
            XCTAssertTrue(c.entries.contains { $0.id == id }, "source remains auditable")
        }
        XCTAssertTrue(items.contains { $0.id == "EVENING_H97" }, "genuine evening-only dhikr retained")
        for suffix in [77, 78, 80, 81, 89, 90] {
            let item = try XCTUnwrap(items.first { $0.id == "EVENING_H\(suffix)" })
            let raw = try XCTUnwrap(item.segments?.first?.text)
            let spoken = WaqarDhikrPresentation.recitation(from: raw, itemID: item.id, section: .evening)
            XCTAssertFalse(spoken.contains("أَصْبَحْنَا"))
            XCTAssertFalse(spoken.contains("أَصْبَحْتُ"))
            XCTAssertFalse(spoken.contains("أَصْبَحَ بِي"))
            XCTAssertFalse(spoken.contains("أَصْبَحْنا"))
            // «وبك أصبحنا» is part of the CORRECT evening H78 wording; only reject a morning-only heading.
            XCTAssertFalse(WaqarDhikrPresentation.title(for: item, in: .evening).hasPrefix("أصبح"))
        }
    }

    func testOfficialPostPrayerFirstDhikrHasThreeIstighfarsAndOneSalutation() {
        XCTAssertEqual(WaqarDhikrPresentation.afterPrayerIstighfarTarget, 4)
        let start = WaqarDhikrPresentation.afterPrayerIstighfarStep(at: 0)
        XCTAssertEqual(start.label, "الاستغفار")
        XCTAssertEqual(start.step, 0)
        XCTAssertEqual(start.target, 3)
        XCTAssertEqual(WaqarDhikrPresentation.afterPrayerIstighfarStep(at: 2).step, 2)
        let salutation = WaqarDhikrPresentation.afterPrayerIstighfarStep(at: 3)
        XCTAssertEqual(salutation.step, 0)
        XCTAssertEqual(salutation.target, 1)
        XCTAssertTrue(salutation.text.contains("أَنْتَ السَّلَامُ"))
        XCTAssertEqual(WaqarDhikrPresentation.afterPrayerIstighfarStep(at: 4).step, 1)
    }

    func testTasbihTahmidAndTakbirAreSeparateAdhkarWithTheirOwnCounts() throws {
        let a = try catalog().entries
        func part(_ id: String) throws -> (text: String, count: Int) {
            let item = try XCTUnwrap(a.first { $0.id == id }, id)
            return (try XCTUnwrap(item.segments?.first?.text), item.repeatCount)
        }
        XCTAssertNil(a.first { $0.id == "AFTER_PRAYER_H69" })
        XCTAssertNil(a.first { $0.id == "SLEEP_H106" })
        // After prayer (Hisn ch. 25): 33 + 33 + 33, then the tahlil once.
        XCTAssertEqual(try part("AFTER_PRAYER_H69_1").count, 33)
        XCTAssertTrue(try part("AFTER_PRAYER_H69_1").text.hasPrefix("سُبْحَانَ"))
        XCTAssertEqual(try part("AFTER_PRAYER_H69_2").count, 33)
        XCTAssertTrue(try part("AFTER_PRAYER_H69_2").text.hasPrefix("الْحَمْدُ"))
        XCTAssertEqual(try part("AFTER_PRAYER_H69_3").count, 33)
        XCTAssertTrue(try part("AFTER_PRAYER_H69_3").text.contains("أَكْبَرُ"))
        XCTAssertEqual(try part("AFTER_PRAYER_H69_4").count, 1)
        XCTAssertTrue(try part("AFTER_PRAYER_H69_4").text.contains("قَدِيرٌ"))
        // Before sleep (Hisn ch. 28): 33 + 33 + 34.
        XCTAssertEqual(try part("SLEEP_H106_1").count, 33)
        XCTAssertEqual(try part("SLEEP_H106_2").count, 33)
        XCTAssertEqual(try part("SLEEP_H106_3").count, 34)
        XCTAssertTrue(try part("SLEEP_H106_3").text.contains("أَكْبَرُ"))
    }

    func testOfficialAfterPrayerRestrictionsAreShownRatherThanImpliedForAllFive() {
        XCTAssertTrue(WaqarDhikrPresentation.sourceUsageNote(itemID: "AFTER_PRAYER_H72")?.contains("الفجر والمغرب") == true)
        XCTAssertTrue(WaqarDhikrPresentation.sourceUsageNote(itemID: "AFTER_PRAYER_H73")?.contains("صلاة الفجر") == true)
        XCTAssertTrue(WaqarDhikrPresentation.sourceUsageNote(itemID: "AFTER_PRAYER_H66")?.contains("ثلاث مرات") == true)
    }


    func testOfficialMorningEveningDailyCountIsSharedNotTwoHundreds() {
        XCTAssertTrue(WaqarDhikrPresentation.isSharedDailyIstighfar(id: "MORNING_H96"))
        XCTAssertTrue(WaqarDhikrPresentation.isSharedDailyIstighfar(id: "EVENING_H96"))
        XCTAssertFalse(WaqarDhikrPresentation.isSharedDailyIstighfar(id: "EVENING_H91"))
        XCTAssertEqual(WaqarDhikrPresentation.sharedDailyIstighfarCount(morning: 40, evening: 25), 65)
        XCTAssertEqual(WaqarDhikrPresentation.sharedDailyIstighfarCount(morning: 70, evening: 50), 100)
        XCTAssertEqual(WaqarDhikrPresentation.sharedDailyIstighfarCount(morning: 0, evening: 0), 0)
    }

    func testHisnAllowsOnlyTheRecordedH92SingleWhenTiredAlternative() {
        XCTAssertTrue(WaqarDhikrPresentation.permitsOneWhenTired(id: "MORNING_H92"))
        XCTAssertTrue(WaqarDhikrPresentation.permitsOneWhenTired(id: "EVENING_H92"))
        XCTAssertFalse(WaqarDhikrPresentation.permitsOneWhenTired(id: "MORNING_H91"))
    }

    func testHisnAfterPrayerContextFiltersFajrOnlyAndChangesMuawwidhatCount() throws {
        let catalog = try catalog()
        let entries = catalog.releasedItems(in: .afterPrayer, verifiedQuranCorpus: true)
        let surahs = try XCTUnwrap(entries.first(where: { $0.id == "AFTER_PRAYER_H70" }))
        let fajrOnly = try XCTUnwrap(entries.first(where: { $0.id == "AFTER_PRAYER_H73" }))
        let fajrMaghrib = try XCTUnwrap(entries.first(where: { $0.id == "AFTER_PRAYER_H72" }))
        XCTAssertEqual(WaqarDhikrPresentation.afterPrayerRepetitionTarget(surahs, prayer: .fajr), 3)
        XCTAssertEqual(WaqarDhikrPresentation.afterPrayerRepetitionTarget(surahs, prayer: .maghrib), 3)
        for prayer in [WaqarAfterPrayerContext.dhuhr, .asr, .isha] {
            XCTAssertEqual(WaqarDhikrPresentation.afterPrayerRepetitionTarget(surahs, prayer: prayer), 1)
            XCTAssertFalse(WaqarDhikrPresentation.isSuitableAfterPrayer(fajrOnly, prayer: prayer))
            XCTAssertFalse(WaqarDhikrPresentation.isSuitableAfterPrayer(fajrMaghrib, prayer: prayer))
        }
        XCTAssertTrue(WaqarDhikrPresentation.isSuitableAfterPrayer(fajrOnly, prayer: .fajr))
        XCTAssertFalse(WaqarDhikrPresentation.isSuitableAfterPrayer(fajrOnly, prayer: .maghrib))
        XCTAssertTrue(WaqarDhikrPresentation.isSuitableAfterPrayer(fajrMaghrib, prayer: .maghrib))
        XCTAssertEqual(entries.filter { WaqarDhikrPresentation.isSuitableAfterPrayer($0, prayer: .fajr) }.count, 11, "the tasbih is four pages (D66)")
        XCTAssertEqual(entries.filter { WaqarDhikrPresentation.isSuitableAfterPrayer($0, prayer: .maghrib) }.count, 10)
        XCTAssertEqual(entries.filter { WaqarDhikrPresentation.isSuitableAfterPrayer($0, prayer: .dhuhr) }.count, 9)
    }


    func testAutomaticAfterPrayerChoosesLatestStartedAdhanNotNextUpcoming() {
        let prayers: [(prayer: WaqarAfterPrayerContext, time: Date)] = [
            (.asr, Date(timeIntervalSince1970: 16_000)),
            (.isha, Date(timeIntervalSince1970: 22_000)),
            (.fajr, Date(timeIntervalSince1970: 6_000)),
            (.maghrib, Date(timeIntervalSince1970: 20_000)),
            (.dhuhr, Date(timeIntervalSince1970: 12_000))
        ]
        XCTAssertNil(WaqarDhikrPresentation.lastEnteredPrayer(
            at: Date(timeIntervalSince1970: 5_999), entries: prayers))
        XCTAssertEqual(WaqarDhikrPresentation.lastEnteredPrayer(
            at: Date(timeIntervalSince1970: 6_000), entries: prayers)?.prayer, .fajr)
        XCTAssertEqual(WaqarDhikrPresentation.lastEnteredPrayer(
            at: Date(timeIntervalSince1970: 15_999), entries: prayers)?.prayer, .dhuhr)
        XCTAssertEqual(WaqarDhikrPresentation.lastEnteredPrayer(
            at: Date(timeIntervalSince1970: 20_000), entries: prayers)?.prayer, .maghrib)
        XCTAssertEqual(WaqarDhikrPresentation.lastEnteredPrayer(
            at: Date(timeIntervalSince1970: 23_000), entries: prayers)?.prayer, .isha)
    }

    func testAutomaticAfterPrayerUsesYesterdaysIshaBeforeTodaysFajr() {
        let yesterdayIsha = Date(timeIntervalSince1970: 20_000)
        let todayFajr = Date(timeIntervalSince1970: 30_000)
        let entries: [(prayer: WaqarAfterPrayerContext, time: Date)] = [
            (.isha, yesterdayIsha),
            (.fajr, todayFajr)
        ]
        let beforeFajr = WaqarDhikrPresentation.lastEnteredPrayer(
            at: Date(timeIntervalSince1970: 29_999), entries: entries)
        XCTAssertEqual(beforeFajr?.prayer, .isha)
        XCTAssertEqual(beforeFajr?.time, yesterdayIsha)
        XCTAssertEqual(WaqarDhikrPresentation.lastEnteredPrayer(
            at: todayFajr, entries: entries)?.prayer, .fajr)
    }

    func testAutomaticAfterPrayerNeverGuessesWithoutTimetable() {
        XCTAssertNil(WaqarDhikrPresentation.lastEnteredPrayer(
            at: Date(timeIntervalSince1970: 34_000), entries: []))
        let future: [(prayer: WaqarAfterPrayerContext, time: Date)] = [
            (.dhuhr, Date(timeIntervalSince1970: 40_000))
        ]
        XCTAssertNil(WaqarDhikrPresentation.lastEnteredPrayer(
            at: Date(timeIntervalSince1970: 39_000), entries: future))
    }

    // MARK: - The gate still refuses anything incomplete

    func testNotPublishedWithoutReleaseFlag() throws {
        var x = try firstText(); x.publishApproved = false
        XCTAssertFalse(x.mayPublish(verifiedQuranCorpus: true))
        XCTAssertEqual(x.reviewStatus, .scholarReviewed)
    }
    func testNotPublishedWithoutReviewer() throws {
        var x = try firstText(); x.review.reviewer = "  "
        XCTAssertFalse(x.mayPublish(verifiedQuranCorpus: true))
    }
    func testNotPublishedWithoutPermissionProof() throws {
        var x = try firstText(); x.rights = ContentRights(status: "cleared_for_app_distribution", evidenceUrl: nil)
        XCTAssertFalse(x.mayPublish())
        x.rights = ContentRights(status: "cleared_for_app_distribution", evidenceUrl: "http://insecure.example")
        XCTAssertFalse(x.mayPublish())
    }
    func testQuranSegmentNeedsCorpusEvenWhenApproved() throws {
        let x = try firstWithQuran()
        XCTAssertFalse(x.mayPublish())
        XCTAssertTrue(x.mayPublish(verifiedQuranCorpus: true))
    }
    func testReviewStatusFollowsRecordedFieldsOnly() throws {
        var x = try firstText()
        x.publishApproved = false
        x.review = EditorialReview(textStatus: "pending", repeatStatus: "pending", reviewer: nil, reviewDate: nil)
        XCTAssertEqual(x.reviewStatus, .rightsCleared)
        x.rights = ContentRights(status: "pending_written_permission", evidenceUrl: nil)
        XCTAssertEqual(x.reviewStatus, .candidate)
        x.review.textStatus = "rejected"
        XCTAssertEqual(x.reviewStatus, .rejected)
    }
}
