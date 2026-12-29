import WaqarWords
import XCTest
@testable import WaqarPresentationCore

/// D282: the list of downloads, their checks and names, and what is made of the files.
final class EncTests: XCTestCase {
    private static let sha = String(repeating: "ab", count: 32)

    private func row(_ id: String, _ kind: String = "meanings", language: String = "tr", version: String = "1.0.0",
                     file: String? = nil, extra: String = "") -> String {
        let path = file ?? "\(kind)/\(id)-\(version).json.gz"
        return #"{"id":"\#(id)","language":"\#(language)","native":"Türkçe","english":"Turkish","dir":"ltr","title":"T","version":"\#(version)","lastUpdate":1,"publisher":"P","source":"QuranEnc.com","url":"https://quranenc.com/tr","file":"\#(path)","bytes":4,"sha256":"\#(Self.sha)"\#(extra)}"#
    }

    private func index(_ meanings: [String], adhkar: [String] = [], names: [String] = []) throws -> WaqarEncIndex {
        let text = #"{"format":1,"made":"2026-12-29","meanings":[\#(meanings.joined(separator: ","))],"adhkar":[\#(adhkar.joined(separator: ","))],"names":[\#(names.joined(separator: ","))]}"#
        return try WaqarEncIndex(data: Data(text.utf8))
    }

