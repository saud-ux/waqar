import XCTest

/// 2026-12-26: the Friday line on «سماء المدينة» is black (D251's look) unless the user picks white; white gets a
/// soft dark shadow; every other template keeps its own colour and no shadow.
final class ShareNoteInkTests: XCTestCase {
    func testOnlyTheMadinahSkyOffersTheChoice() {
        XCTAssertTrue(WaqarShareNoteInk.offers(templateID: "11-madinah-sky"))
        for id in ["20-wall-shadow", "01-mosque-interior", "15-prophets-mosque-plaza", "remote-11-madinah-sky"] {
            XCTAssertFalse(WaqarShareNoteInk.offers(templateID: id), id)
            for choice in WaqarShareNoteInk.allCases {
                XCTAssertEqual(WaqarShareNoteInk.rgb(templateID: id, own: 0x6B6459, choice: choice), 0x6B6459, id)
                XCTAssertFalse(WaqarShareNoteInk.shadowed(templateID: id, choice: choice), id)
            }
        }
    }

    func testBlackIsTheDefaultAndWhiteIsShadowed() {
        XCTAssertEqual(WaqarShareNoteInk.storageKey, "waqar.share.fridayNoteInk")
        XCTAssertEqual(WaqarShareNoteInk(stored: ""), .black)
        XCTAssertEqual(WaqarShareNoteInk(stored: "something else"), .black)
        XCTAssertEqual(WaqarShareNoteInk(stored: "white"), .white)
        let sky = "11-madinah-sky"
        XCTAssertEqual(WaqarShareNoteInk.rgb(templateID: sky, own: 0x000000, choice: .black), 0x000000)
        XCTAssertEqual(WaqarShareNoteInk.rgb(templateID: sky, own: 0x000000, choice: .white), 0xFFFFFF)
        XCTAssertFalse(WaqarShareNoteInk.shadowed(templateID: sky, choice: .black))
        XCTAssertTrue(WaqarShareNoteInk.shadowed(templateID: sky, choice: .white))
    }
}
