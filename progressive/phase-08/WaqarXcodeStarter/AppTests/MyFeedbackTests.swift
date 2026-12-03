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
        let updated = WaqarSentFeedbackList.applying([a.reference: WaqarFeedbackAnswer(status: .done),
                                                       UUID(): WaqarFeedbackAnswer(status: .ignored)], to: list)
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
        [{"client_ref":"\(a.uuidString.lowercased())","status":"in_progress"},
         {"client_ref":"\(b.uuidString.lowercased())","status":"archived"},
         {"client_ref":"not-a-uuid","status":"done"}]
        """
        XCTAssertEqual(WaqarFeedbackStatusService.decode(Data(body.utf8)), [a: WaqarFeedbackAnswer(status: .inProgress)],
                       "unknown rows are skipped")
        XCTAssertEqual(WaqarFeedbackStatusService.decode(Data("{}".utf8)), [:])
    }

    // MARK: D184, the owner's reply and its notification

    func testTheLookupReadsTheReply() throws {
        let a = UUID(), b = UUID()
        let body = """
        [{"client_ref":"\(a.uuidString.lowercased())","status":"done","reply":"  شكرًا لك \\n","replied_at":"2026-12-03T05:12:44.123456+00:00"},
         {"client_ref":"\(b.uuidString.lowercased())","status":"new","reply":"   ","replied_at":null}]
        """
        let answers = WaqarFeedbackStatusService.decode(Data(body.utf8))
        XCTAssertEqual(answers[a]?.reply, "شكرًا لك")
        XCTAssertEqual(try XCTUnwrap(answers[a]?.repliedAt).timeIntervalSince1970, 1_796_274_764.123, accuracy: 0.01)
        XCTAssertNil(answers[b]?.reply, "an empty reply counts as none")
        XCTAssertNil(answers[b]?.repliedAt)
        XCTAssertNotNil(WaqarFeedbackStatusService.date("2026-12-03T05:12:44+00:00"))
    }

    func testAReplyIsNewUntilOpenedAndAnEditIsNewAgain() {
        let a = note("أ")
        let list = WaqarSentFeedbackList.adding(a, at: Date(), to: [])
        let replied = WaqarSentFeedbackList.applying([a.reference: WaqarFeedbackAnswer(status: .new, reply: "شكرًا")], to: list)
        XCTAssertTrue(replied[0].hasUnseenReply)
        XCTAssertTrue(replied[0].hasUpdate, "a reply alone marks the note «جديد»")
        let seen = WaqarSentFeedbackList.markingSeen(replied)
        XCTAssertFalse(seen[0].hasUpdate)
        XCTAssertEqual(seen[0].reply, "شكرًا")
        let edited = WaqarSentFeedbackList.applying([a.reference: WaqarFeedbackAnswer(status: .new, reply: "شكرًا، أصلحناها")], to: seen)
        XCTAssertTrue(edited[0].hasUnseenReply, "an edited reply is new again")
        let removed = WaqarSentFeedbackList.applying([a.reference: WaqarFeedbackAnswer(status: .new)], to: seen)
        XCTAssertNil(removed[0].reply)
        XCTAssertFalse(removed[0].hasUpdate, "a removed reply is not news")

        let round = WaqarSentFeedbackList.decode(WaqarSentFeedbackList.encode(edited))
        XCTAssertEqual(round, edited)
        let older = Data(#"[{"reference":"\#(a.reference.uuidString)","kind":"problem","message":"أ","sentAt":0,"status":"done","seenStatus":"done"}]"#.utf8)
        XCTAssertEqual(WaqarSentFeedbackList.decode(older).first?.status, .done, "notes kept by 35.1 still read")
        XCTAssertNil(WaqarSentFeedbackList.decode(older).first?.reply)
    }

    func testTheReplyCallsSendReferencesAndTheAddressOnly() throws {
        let refs = [UUID(), UUID()]
        let seen = try WaqarFeedbackStatusService.seenRequest(for: refs)
        XCTAssertEqual(seen.url?.absoluteString, "https://oirphxkoynjmqwaloexa.supabase.co/rest/v1/rpc/feedback_reply_seen")
        let seenJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(seen.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(seenJSON.keys), ["refs"])

        let token = WaqarFeedbackPush.hex(Data([0x0a, 0xff, 0x10]))
        XCTAssertEqual(token, "0aff10")
        let push = try WaqarFeedbackStatusService.pushRequest(for: refs, token: token)
        XCTAssertEqual(push.url?.absoluteString, "https://oirphxkoynjmqwaloexa.supabase.co/rest/v1/rpc/feedback_register_push")
        XCTAssertEqual(push.value(forHTTPHeaderField: "apikey"), WaqarFeedbackService.publishableKey)
        let pushJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(push.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(pushJSON.keys), ["refs", "token"])
        XCTAssertEqual(pushJSON["refs"] as? [String], refs.map { $0.uuidString.lowercased() })
        XCTAssertEqual(pushJSON["token"] as? String, "0aff10")
    }

    func testOnlyAReplyNotificationOpensMyNotes() {
        let ref = UUID()
        XCTAssertEqual(WaqarFeedbackPush.reference(in: ["waqar_feedback_ref": ref.uuidString.lowercased()]), ref)
        XCTAssertNil(WaqarFeedbackPush.reference(in: ["aps": ["alert": "حان الآن موعد أذان الفجر"]]), "adhan notifications are untouched")
        XCTAssertNil(WaqarFeedbackPush.reference(in: ["waqar_feedback_ref": "not-a-uuid"]))
    }
}
