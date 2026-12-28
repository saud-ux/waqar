import XCTest
@testable import WaqarPresentationCore

/// The same cases as Android's `PanelLookTest`.
final class PanelLookTests: XCTestCase {
    private func json(_ text: String) throws -> Any { try JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed]) }
    private func look(_ text: String) throws -> WaqarPanelLook { WaqarPanelLook(json: try json(text)) }

    func testAWrongLookIsTheAppsOwn() throws {
        for bad in ["null", "[]", "3", #"{"colors":[],"corners":"2","text":{"home":"1.2"},"hide":{},"size":3}"#,
                    #"{"colors":{"light":{"card":"red"}},"corners":9,"text":{"reader":1.2,"home":3},"hide":["mushaf"]}"#] {
            XCTAssertEqual(try look(bad), WaqarPanelLook(), bad)
        }
    }

    func testColoursByNameAndByTheAppsOwnHex() throws {
        let look = try look(##"{"colors":{"light":{"card":"#ffffff","#2B5A3C":"#203A5C"},"all":{"#D6A954":"#101010"}}}"##)
        XCTAssertEqual(look.color(0xFFFAF3, in: .light), 0xFFFFFF)
        XCTAssertEqual(look.color(0x2B5A3C, in: .light), 0x203A5C)
        XCTAssertEqual(look.color(0x2B5A3C, in: .dark), 0x2B5A3C)
        XCTAssertEqual(look.color(0xD6A954, in: .olive), 0x101010)
        XCTAssertEqual(look.color(0xD6A954, in: nil), 0x101010)
    }

    func testWordsThatWouldBeHardToReadChangeNothing() throws {
        XCTAssertFalse(try look(##"{"colors":{"light":{"ink":"#C0B8A8"}}}"##).hasColors)
        XCTAssertFalse(try look(##"{"colors":{"dark":{"card":"#E0E0E0"}}}"##).hasColors)
        XCTAssertFalse(try look(##"{"colors":{"olive":{"accent":"#1C2620"}}}"##).hasColors)
        XCTAssertFalse(try look(##"{"colors":{"all":{"#121110":"#F0F0F0"}}}"##).hasColors)
        XCTAssertEqual(Array(try look(##"{"colors":{"light":{"card":"#FFFFFF"},"dark":{"page":"#FFFFFF"}}}"##).colors.keys), [.light])
    }

    func testSizesStayWithinWhatStillFits() throws {
        let look = try look(#"{"text":{"all":1.3,"home":1.3,"more":0.9},"size":{"home":0.9},"corners":0,"new":["badr"]}"#)
        XCTAssertEqual([look.text(.home), look.text(.quran), look.size(.home), look.size(.more), look.corners], [1.4, 1.3, 0.9, 1, 0])
        XCTAssertEqual(look.text(.more), 1.17, accuracy: 0.001)
        XCTAssertTrue(look.isNew("badr", own: false))
        XCTAssertFalse(look.isNew("widgets", own: true))
        XCTAssertTrue(WaqarPanelLook().isNew("widgets", own: true))
    }

    func testFirstChoicesAreRegisteredUnderThePhonesOwnKeys() throws {
        let value = try json(#"{"appearance":"pink","adhan_sound":"second","adhkar_text":2,"reader_text":1,"share_text":1.3,"share_logo":true,"notices":["adhan","x"]}"#)
        let found = WaqarPanelDefaults.registration(value)
        XCTAssertEqual(Set(found.keys), ["waqar.adhan.sound", "waqar.adhkar.textSize.v1", "waqar.reader.fontScale", "waqar.share.textSize", "waqar.share.brandLogo"])
        XCTAssertEqual(found["waqar.adhkar.textSize.v1"] as? Int, 2)
        XCTAssertEqual(WaqarPanelDefaults.firstNotices(value), ["adhan"])
        XCTAssertNil(WaqarPanelDefaults.firstNotices(nil))
        XCTAssertTrue(WaqarPanelDefaults.registration(nil).isEmpty)
    }

    func testNumbersOutOfRangeAreTheAppsOwn() throws {
        let value = try json(#"{"iftar_minutes":15,"controls_seconds":0,"entered_minutes":"10","sleep_short":true}"#)
        XCTAssertEqual([WaqarPanelNumber.iftarMinutes, .controlsSeconds, .enteredMinutes, .sleepShort].map { $0.value(in: value) }, [15, 2.5, 30, 15])
    }

    func testListsAreIdsOnlyAndNeverEmpty() throws {
        let value = try json(#"{"iftar_dua":["IFTAR_H177"],"tasbih":[],"calendar_dhikr":["نص مكتوب"],"widgets":{"order":["c","a"],"hide":["b","z"]},"share_fonts":{"hide":["a","b","c"]}}"#)
        XCTAssertEqual(WaqarPanelLists.ids(.iftar, own: ["IFTAR_H176"], in: value), ["IFTAR_H177"])
        XCTAssertEqual(WaqarPanelLists.ids(.tasbih, own: ["own"], in: value), ["own"])
        XCTAssertEqual(WaqarPanelLists.ids(.calendar, own: ["own"], in: value), ["own"])
        XCTAssertEqual(WaqarPanelLists.arranged(.widgets, ["a", "b", "c", "d"], in: value) { $0 }, ["c", "a", "d"])
        XCTAssertEqual(WaqarPanelLists.arranged(.shareFonts, ["a", "b", "c"], in: value) { $0 }, ["a", "b", "c"])
    }
}
