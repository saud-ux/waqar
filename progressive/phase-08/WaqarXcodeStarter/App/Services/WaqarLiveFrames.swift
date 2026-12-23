import Foundation

/// D242: what the app says to Supabase Realtime and how it reads the answers (docs/backend/app-config/D242-apps.md).
/// The socket itself is in WaqarLive; this part opens nothing, so the unit tests read it alone.
enum WaqarLiveFrames {
    /// The tables the app reads again when they change.
    static let appConfig = "app_config"
    static let homeBackgrounds = "home_backgrounds"
    static let shareBackgrounds = "share_backgrounds"
    static let tables = [appConfig, homeBackgrounds, shareBackgrounds]
    static let topic = "realtime:waqar-live"

    /// What one frame from the server means to the app.
    enum Frame: Equatable {
        /// The channel is joined: changes will come.
        case joined
        /// The server refused or closed the channel: start again later.
        case refused
        /// A row of this table changed; the frame's row data is not trusted, the table is read again.
        case changed(String)
        /// Heartbeat replies, «Subscribed to PostgreSQL» and anything else.
        case other
    }

    static func socketURL(key: String = WaqarFeedbackService.publishableKey) -> URL? {
        var parts = URLComponents(string: WaqarRemoteBackgrounds.base.replacingOccurrences(of: "https://", with: "wss://")
            + "/realtime/v1/websocket")
        parts?.queryItems = [URLQueryItem(name: "apikey", value: key), URLQueryItem(name: "vsn", value: "1.0.0")]
        return parts?.url
    }

    /// The one frame sent when the socket opens: the three tables, all events, with the public key.
    static func join(key: String = WaqarFeedbackService.publishableKey) -> String {
        let changes = tables.map { ["event": "*", "schema": "public", "table": $0] }
        let message: [String: Any] = [
            "topic": topic, "event": "phx_join", "ref": "1",
            "payload": [
                "config": [
                    "broadcast": ["self": false],
                    "presence": ["key": ""],
                    "postgres_changes": changes,
                ] as [String: Any],
                "access_token": key,
            ] as [String: Any],
        ]
        let data = (try? JSONSerialization.data(withJSONObject: message, options: [.sortedKeys])) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    /// Sent every 25 seconds, so the server keeps the socket.
    static func heartbeat(ref: Int) -> String {
        #"{"topic":"phoenix","event":"heartbeat","payload":{},"ref":"\#(ref)"}"#
    }

    static func read(_ data: Data) -> Frame {
        guard let fields = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let event = fields["event"] as? String else { return .other }
        let topic = fields["topic"] as? String
        let payload = fields["payload"] as? [String: Any]
        switch event {
        case "postgres_changes":
            guard let row = payload?["data"] as? [String: Any], let table = row["table"] as? String,
                  tables.contains(table) else { return .other }
            return .changed(table)
        case "phx_reply" where topic == Self.topic:
            return (payload?["status"] as? String) == "ok" ? .joined : .refused
        case "phx_error", "phx_close":
            return topic == Self.topic ? .refused : .other
        default:
            return .other
        }
    }
}