    func testARowThatIsNotRightIsLeftOutAndAnotherFormatIsRefused() throws {
        let list = try index([
            row("a"), row("a", version: "2"), row("b", file: "../x.json.gz"), row("c", file: "tafsirs/c.json.gz"),
            row("d", file: "meanings/..d.json.gz"), #"{"id":"e"}"#, "7", row("f", extra: #","default":true"#),
        ])
        XCTAssertEqual(list.items(.meanings).map(\.id), ["a", "f"])
        XCTAssertEqual(list.items(.tafsirs), [])
        XCTAssertEqual(list.item(.meanings, language: "TR")?.id, "f", "the default of the language")
        XCTAssertNil(list.item(.meanings, language: "de"))
        XCTAssertThrowsError(try WaqarEncIndex(data: Data(#"{"format":2,"meanings":[]}"#.utf8)))
        XCTAssertThrowsError(try WaqarEncIndex(data: Data("<html>".utf8)))
    }

    func testSearchFindsALanguageByEitherName() throws {
        let items = try index([row("a"), row("b", language: "de").replacingOccurrences(of: "Türkçe", with: "Deutsch").replacingOccurrences(of: "Turkish", with: "German")]).items(.meanings)
        XCTAssertEqual(WaqarEncIndex.search(items, "turkce").map(\.id), ["a"])
        XCTAssertEqual(WaqarEncIndex.search(items, " german ").map(\.id), ["b"])
        XCTAssertEqual(WaqarEncIndex.search(items, "").count, 2)
        XCTAssertEqual(WaqarEncIndex.search(items, "zz").count, 0)
    }

    func testAFileIsUsedOnlyWhenItsSizeAndDigestAreTheListedOnes() throws {
        let item = try XCTUnwrap(try index([row("a")]).items(.meanings).first)
        XCTAssertTrue(item.isGenuine(Data([1, 2, 3, 4])) { _ in Self.sha.uppercased() })
        XCTAssertFalse(item.isGenuine(Data([1, 2, 3])) { _ in Self.sha })
        XCTAssertFalse(item.isGenuine(Data([1, 2, 3, 4])) { _ in "00" })
        XCTAssertEqual(WaqarEncInstalled.fileName(item), "meanings~a-1.0.0.json.gz")
        XCTAssertEqual(item.link?.absoluteString, "https://quranenc.com/tr")
        XCTAssertEqual([WaqarEncItem.megabytes(1_449_000), WaqarEncItem.megabytes(2_000_000), WaqarEncItem.megabytes(10)], ["1.4", "2", "0.1"])
    }

    /// A deflate block that is only stored, so that the test needs no zlib: 01, the length and its complement, the bytes.
    private func gzip(_ text: String, length: Int? = nil, flags: UInt8 = 0) -> Data {
        let bytes = [UInt8](text.utf8), n = UInt16(bytes.count), size = UInt32(length ?? bytes.count)
        var data = Data([0x1F, 0x8B, 8, flags, 0, 0, 0, 0, 0, 0xFF, 1, UInt8(n & 0xFF), UInt8(n >> 8), UInt8(~n & 0xFF), UInt8(~n >> 8)])
        data.append(contentsOf: bytes)
        data.append(contentsOf: [0, 0, 0, 0] + (0..<4).map { UInt8((size >> (8 * $0)) & 0xFF) })
        return data
    }

    func testGzipIsUnpackedOnlyWhenWhole() {
        let stored: (Data) -> Data = { Data($0.dropFirst(5)) }
        XCTAssertEqual(WaqarEncGzip.unpack(gzip("{\"a\":1}"), inflate: stored), Data("{\"a\":1}".utf8))
        // A slice of a larger file keeps its own indices.
        XCTAssertEqual(WaqarEncGzip.unpack((Data([9, 9]) + gzip("abc")).dropFirst(2), inflate: stored), Data("abc".utf8))
        XCTAssertNil(WaqarEncGzip.unpack(gzip("abc", length: 4), inflate: stored))
        XCTAssertNil(WaqarEncGzip.unpack(gzip("abc", flags: 8), inflate: stored), "a name in the header")
        XCTAssertNil(WaqarEncGzip.unpack(gzip("abc", length: WaqarEncGzip.maxBytes + 1), inflate: stored))
        XCTAssertNil(WaqarEncGzip.unpack(Data("{}".utf8), inflate: stored))
        XCTAssertNil(WaqarEncGzip.unpack(gzip("abc")) { _ in throw CocoaError(.fileReadCorruptFile) })
        #if canImport(Darwin)
        XCTAssertEqual(WaqarEncGzip.unpack(gzip("abc")), Data("abc".utf8))
        #endif
    }

    func testWhatIsOnThePhoneFollowsItsFiles() throws {
        let old = try XCTUnwrap(try index([row("a")]).items(.meanings).first), ref = WaqarEncRef(.meanings, "a")
        let newer = try index([row("a", version: "1.1.0")])
        var installed = WaqarEncInstalled()
        installed.put(.meanings, old)
        XCTAssertEqual(installed.update(ref, in: newer)?.version, "1.1.0")
        XCTAssertNil(installed.update(ref, in: nil))
        XCTAssertEqual(try JSONDecoder().decode(WaqarEncInstalled.self, from: JSONEncoder().encode(installed)), installed)
        XCTAssertEqual(installed.kept { _ in 4 }, installed)
        XCTAssertEqual(installed.kept { _ in 3 }.entries.count, 0)
        XCTAssertEqual(installed.kept { _ in nil }.entries.count, 0)
        XCTAssertEqual(installed.strays(in: ["meanings~a-1.0.0.json.gz", "meanings~a-0.9.json.gz", "installed.json"]), ["meanings~a-0.9.json.gz"])
        installed.put(.meanings, try XCTUnwrap(newer.items(.meanings).first))
        XCTAssertEqual(installed.items(.meanings).map(\.version), ["1.1.0"])
        XCTAssertNil(installed.update(ref, in: newer))
        installed.remove(ref)
        XCTAssertEqual(installed, WaqarEncInstalled())
    }

    func testTheMeaningsFollowTheLanguageUntilThePersonChooses() throws {
        let turkish = try index([row("tr1"), row("tr2", extra: #","default":true"#)]).items(.meanings)
        let phone = [WaqarEncBundled.english] + turkish
        func shown(_ saved: String?, _ language: String, _ items: [WaqarEncItem]) -> String? {
            WaqarMeaningChoice.shown(saved: saved, language: language, onPhone: items)?.id
        }
        XCTAssertNil(shown(nil, "ar", phone))
        XCTAssertEqual(shown(nil, "en", phone), "english_rwwad")
        XCTAssertEqual(shown(nil, "tr", phone), "tr2")
        XCTAssertEqual(shown("tr1", "ar", phone), "tr1", "any language, apart from the app's")
        XCTAssertNil(shown(WaqarMeaningChoice.none, "en", phone))
        XCTAssertNil(shown(nil, "tr", [WaqarEncBundled.english]), "nothing is downloaded by itself")
        XCTAssertEqual(shown("gone", "en", phone), "english_rwwad")
    }

    func testTheQuestionOffersOnlyWhatIsMissing() throws {
        let list = try index([row("tr1"), row("english_rwwad", language: "en")], adhkar: [row("tr", "adhkar"), row("en", "adhkar", language: "en")],
                             names: [row("tr", "names")])
        var installed = WaqarEncInstalled()
        XCTAssertEqual(WaqarMeaningChoice.offer(language: "tr", index: list, installed: installed).map(\.kind), [.meanings, .adhkar, .names])
        XCTAssertEqual(WaqarMeaningChoice.offer(language: "en", index: list, installed: installed).map(\.kind), [.adhkar])
        XCTAssertEqual(WaqarMeaningChoice.offer(language: "ar", index: list, installed: installed).count, 0)
        for entry in WaqarMeaningChoice.offer(language: "tr", index: list, installed: installed) { installed.put(entry.kind, entry.item) }
        XCTAssertEqual(WaqarMeaningChoice.offer(language: "tr", index: list, installed: installed).count, 0)
        XCTAssertEqual(WaqarMeaningChoice.onPhone(installed).map(\.id), ["english_rwwad", "tr1"])
        // French has no file of the names: the English one is offered, once.
        let french = try index([row("fr1", language: "fr")], names: [row("names_tr", "names"), row("names_en", "names", language: "en")])
        var phone = WaqarEncInstalled()
        XCTAssertEqual(WaqarMeaningChoice.offer(language: "fr", index: french, installed: phone).map(\.item.id), ["fr1", "names_en"])
        phone.put(.names, try XCTUnwrap(french.item(.names, id: "names_en")))
        XCTAssertEqual(WaqarMeaningChoice.offer(language: "fr", index: french, installed: phone).map(\.kind), [.meanings])
        XCTAssertNil(WaqarMeaningChoice.own(.adhkar, language: "fr", in: [WaqarEncBundled.english]), "only the names")
        installed.put(.meanings, try XCTUnwrap(list.item(.meanings, id: "english_rwwad")))
        XCTAssertEqual(WaqarMeaningChoice.onPhone(installed).map(\.id), ["tr1", "english_rwwad"], "the newer English takes the bundled one's place")
    }

    // MARK: - The files

    private func meanings(_ surahs: String) throws -> WaqarQuranMeanings {
        try WaqarQuranMeanings(data: Data(#"{"key":"k","language":"tr","title":"T","version":"1.2","lastUpdate":5,"publisher":"P","source":"QuranEnc.com","url":"https://q.com/x","note":"","suras":\#(surahs)}"#.utf8), isRightToLeft: true)
    }

    func testMeaningsNotesCreditAndSharedText() throws {
        let file = try meanings(#"[[["one[1]","[1] n"],["two"],["two"],["two"],["five"],[""],[""]]]"#)
        XCTAssertEqual(file.meaning(surah: 1, ayah: 1), .init(text: "one[1]", notes: "[1] n"))
        XCTAssertEqual(file.credit, "T · v1.2 · Source: QuranEnc.com")
        XCTAssertTrue(file.isRightToLeft)
        XCTAssertFalse(file.isComplete)
        XCTAssertFalse(WaqarEncKind.meanings.canRead(Data(#"{"suras":[]}"#.utf8)))
        XCTAssertEqual(file.sameText(surah: 1, ayah: 1), 1...1)
        for ayah in 2...4 { XCTAssertEqual(file.sameText(surah: 1, ayah: ayah), 2...4) }
        XCTAssertEqual(file.sameText(surah: 1, ayah: 5), 5...5)
        XCTAssertEqual(file.sameText(surah: 1, ayah: 6), 6...6, "nothing written is not a shared text")
        XCTAssertEqual(file.sameText(surah: 9, ayah: 1), 1...1)
        XCTAssertNil(file.meaning(surah: 1, ayah: 8))
        XCTAssertNil(file.meaning(surah: 0, ayah: 1))
    }

    /// As-Sa'di: a verse with no words of its own opens the passage it is explained in.
    func testAVerseExplainedWithOthersHasTheWholePassage() throws {
        let json = #"{"language":"ar","version":"1","source":"S","suras":[[["a"],[""],["c"],["d"],["d"],[""]]],"passages":[[[1,3],[4,5],[9]]]}"#
        let file = try WaqarQuranMeanings(data: Data(json.utf8), isRightToLeft: true)
        XCTAssertEqual(file.explained(surah: 1, ayah: 1), .init(text: "a", notes: "", ayat: 1...2))
        XCTAssertEqual(file.explained(surah: 1, ayah: 2), .init(text: "a\nc", notes: "", ayat: 1...3))
        XCTAssertEqual(file.explained(surah: 1, ayah: 4), .init(text: "d", notes: "", ayat: 4...4))
        XCTAssertNil(file.explained(surah: 1, ayah: 6), "nothing is said of it")
        XCTAssertNil(file.explained(surah: 1, ayah: 7))
        XCTAssertNil(file.explained(surah: 2, ayah: 1))
    }

    /// The verse that holds a passage's words says of which verses they are, as 2:89 does for 2:89-90.
    func testTheVerseThatHoldsThePassageHasItsRange() throws {
        let json = #"{"language":"ar","version":"1","source":"S","suras":[[["a"],[""],["c"],[""],[""],["f"],[""]]],"passages":[[[1,2],[3,7]]]}"#
        let file = try WaqarQuranMeanings(data: Data(json.utf8), isRightToLeft: true)
        XCTAssertEqual((1...7).map { file.explained(surah: 1, ayah: $0)?.ayat }, [1...2, 1...2, 3...5, 3...7, 3...7, 6...7, 3...7])
        XCTAssertEqual(file.explained(surah: 1, ayah: 4)?.text, "c\nf")
    }

    /// Neighbours with the same words are one explanation in a tafsir only (94:5-6 in several translations).
    func testATranslationNeverJoinsVerses() throws {
        func file(_ key: String) throws -> WaqarQuranMeanings {
            try WaqarQuranMeanings(data: Data(#"{"key":"\#(key)","language":"ru","version":"1","source":"S","suras":[[["x"],["x"]]]}"#.utf8), isRightToLeft: false)
        }
        XCTAssertEqual(try file("russian_rwwad").explained(surah: 1, ayah: 1)?.ayat, 1...1)
        XCTAssertEqual(try file("arabic_moyassar").explained(surah: 1, ayah: 1)?.ayat, 1...2)
    }

    func testTheLastTapIsTheLanguageShown() {
        var pick = WaqarMeaningPick(saved: nil)
        XCTAssertTrue(pick.tap("a", isOnPhone: false))
        XCTAssertFalse(pick.tap("b", isOnPhone: true))
        XCTAssertFalse(pick.arrived { _ in true }, "a came after b was chosen")
        XCTAssertEqual(pick.saved, "b")
        XCTAssertTrue(pick.tap("a", isOnPhone: false))
        XCTAssertTrue(pick.tap("c", isOnPhone: false))
        XCTAssertFalse(pick.arrived { $0 == "a" })
        XCTAssertEqual(pick.saved, "b", "until c comes")
        XCTAssertTrue(pick.arrived { $0 == "c" })
        XCTAssertEqual(pick.saved, "c")
        XCTAssertNil(pick.awaited)
        XCTAssertTrue(pick.tap("d", isOnPhone: false))
        pick.drop("d")
        XCTAssertFalse(pick.arrived { _ in true })
        XCTAssertTrue(pick.tap("d", isOnPhone: false))
        pick.choose(nil)
        XCTAssertFalse(pick.arrived { _ in true })
        XCTAssertNil(pick.saved)
    }

    /// A translation the list no longer has stays with its own name while it is on the phone.
    func testAChosenTranslationThatLeftTheList() throws {
        let old = try XCTUnwrap(try index([row("old", language: "tr")]).items(.meanings).first), now = try index([row("new", language: "tr")])
        var installed = WaqarEncInstalled()
        installed.put(.meanings, old)
        XCTAssertEqual(WaqarMeaningChoice.shown(saved: "old", language: "tr", onPhone: WaqarMeaningChoice.onPhone(installed)), old)
        XCTAssertNil(installed.update(WaqarEncRef(.meanings, "old"), in: now))
        installed.put(.meanings, try XCTUnwrap(now.items(.meanings).first))
        installed.remove(WaqarEncRef(.meanings, "old"))
        XCTAssertEqual(WaqarMeaningChoice.shown(saved: "old", language: "tr", onPhone: WaqarMeaningChoice.onPhone(installed))?.id, "new")
    }

    func testAFullPhoneIsKnownHoweverItIsSaid() {
        let posix = NSError(domain: NSPOSIXErrorDomain, code: 28)
        XCTAssertEqual(WaqarEncFailure.of(posix), .noSpace)
        XCTAssertEqual(WaqarEncFailure.of(NSError(domain: NSCocoaErrorDomain, code: 640)), .noSpace)
        XCTAssertEqual(WaqarEncFailure.of(NSError(domain: NSURLErrorDomain, code: -1, userInfo: [NSUnderlyingErrorKey: posix])), .noSpace)
        XCTAssertEqual(WaqarEncFailure.of(NSError(domain: NSURLErrorDomain, code: -1009)), .other)
        XCTAssertEqual(WaqarEncFailure.of(CancellationError()), .other)
    }

    /// The Arabic dual is Arabic's alone: «دقيقتين» is in no word file.
    func testTheArabicDualNeverShowsInAnotherLanguage() {
        defer { WaqarWords.use(.arabic) }
        for language in WaqarLanguage.builtIn where language != .arabic {
            WaqarWords.use(language)
            for value in 0...12 {
                XCTAssertFalse(WaqarArabic.count(value, singular: "دقيقة", dual: "دقيقتين", plural: "دقائق").contains("دقيقتين"), language.code)
            }
            XCTAssertFalse(WaqarArabic.relativeTime(seconds: 7320).contains("تين"), language.code)
        }
    }

    /// The bundled English says of itself what the app says of it before reading it.
    func testTheBundledEnglishIsAsWritten() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("WaqarXcodeStarter/App/Resources/Meanings/quran_meanings_en.json")
        let english = try WaqarQuranMeanings(data: Data(contentsOf: url), isRightToLeft: false), item = WaqarEncBundled.english
        XCTAssertTrue(english.isComplete)
        XCTAssertEqual([english.key, english.version, english.title, english.source, english.url], [item.id, item.version, item.title, item.source, item.url])
        XCTAssertEqual(english.credit, "English Translation - Rowwad Translation Center · v1.0.22 · Source: QuranEnc.com")
    }

    func testAPassageOfADhikr() {
        typealias P = WaqarDhikrMeanings.Passage
        XCTAssertEqual(P.all("2:255"), [P(surah: 2, ayat: 255...255)])
        XCTAssertEqual(P.all("112:1-4, 113:1-5"), [P(surah: 112, ayat: 1...4), P(surah: 113, ayat: 1...5)])
        for bad in ["", "2", "2:", "2:5-3", "115:1", "2:1-2-3", "a:b", "2:0"] { XCTAssertNil(P.all(bad), bad) }
    }

    func testADhikrsMeaningAlwaysHasItsSource() throws {
        let file = try WaqarDhikrMeanings(data: Data(#"{"language":"tr","dir":"ltr","books":[{"id":12,"title":"Hisn","version":"2","source":"IslamHouse.com","url":"https://islamhouse.com/1"}],"items":{"A":{"text":"dua","book":0},"MORNING_H1":{"text":"am","book":0,"notes":["pm"]},"EVENING_H1":{"text":"am","book":0,"notes":["pm"]},"B":{"quran":"1:1-2"},"C":{"text":"x","book":3},"D":{"text":" "},"E":7,"F":{"quran":"1:1-3"}}}"#.utf8))
        XCTAssertEqual(file.count, 5)
        XCTAssertEqual(file.shown("MORNING_H1", quran: nil)?.text, "am")
        XCTAssertEqual(file.shown("EVENING_H1", quran: nil)?.text, "am\npm")
        XCTAssertEqual(file.shown("A", quran: nil), .init(text: "dua", credit: "Hisn · v2 · Source: IslamHouse.com", isRightToLeft: false, link: URL(string: "https://islamhouse.com/1")))
        XCTAssertNil(file.shown("B", quran: nil))
        let quran = try meanings(#"[[["one"],["two"]]]"#)
        XCTAssertEqual(file.shown("B", quran: quran)?.text, "one two")
        XCTAssertEqual(file.shown("B", quran: quran)?.credit, quran.credit)
        XCTAssertNil(file.shown("F", quran: quran), "never a part of the passage")
        XCTAssertNil(file.shown("C", quran: quran))
        XCTAssertNil(file.shown("Z", quran: quran))
        XCTAssertTrue(WaqarEncKind.adhkar.canRead(Data(#"{"language":"tr","books":[{"id":"1","title":"H"}],"items":{"A":{"text":"dua"}}}"#.utf8)))
    }

    func testTheNamesInALanguage() throws {
        let json = Data(#"{"language":"tr","dir":"ltr","source":"TerminologyEnc.com","url":"https://terminologyenc.com/tr","version":"1","items":{"1":{"name":"Allah","meaning":"m"},"2":{"meaning":""},"3":{"name":"C","meaning":"m","source":"IslamEnc.com","url":"https://islamenc.com/tr/3","sharedWith":["D"]}}}"#.utf8)
        let names = try WaqarNameMeanings(data: json)
        XCTAssertEqual(names[1]?.meaning, "m")
        XCTAssertNil(names[2])
        XCTAssertEqual(names.credit(1), "Source: TerminologyEnc.com")
        XCTAssertEqual(names.credit(3), "Source: IslamEnc.com")
        XCTAssertEqual(names.link(3)?.host, "islamenc.com")
        XCTAssertEqual(names[3]?.sharedWith, ["D"])
        XCTAssertEqual(names.link(1)?.host, "terminologyenc.com")
        XCTAssertTrue(WaqarEncKind.names.canRead(json))
    }

    // MARK: - The verse's card

    func testTheSwitchRemembersTheLastChoice() {
        typealias C = WaqarVerseCardChoice
        XCTAssertEqual(C.choices(hasMeaning: false), [.tafsir(.moyassar), .tafsir(.saadi), .tafsir(.yaseer)])
        XCTAssertEqual(C.choices(hasMeaning: true).first, .meaning)
        XCTAssertEqual(C.shown(saved: "", hasMeaning: false, isArabic: true), .tafsir(.moyassar))
        XCTAssertEqual(C.shown(saved: "", hasMeaning: true, isArabic: false), .meaning)
        XCTAssertEqual(C.shown(saved: "", hasMeaning: true, isArabic: true), .tafsir(.moyassar))
        XCTAssertEqual(C.shown(saved: "arabic_saadi", hasMeaning: true, isArabic: false), .tafsir(.saadi))
        XCTAssertEqual(C.shown(saved: "meaning", hasMeaning: false, isArabic: false), .tafsir(.moyassar))
        XCTAssertEqual(WaqarTafsirKey.moyassar.credit, "التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف")
    }

    /// Two, three, four or five circles, for a finger anywhere on phones from the narrowest on.
    func testTheCirclesNeverTouchNorLeaveTheScreen() {
        let half = WaqarVerseRingPlaces.circle / 2
        for size in [CGSize(width: 320, height: 420), CGSize(width: 375, height: 560), CGSize(width: 393, height: 700), CGSize(width: 440, height: 800)] {
            for count in 2...WaqarVerseTool.allCases.count {
                for x in stride(from: CGFloat(0), through: size.width, by: size.width / 8) {
                    for y in stride(from: CGFloat(0), through: size.height, by: size.height / 12) {
                        let places = WaqarVerseRingPlaces.places(finger: CGPoint(x: x, y: y), width: size.width, height: size.height, count: count)
                        XCTAssertEqual(places.map(\.x), places.map(\.x).sorted())
                        for place in places {
                            XCTAssertTrue(place.x >= half && place.x <= size.width - half && place.y >= half && place.y <= size.height - half, "\(size) \(count) \(place)")
                        }
                        for (a, b) in zip(places, places.dropFirst()) {
                            XCTAssertGreaterThan(hypot(a.x - b.x, a.y - b.y), WaqarVerseRingPlaces.circle + 4)
                        }
                    }
                }
            }
        }
        let five = WaqarVerseRingPlaces.places(finger: CGPoint(x: 200, y: 400), width: 400, height: 800)
        XCTAssertEqual(five[2].x, 200, accuracy: 0.01)
        XCTAssertEqual(five[2].y, five.map(\.y).min())
        XCTAssertEqual(WaqarVerseTool.allCases[2], .tafsir)
    }

    private func place(_ first: (CGFloat, CGFloat, CGFloat), _ last: (CGFloat, CGFloat, CGFloat)? = nil) -> WaqarVerseCardPlace {
        func line(_ l: (CGFloat, CGFloat, CGFloat)) -> CGRect { CGRect(x: l.0, y: l.2, width: l.1 - l.0, height: 40) }
        return .place(first: line(first), last: line(last ?? first), width: 390, height: 700)
    }

    func testTheCardStandsWhereThereIsRoom() {
        let low = place((250, 370, 560))
        XCTAssertTrue(low.isAbove)
        XCTAssertEqual(low.edge, 546)
        XCTAssertEqual(low.maxHeight, 385, accuracy: 0.01)
        XCTAssertEqual(low.pointerX, 310 - 14)
        let high = place((20, 370, 40), (20, 60, 80))
        XCTAssertFalse(high.isAbove)
        XCTAssertEqual(high.edge, 120 + 14)
        XCTAssertEqual(high.pointerX, 33, "it stays clear of the round corner")
        // In the middle neither side has all of it: the larger one, and no more than it.
        let middle = place((20, 370, 320))
        XCTAssertFalse(middle.isAbove)
        XCTAssertEqual(middle.maxHeight, 700 - 8 - 360 - 14)
        XCTAssertEqual(place((375, 388, 560)).pointerX, 390 - 28 - 33)
    }

    func testAVerseThatFillsThePageIsCoveredOnlyThen() {
        let whole = place((20, 370, 60), (20, 370, 600))
        XCTAssertNil(whole.pointerX)
        XCTAssertGreaterThanOrEqual(whole.maxHeight, WaqarVerseCardPlace.least)
        for top in stride(from: CGFloat(0), through: 620, by: 20) {
            for tall in stride(from: CGFloat(0), through: 640 - top, by: 40) {
                let first = CGRect(x: 20, y: top, width: 350, height: 40), last = CGRect(x: 20, y: top + tall, width: 350, height: 40)
                let place = WaqarVerseCardPlace.place(first: first, last: last, width: 390, height: 700)
                let from = place.isAbove ? place.edge - place.maxHeight : place.edge, to = place.isAbove ? place.edge : place.edge + place.maxHeight
                XCTAssertTrue(from >= 7.9 && to <= 692.1, "\(top) \(tall) \(place)")
                XCTAssertLessThanOrEqual(place.maxHeight, 700 * 0.55 + 0.1)
                if place.pointerX != nil { XCTAssertTrue(to <= first.minY || from >= last.maxY) }
            }
        }
    }

    func testLongTextScrollsAndShortTextDoesNot() {
        let card = place((250, 370, 560))
        XCTAssertEqual(card.textHeight(wanted: 90, others: 120), 90)
        XCTAssertEqual(card.textHeight(wanted: 2000, others: 120), 385 - 120, accuracy: 0.01)
        XCTAssertEqual(card.textHeight(wanted: 2000, others: 380), 44)
    }

    /// A month over a page stands by itself; a day takes its language's own form.
    func testMonthHeadersAndDaysHaveTheirOwnForms() throws {
        defer { WaqarWords.use(.arabic) }
        let date = Date(timeIntervalSince1970: 1_798_538_400), zone = try XCTUnwrap(TimeZone(identifier: "Asia/Riyadh"))
        func said(_ code: String) throws -> [String] {
            WaqarWords.use(try XCTUnwrap(WaqarLanguage.of(code)))
            return [WaqarArabic.monthAndYear(date, timeZone: zone), WaqarArabic.fullDay(date, timeZone: zone)]
        }
        XCTAssertEqual(try said("de"), ["Dezember 2026", "29. Dezember 2026"])
        let russian = try said("ru")
        XCTAssertEqual(russian[0], "декабрь 2026")
        XCTAssertTrue(russian[1].hasPrefix("29 декабря 2026"), russian[1])
        XCTAssertEqual(try said("en"), ["December 2026", "29 December 2026"])
        XCTAssertEqual(try said("ar"), ["ديسمبر 2026", "29 ديسمبر 2026"])
        XCTAssertTrue(try said("hi")[1].contains("29"), "Western digits")
        XCTAssertTrue(try said("fa")[1].contains("2026"), "never the solar year")
    }

    func testPersianDatesStayGregorian() throws {
        defer { WaqarWords.use(.arabic) }
        WaqarWords.use(try XCTUnwrap(WaqarLanguage.of("fa")))
        XCTAssertEqual(WaqarArabic.locale.identifier, "fa@calendar=gregorian;numbers=latn")
        WaqarWords.use(try XCTUnwrap(WaqarLanguage.of("ur")))
        XCTAssertEqual(WaqarArabic.locale.identifier, "ur@numbers=latn")
    }
}
