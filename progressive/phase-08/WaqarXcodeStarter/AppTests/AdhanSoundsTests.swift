import XCTest
import WaqarPrayerCore
import WaqarWords

/// D242: the adhan sounds the control panel lists (app_config key `adhan_sounds`), as the app reads them; anything
/// unexpected keeps the app's own three. The rules are Android's too (docs/backend/app-config/D242-apps.md).
final class AdhanSoundsTests: XCTestCase {
    override func tearDown() {
        WaqarWords.usePanelWords([:])
        WaqarWords.use(.arabic)
    }

    private func sounds(_ value: String) -> [WaqarAdhanChoice] {
        WaqarRemoteConfig.decode(Data("[{\"key\":\"adhan_sounds\",\"value\":\(value)}]".utf8))?.adhanSounds ?? []
    }
    private func ids(_ value: String) -> [String] { sounds(value).map(\.id) }

    func testWithoutTheKeyTheAppKeepsItsOwnThree() {
        XCTAssertEqual(WaqarRemoteConfig.decode(Data("[]".utf8))?.adhanSounds, WaqarAdhanChoice.builtIns)
        XCTAssertEqual(WaqarAdhanChoice.builtIns.map(\.id), ["first", "second", "system"])
        for bad in ["null", "7", "\"first\"", "{\"id\":\"first\"}", "true"] {
            XCTAssertEqual(ids(bad), ["first", "second", "system"], bad)
        }
    }

    func testABadSoundListLeavesTheOtherKeys() {
        let config = WaqarRemoteConfig.decode(Data("""
        [{"key":"adhan_sounds","value":"x"},{"key":"features","value":{"verse_share":false}}]
        """.utf8))
        XCTAssertEqual(config?.adhanSounds, WaqarAdhanChoice.builtIns)
        XCTAssertEqual(config?.isOn(WaqarAppConfig.verseShare), false)
    }

