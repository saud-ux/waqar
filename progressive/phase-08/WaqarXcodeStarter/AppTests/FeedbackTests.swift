import XCTest

/// D92: the beta feedback sent from «المزيد». Builds the request only; nothing is sent.
final class FeedbackTests: XCTestCase {
    private func feedback(_ message: String, kind: WaqarFeedbackKind = .problem) -> WaqarFeedback {
        WaqarFeedback(kind: kind, message: message, appVersion: "1.0.0 (18)", osVersion: "18.1", device: "iPhone15,2")
    }

    func testBlankMessagesCannotBeSent() {
        XCTAssertFalse(feedback("").canSend)
        XCTAssertFalse(feedback("  \n\t ").canSend)
        XCTAssertThrowsError(try WaqarFeedbackService.request(for: feedback(" "))) { error in
            XCTAssertEqual(error as? WaqarFeedbackError, .emptyMessage)
        }
        XCTAssertTrue(feedback("الخط صغير في صفحة الأذكار").canSend)
    }

    func testRequestInsertsOnlyTheAgreedFields() throws {
        let request = try WaqarFeedbackService.request(for: feedback("  التنبيه لم يصل  \n", kind: .problem))
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url, WaqarFeedbackService.endpoint)
        XCTAssertEqual(request.url?.scheme, "https")
        XCTAssertEqual(request.value(forHTTPHeaderField: "apikey"), WaqarFeedbackService.publishableKey)
        XCTAssertTrue(WaqarFeedbackService.publishableKey.hasPrefix("sb_publishable_"), "never a secret key in the app")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Prefer"), "return=minimal")

        let body = try XCTUnwrap(request.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: String])
        XCTAssertEqual(Set(json.keys), ["kind", "message", "app_version", "os_version", "device", "client_ref"],
                       "no name, location or reading data; client_ref is the note's own random reference (D183)")
        XCTAssertEqual(json["kind"], "problem")
        XCTAssertEqual(json["message"], "التنبيه لم يصل", "sent trimmed")
        XCTAssertEqual(json["app_version"], "1.0.0 (18)")
    }

    func testKindsMatchTheTableCheck() {
        XCTAssertEqual(WaqarFeedbackKind.allCases.map(\.rawValue), ["suggestion", "problem"])
        XCTAssertEqual(WaqarFeedbackKind.allCases.map(\.title), ["اقتراح", "مشكلة"])
    }

    func testLengthIsCappedInUnicodeScalarsLikeTheServer() {
        let long = String(repeating: "و", count: WaqarFeedback.maxLength + 50)
        let clamped = WaqarFeedback.clamp(long)
        XCTAssertEqual(clamped.unicodeScalars.count, WaqarFeedback.maxLength)
        XCTAssertTrue(feedback(clamped).canSend)
        XCTAssertFalse(feedback(long).canSend)

        // One family emoji is one Character but several scalars; the server counts scalars.
        let emoji = String(repeating: "👨‍👩‍👧", count: 500)
        XCTAssertLessThanOrEqual(WaqarFeedback.clamp(emoji).unicodeScalars.count, WaqarFeedback.maxLength)
        XCTAssertEqual(WaqarFeedback.clamp("قصير"), "قصير")
    }

    func testDeviceModelIsReported() {
        XCTAssertFalse(WaqarFeedbackService.deviceModel.isEmpty)
    }
}
