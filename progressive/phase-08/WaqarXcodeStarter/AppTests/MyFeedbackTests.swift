import XCTest

/// D183: «ملاحظاتي». Each note carries its own random reference; the phone keeps its notes and asks
/// for their status only. Nothing here reaches the network.
final class MyFeedbackTests: XCTestCase {
    private func note(_ message: String = "الخط صغير", kind: WaqarFeedbackKind = .problem) -> WaqarFeedback {
        WaqarFeedback(kind: kind, message: message, appVersion: "1.0.3 (35.1)", osVersion: "18.1", device: "iPhone15,2")
    }

    func testEveryNoteHasItsOwnReferenceAndSendsIt() throws {
        let first = note(), second = note()
        XCTAssertNotEqual(first.reference, second.reference, "a new random reference per note, not per device")
        let request = try WaqarFeedbackService.request(for: first)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: String])
        XCTAssertEqual(json["client_ref"], first.reference.uuidString.lowercased())
    }

    func testStatusesReadAsTheOwnerAgreed() {
        XCTAssertEqual(WaqarFeedbackStatus.allCases.map(\.rawValue), ["new", "in_progress", "done", "ignored"],
                       "the values of the table's status check")
        XCTAssertEqual(WaqarFeedbackStatus.allCases.map(\.title), ["وصلت", "قيد المعالجة", "تمت", "اطّلعنا عليها"])
        XCTAssertEqual(WaqarFeedbackStatus.allCases.map(\.step), [0, 1, 2, nil], "a set-aside note is off the track")
        XCTAssertEqual(WaqarFeedbackStatus.steps, ["وصلت", "قيد المعالجة", "تمت"])
    }

    func testTheListKeepsNewestFirstAndOnlyWhatWasSent() {
        let a = note("أولى", kind: .suggestion), b = note("  ثانية \n")
        var list = WaqarSentFeedbackList.adding(a, at: Date(timeIntervalSince1970: 1), to: [])
        list = WaqarSentFeedbackList.adding(b, at: Date(timeIntervalSince1970: 2), to: list)
        XCTAssertEqual(list.map(\.message), ["ثانية", "أولى"])
        XCTAssertEqual(list.map(\.kindTitle), ["مشكلة", "اقتراح"])
        XCTAssertEqual(list.map(\.status), [.new, .new])
        XCTAssertFalse(list.contains(where: \.hasUpdate), "a note just sent is not «جديد»")
        XCTAssertEqual(WaqarSentFeedbackList.adding(b, at: Date(), to: list).count, 2, "the same note is kept once")

        var many: [WaqarSentFeedback] = []
        for _ in 0..<(WaqarSentFeedbackList.limit + 5) { many = WaqarSentFeedbackList.adding(note(), at: Date(), to: many) }
        XCTAssertEqual(many.count, WaqarSentFeedbackList.limit)

        let round = WaqarSentFeedbackList.decode(WaqarSentFeedbackList.encode(list))
        XCTAssertEqual(round, list)
        XCTAssertEqual(WaqarSentFeedbackList.decode(nil), [])
        XCTAssertEqual(WaqarSentFeedbackList.decode(Data("not json".utf8)), [])
    }

    func testAStatusChangeIsNewUntilSeen() {
        let a = note("أ"), b = note("ب")
        let list = WaqarSentFeedbackList.adding(b, at: Date(), to: WaqarSentFeedbackList.adding(a, at: Date(), to: []))
        let updated = WaqarSentFeedbackList.applying([a.reference: .done, UUID(): .ignored], to: list)
        XCTAssertEqual(updated.first { $0.reference == a.reference }?.status, .done)
        XCTAssertEqual(updated.first { $0.reference == b.reference }?.status, .new, "unmentioned notes keep their status")
        XCTAssertEqual(updated.filter(\.hasUpdate).map(\.reference), [a.reference])
        let seen = WaqarSentFeedbackList.markingSeen(updated)
        XCTAssertFalse(seen.contains(where: \.hasUpdate))
        XCTAssertEqual(seen.first { $0.reference == a.reference }?.status, .done)
    }

    func testTheLookupSendsReferencesOnlyAndReadsStatusesOnly() throws {
        let refs = (0..<120).map { _ in UUID() }
        let request = try WaqarFeedbackStatusService.request(for: refs)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.absoluteString, "https://oirphxkoynjmqwaloexa.supabase.co/rest/v1/rpc/feedback_status")
        XCTAssertEqual(request.value(forHTTPHeaderField: "apikey"), WaqarFeedbackService.publishableKey)
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: [String]])
        XCTAssertEqual(Set(json.keys), ["refs"])
        XCTAssertEqual(json["refs"]?.count, 100, "the function accepts at most 100")
        XCTAssertEqual(json["refs"]?.first, refs[0].uuidString.lowercased())

        let a = UUID(), b = UUID()
        let body = """
        [{"client_ref":"\\(a.uuidString.lowercased())","status":"in_progress"},
         {"client_ref":"\\(b.uuidString.lowercased())","status":"archived"},
         {"client_ref":"not-a-uuid","status":"done"}]
        """
        XCTAssertEqual(WaqarFeedbackStatusService.decode(Data(body.utf8)), [a: .inProgress], "unknown rows are skipped")
        XCTAssertEqual(WaqarFeedbackStatusService.decode(Data("{}".utf8)), [:])
    }
}