    func testTheOwnersOrderThenTheAppsOwnMinusTheHidden() {
        let list = sounds(#"""
        [{"id":"m-k3x9","name":"أذان الحرم","seconds":27.4,"file":"m-k3x9-5f2c1a.wav"},
         {"id":"first"},{"id":"second","hidden":true},{"id":"system"}]
        """#)
        XCTAssertEqual(list.map(\.id), ["m-k3x9", "first", "system"])
        XCTAssertEqual(list.first, WaqarAdhanChoice(id: "m-k3x9", name: "أذان الحرم", file: "m-k3x9-5f2c1a.wav", seconds: 27.4))
        XCTAssertEqual(ids(#"[{"id":"system"}]"#), ["system", "first", "second"], "the rest in the app's order")
        XCTAssertEqual(ids(#"[{"id":"first","hidden":true},{"id":"second","hidden":true},{"id":"system","hidden":true}]"#), [])
        XCTAssertEqual(ids(#"[{"id":"second","hidden":1},{"id":"first","hidden":"yes"}]"#), ["second", "first", "system"],
                       "hidden must be true itself")
    }

    func testANewSoundNeedsASafeIdFileAndLength() {
        func one(_ fields: String) -> [String] { ids("[{\(fields)}]") }
        let own = ["first", "second", "system"]
        XCTAssertEqual(one(#""id":"m-1","file":"m-1.wav","seconds":20"#), ["m-1"] + own)
        for bad in [#""id":"M-1","file":"m-1.wav","seconds":20"#, #""id":"m 1","file":"m-1.wav","seconds":20"#,
                    #""id":"\#(String(repeating: "a", count: 41))","file":"m-1.wav","seconds":20"#,
                    #""id":"m-1","seconds":20"#, #""id":"m-1","file":"m-1.mp3","seconds":20"#,
                    #""id":"m-1","file":"a/m-1.wav","seconds":20"#, #""id":"m-1","file":"m-1.WAV","seconds":20"#,
                    #""id":"m-1","file":"\#(String(repeating: "a", count: 81)).wav","seconds":20"#,
                    #""id":"m-1","file":"m-1.wav""#, #""id":"m-1","file":"m-1.wav","seconds":0"#,
                    #""id":"m-1","file":"m-1.wav","seconds":30.5"#, #""id":"m-1","file":"m-1.wav","seconds":"20""#,
                    #""id":"m-1","file":"m-1.wav","seconds":true"#, #""id":7,"file":"m-1.wav","seconds":20"#] {
            XCTAssertEqual(one(bad), own, bad)
        }
        XCTAssertEqual(one(#""id":"m-1","file":"m-1.wav","seconds":30"#), ["m-1"] + own, "30 seconds is allowed")
    }

    func testRepeatsAreIgnoredAndAtMostTwelve() {
        XCTAssertEqual(ids(#"[{"id":"second"},{"id":"second","hidden":true},{"id":"first"}]"#), ["second", "first", "system"])
        let many = (1...15).map { #"{"id":"m-\#($0)","file":"m-\#($0).wav","seconds":10}"# }.joined(separator: ",")
        let list = ids("[\(many)]")
        XCTAssertEqual(list.count, WaqarRemoteAdhanSounds.limit)
        XCTAssertEqual(list.first, "m-1")
        XCTAssertFalse(list.contains("first"), "the app's own come after the listed, so they fall off first")
    }

    func testNamesAndLengths() {
        let list = sounds(#"""
        [{"id":"first","name":"  أذان أبي  "},{"id":"second","name":"\#(String(repeating: "ا", count: 41))"},
         {"id":"m-2","file":"m-2.wav","seconds":17.9},{"id":"system","name":""}]
        """#)
        XCTAssertEqual(list[0].title, "أذان أبي")
        XCTAssertEqual(list[1].title, WaqarAdhanSound.second.title, "a name too long keeps the app's own")
        XCTAssertEqual(list[2].title, tr("الأذان"), "a recording without a name")
        XCTAssertEqual(list[3].title, WaqarAdhanSound.system.title)
        XCTAssertEqual(list[0].clipLength, WaqarAdhanSound.first.clipLength)
        XCTAssertEqual(list[2].clipLength, 17.9)
        XCTAssertNil(list[2].builtIn)
        XCTAssertTrue(list[2].hasClip)
        XCTAssertFalse(WaqarAdhanChoice.system.hasClip)
        XCTAssertNil(WaqarAdhanChoice(id: "first", file: "first.wav", seconds: 3).builtIn,
                     "a choice with a file is a recording, whatever its id")
    }

    func testTheSavedChoicesOfBeforeStayValid() {
        for own in WaqarAdhanSound.allCases {
            XCTAssertEqual(WaqarAdhanChoice(id: own.rawValue).builtIn, own)
        }
        XCTAssertEqual(WaqarAdhanChoice.fallback, .first)
    }

    func testOnlyRecordingsOnThePhoneAreOffered() {
        let recording = WaqarAdhanChoice(id: "m-1", file: "m-1.wav", seconds: 20)
        let listed = [recording, .first, .system]
        XCTAssertEqual(WaqarRemoteAdhanSounds.onPhone(listed, exists: { _ in false }), [.first, .system])
        XCTAssertEqual(WaqarRemoteAdhanSounds.onPhone(listed, exists: { $0 == "m-1.wav" }), listed)
        XCTAssertEqual(WaqarRemoteAdhanSounds.onPhone([recording], exists: { _ in false }), [.first], "never empty")
        XCTAssertEqual(WaqarRemoteAdhanSounds.onPhone([], exists: { _ in true }), [.first])
    }

    @MainActor
    func testAChoiceThatIsNotReadyPlaysTheFirstAdhan() {
        let waiting = WaqarAdhanChoice(id: "m-not-here", name: "مؤذن", file: "m-not-here-0.wav", seconds: 20)
        let renamedFirst = WaqarAdhanChoice(id: "first", name: "أذان أبي")
        let sounds = WaqarAdhanSounds(listed: [waiting, renamedFirst, .system])
        XCTAssertEqual(sounds.list, [renamedFirst, .system], "the recording waits for its file")
        XCTAssertEqual(sounds.resolve("m-not-here"), renamedFirst)
        XCTAssertEqual(sounds.resolve("second"), renamedFirst, "a hidden sound plays the first")
        XCTAssertEqual(sounds.resolve("system"), .system)
        XCTAssertEqual(WaqarAdhanSounds(listed: [.second]).resolve("first"), .first, "the first, also when it is hidden")
    }

    func testTheNoticePlaysTheRecordingOrTheBundledClip() {
        let recording = WaqarAdhanChoice(id: "m-1", file: "m-1.wav", seconds: 20)
        XCTAssertNil(WaqarFajrAlertSound.clipName(kind: .adhan, prayer: .dhuhr, adhanSound: recording),
                     "a recording is not a bundled clip")
        XCTAssertEqual(WaqarFajrAlertSound.clipName(kind: .beforePrayer, prayer: .fajr, adhanSound: recording), "waqar_fajr_alert")
        XCTAssertEqual(WaqarRemoteAdhanSounds.url(for: "m-1.wav").deletingLastPathComponent().lastPathComponent, "Sounds")
        XCTAssertEqual(WaqarRemoteAdhanSounds.url(for: "m-1.wav").deletingLastPathComponent()
                        .deletingLastPathComponent().lastPathComponent, "Library")
        XCTAssertEqual(WaqarRemoteAdhanSounds.fileURL("m-1.wav")?.absoluteString,
                       "https://oirphxkoynjmqwaloexa.supabase.co/storage/v1/object/public/adhan-sounds/m-1.wav")
    }

    // MARK: The files

    private func wave(_ samples: [Int16], bits: UInt16 = 16) -> Data {
        var data = Data()
        func text(_ value: String) { data.append(contentsOf: Array(value.utf8)) }
        func u16(_ value: UInt16) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        func u32(_ value: UInt32) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let body = UInt32(samples.count * 2)
        text("RIFF"); u32(36 + body); text("WAVE")
        text("fmt "); u32(16); u16(1); u16(1); u32(22050); u32(44100); u16(2); u16(bits)
        text("data"); u32(body)
        for sample in samples { u16(UInt16(bitPattern: sample)) }
        return data
    }

    func testOnlyAWaveFileIsKept() {
        XCTAssertTrue(WaqarRemoteAdhanSounds.isWave(wave([0, 1, 2])))
        XCTAssertFalse(WaqarRemoteAdhanSounds.isWave(Data("<html>not found</html>".utf8)))
        XCTAssertFalse(WaqarRemoteAdhanSounds.isWave(Data("RIFF".utf8)))
        XCTAssertFalse(WaqarRemoteAdhanSounds.isWave(Data()))
        XCTAssertEqual(WaqarRemoteAdhanSounds.maxBytes, 3_145_728)
    }

    func testTheWaveformHasTheRecordingsShape() throws {
        let silence = [Int16](repeating: 0, count: 32)
        let loud: [Int16] = (0..<32).map { $0 % 2 == 0 ? 1000 : -1000 }
        let levels = try XCTUnwrap(WaqarRemoteAdhanSounds.loudness(wave(silence + loud)))
        XCTAssertEqual(levels.count, 32)
        XCTAssertEqual(Array(levels.prefix(16)), Array(repeating: 7, count: 16), "silence is the lowest bar")
        XCTAssertEqual(Array(levels.suffix(16)), Array(repeating: 34, count: 16), "the loudest part the highest")
        XCTAssertEqual(WaqarRemoteAdhanSounds.loudness(wave(Array(repeating: 0, count: 64))), Array(repeating: 7, count: 32))
        XCTAssertNil(WaqarRemoteAdhanSounds.loudness(wave(Array(repeating: 9, count: 64), bits: 8)), "16-bit only")
        XCTAssertNil(WaqarRemoteAdhanSounds.loudness(wave([1, 2, 3])), "too short for the bars")
        XCTAssertNil(WaqarRemoteAdhanSounds.loudness(Data("nothing".utf8)))
    }
}
