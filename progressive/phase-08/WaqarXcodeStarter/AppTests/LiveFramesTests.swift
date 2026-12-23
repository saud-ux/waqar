import XCTest

/// D242: what the app says to Supabase Realtime and how it reads the frames that come back
/// (docs/backend/app-config/D242-apps.md). No socket is opened here.
final class LiveFramesTests: XCTestCase {
    private func read(_ text: String) -> WaqarLiveFrames.Frame { WaqarLiveFrames.read(Data(text.utf8)) }

    func testTheSocketAddressCarriesOnlyThePublicKey() throws {
        let url = try XCTUnwrap(WaqarLiveFrames.socketURL(key: "sb_publishable_x-y"))
        XCTAssertEqual(url.absoluteString,
                       "wss://oirphxkoynjmqwaloexa.supabase.co/realtime/v1/websocket?apikey=sb_publishable_x-y&vsn=1.0.0")
    }

    func testTheJoinAsksForTheThreeTables() throws {
        let join = WaqarLiveFrames.join(key: "k")
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(join.utf8)) as? [String: Any])
        XCTAssertEqual(fields["topic"] as? String, "realtime:waqar-live")
        XCTAssertEqual(fields["event"] as? String, "phx_join")
        XCTAssertEqual(fields["ref"] as? String, "1")
        let payload = try XCTUnwrap(fields["payload"] as? [String: Any])
        XCTAssertEqual(payload["access_token"] as? String, "k")
        let config = try XCTUnwrap(payload["config"] as? [String: Any])
        XCTAssertEqual((config["broadcast"] as? [String: Any])?["self"] as? Bool, false)
        XCTAssertEqual((config["presence"] as? [String: Any])?["key"] as? String, "")
        let changes = try XCTUnwrap(config["postgres_changes"] as? [[String: String]])
        XCTAssertEqual(changes.map { $0["table"] }, ["app_config", "home_backgrounds", "share_backgrounds"])
        XCTAssertEqual(Set(changes.map { $0["event"] }), ["*"])
        XCTAssertEqual(Set(changes.map { $0["schema"] }), ["public"])
    }

    func testTheHeartbeat() throws {
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(WaqarLiveFrames.heartbeat(ref: 7).utf8)) as? [String: Any])
        XCTAssertEqual(fields["topic"] as? String, "phoenix")
        XCTAssertEqual(fields["event"] as? String, "heartbeat")
        XCTAssertEqual(fields["ref"] as? String, "7")
        XCTAssertNotNil(fields["payload"] as? [String: Any])
    }

    func testAChangeNamesItsTable() {
        for table in ["app_config", "home_backgrounds", "share_backgrounds"] {
            XCTAssertEqual(read(#"""
            {"event":"postgres_changes","topic":"realtime:waqar-live","ref":null,
             "payload":{"ids":[1],"data":{"schema":"public","table":"\#(table)","type":"UPDATE","record":{"key":"x"}}}}
            """#), .changed(table))
        }
        XCTAssertEqual(read(#"{"event":"postgres_changes","topic":"realtime:waqar-live","payload":{"data":{"table":"feedback"}}}"#),
                       .other, "a table the app does not read")
        XCTAssertEqual(read(#"{"event":"postgres_changes","payload":{"data":{}}}"#), .other)
    }

    func testTheJoinReplyAndTheRest() {
        XCTAssertEqual(read(#"{"event":"phx_reply","topic":"realtime:waqar-live","ref":"1","payload":{"status":"ok","response":{}}}"#), .joined)
        XCTAssertEqual(read(#"{"event":"phx_reply","topic":"realtime:waqar-live","ref":"1","payload":{"status":"error","response":{"reason":"x"}}}"#), .refused)
        XCTAssertEqual(read(#"{"event":"phx_error","topic":"realtime:waqar-live","payload":{}}"#), .refused)
        XCTAssertEqual(read(#"{"event":"phx_close","topic":"realtime:waqar-live","payload":{}}"#), .refused)
        XCTAssertEqual(read(#"{"event":"phx_reply","topic":"phoenix","ref":"2","payload":{"status":"ok","response":{}}}"#), .other,
                       "the heartbeat's reply")
        XCTAssertEqual(read(#"{"event":"system","topic":"realtime:waqar-live","payload":{"message":"Subscribed to PostgreSQL","status":"ok"}}"#), .other)
        for bad in ["", "null", "[]", "<html>", "{\"topic\":\"x\"}"] { XCTAssertEqual(read(bad), .other, bad) }
    }
}
