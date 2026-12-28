import XCTest
import WaqarPresentationCore

/// D267: what was added to the older keys of the control panel, as the app reads it. The rows `look`, `defaults`, `numbers`
/// and `lists` themselves are tested in WaqarPresentationCore (`PanelLookTests`).
final class PanelD267Tests: XCTestCase {
    private func json(_ text: String) throws -> Any { try JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed]) }

    func testNewPlacesAndTheAppsOwnLinks() {
        XCTAssertEqual(WaqarOpens.parse("widgets"), .widgets)
        XCTAssertEqual(WaqarOpens.parse("waqar://quran/page/293"), .app(URL(string: "waqar://quran/page/293")!))
        XCTAssertEqual(WaqarOpens.parse("other://quran"), .none)
    }

    func testTheAnnouncementShowsOnlyBetweenItsDays() throws {
        let shown = try XCTUnwrap(WaqarRemoteConfig.announcement(try json(#"{"id":"a","active":true,"title":"ت","image":"../x","from":"2027-01-01","until":"2027-01-03"}"#)))
        XCTAssertNil(shown.image)
        let calendar = Calendar(identifier: .gregorian)
        let days = [(2026, 12, 31), (2027, 1, 1), (2027, 1, 3), (2027, 1, 4)].compactMap { calendar.date(from: DateComponents(year: $0.0, month: $0.1, day: $0.2, hour: 12)) }
        XCTAssertEqual(days.map(shown.isOn), [false, true, true, false])
    }

    func testAnOwnersReminderOfOneDay() throws {
        let list = WaqarCustomReminders.decode(try json(#"[{"id":"c-1","title":"ت","body":"ن","time":"09:00","date":"2027-02-01"},{"id":"c-2","title":"ت","body":"ن","time":"09:00","date":"2027-02-31"},{"id":"c-3","title":"ت","body":"ن","time":"09:00"}]"#))
        XCTAssertEqual(list.map(\.id), ["c-1", "c-3"])
        XCTAssertEqual(list.first?.date, "2027-02-01")
        XCTAssertEqual(WaqarCustomReminders.triggers(list, off: []).count, 2)
    }

    func testTheVerseRingClosesUpAroundTheFinger() {
        let two = WaqarVerseRingPlaces.places(finger: CGPoint(x: 200, y: 400), width: 400, height: 800, count: 2)
        XCTAssertEqual(two.count, 2)
        XCTAssertEqual((two[0].x + two[1].x) / 2, 200, accuracy: 0.01)
    }
}
