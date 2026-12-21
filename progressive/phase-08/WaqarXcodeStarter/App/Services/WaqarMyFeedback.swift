import Combine
import Foundation
import UIKit
import UserNotifications
import WaqarWords

/// D183 (owner, 2026-12-03, option «أ» without its summary chips or privacy line): «ملاحظاتي» shows
/// the person who sent a note what became of it. The notes sent from this phone are kept here (their
/// kind, text, time and random reference); their status comes from `public.feedback_status`, which
/// answers for the references it is given and returns the status alone, never a message.
///
/// D184 (owner, 2026-12-03): the owner can answer a note. The lookup also returns that reply, it
/// shows under the note as «رد فريق وقار», and the phone is told within seconds by a notification
/// (see `WaqarFeedbackPush`). Opening «ملاحظاتي» tells the server the reply was opened, which the
/// owner's board shows as «فتحه المرسل».
enum WaqarFeedbackStatus: String, Codable, Equatable, CaseIterable {
    case new
    case inProgress = "in_progress"
    case done
    case ignored

    /// Where the note is on «وصلت ← قيد المعالجة ← تمت»; nil for a note the owner set aside.
    var step: Int? {
        switch self {
        case .new: return 0
        case .inProgress: return 1
        case .done: return 2
        case .ignored: return nil
        }
    }

    /// What the sender reads. «متجاهلة» on the owner's board reads «اطّلعنا عليها» here.
    var title: String {
        switch self {
        case .new: return tr("وصلت")
        case .inProgress: return tr("قيد المعالجة")
        case .done: return tr("تمت")
        case .ignored: return tr("اطّلعنا عليها")
        }
    }

    static var steps: [String] { [tr("وصلت"), tr("قيد المعالجة"), tr("تمت")] }
}

struct WaqarSentFeedback: Codable, Equatable, Identifiable {
    let reference: UUID
    let kind: String
    let message: String
    let sentAt: Date
    /// The latest status known to this phone.
    var status: WaqarFeedbackStatus = .new
    /// The status the sender last saw in «ملاحظاتي»; a difference marks the note «جديد».
    var seenStatus: WaqarFeedbackStatus = .new
    /// D184: the owner's reply, if any, and the reply the sender last saw.
    var reply: String?
    var repliedAt: Date?
    var seenReply: String?

    var id: UUID { reference }
    var hasUnseenReply: Bool { reply != nil && reply != seenReply }
    var hasUpdate: Bool { status != seenStatus || hasUnseenReply }
    var kindTitle: String { WaqarFeedbackKind(rawValue: kind)?.title ?? kind }
}

/// The list kept on this phone, newest first. Pure functions, so they are tested on their own.
enum WaqarSentFeedbackList {
    static let storageKey = "waqar.feedback.sent.v1"
    /// Enough for any beta tester; the status lookup also accepts at most 100 references.
    static let limit = 50

    static func decode(_ data: Data?) -> [WaqarSentFeedback] {
        guard let data, let list = try? JSONDecoder().decode([WaqarSentFeedback].self, from: data) else { return [] }
        return list
    }

    static func encode(_ list: [WaqarSentFeedback]) -> Data? { try? JSONEncoder().encode(list) }

    static func adding(_ feedback: WaqarFeedback, at date: Date, to list: [WaqarSentFeedback]) -> [WaqarSentFeedback] {
        let sent = WaqarSentFeedback(reference: feedback.reference, kind: feedback.kind.rawValue,
                                     message: feedback.trimmedMessage, sentAt: date)
        return Array(([sent] + list.filter { $0.reference != sent.reference }).prefix(limit))
    }

    /// Applies what the server returned; a note it did not mention keeps what it had. A removed
    /// reply disappears with it.
    static func applying(_ answers: [UUID: WaqarFeedbackAnswer], to list: [WaqarSentFeedback]) -> [WaqarSentFeedback] {
        list.map { note in
            var note = note
            if let answer = answers[note.reference] {
                note.status = answer.status
                note.reply = answer.reply
                note.repliedAt = answer.repliedAt
            }
            return note
        }
    }

    static func markingSeen(_ list: [WaqarSentFeedback]) -> [WaqarSentFeedback] {
        list.map { note in
            var note = note
            note.seenStatus = note.status
            note.seenReply = note.reply
            return note
        }
    }
}

/// What the server says about one note: its status and the owner's reply, if any.
struct WaqarFeedbackAnswer: Equatable {
    var status: WaqarFeedbackStatus
    var reply: String?
    var repliedAt: Date?
}

/// The calls «ملاحظاتي» makes. Each sends only references this phone holds (and, for notifications,
/// the phone's notification address), never a message or anything about the person.
enum WaqarFeedbackStatusService {
    static let base = "https://oirphxkoynjmqwaloexa.supabase.co/rest/v1/rpc/"
    static let endpoint = URL(string: base + "feedback_status")!
    static let seenEndpoint = URL(string: base + "feedback_reply_seen")!
    static let pushEndpoint = URL(string: base + "feedback_register_push")!

    private static func post(_ url: URL, _ body: [String: Any]) throws -> URLRequest {
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue(WaqarFeedbackService.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
        return request
    }

    private static func refs(_ references: [UUID]) -> [String] { references.prefix(100).map { $0.uuidString.lowercased() } }

    static func request(for references: [UUID]) throws -> URLRequest {
        try post(endpoint, ["refs": refs(references)])
    }

    /// D184: the replies the sender has now seen, for «فتحه المرسل» on the owner's board.
    static func seenRequest(for references: [UUID]) throws -> URLRequest {
        try post(seenEndpoint, ["refs": refs(references)])
    }

    /// D184: where to send a reply notification for these notes. `token` is Apple's address for
    /// this app on this phone, as lowercase hex.
    static func pushRequest(for references: [UUID], token: String) throws -> URLRequest {
        try post(pushEndpoint, ["refs": refs(references), "token": token])
    }

    /// `[{"client_ref": "…", "status": "done", "reply": "…", "replied_at": "…"}, …]`; rows with an
    /// unknown status are skipped, and an empty reply counts as none.
    static func decode(_ data: Data) -> [UUID: WaqarFeedbackAnswer] {
        guard let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [:] }
        var result: [UUID: WaqarFeedbackAnswer] = [:]
        for row in rows {
            guard let ref = (row["client_ref"] as? String).flatMap(UUID.init(uuidString:)),
                  let status = (row["status"] as? String).flatMap(WaqarFeedbackStatus.init(rawValue:)) else { continue }
            let reply = (row["reply"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            result[ref] = WaqarFeedbackAnswer(status: status, reply: reply?.isEmpty == false ? reply : nil,
                                              repliedAt: (row["replied_at"] as? String).flatMap(date))
        }
        return result
    }

    /// Postgres writes `2026-12-03T05:12:44.123456+00:00`.
    static func date(_ text: String) -> Date? {
        let plain = ISO8601DateFormatter()
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: text) ?? plain.date(from: text)
    }

    static func fetch(_ references: [UUID], session: URLSession = .shared) async throws -> [UUID: WaqarFeedbackAnswer] {
        guard !references.isEmpty else { return [:] }
        let (data, response) = try await session.data(for: request(for: references))
        try check(response)
        return decode(data)
    }

    static func send(_ request: URLRequest, session: URLSession = .shared) async throws {
        let (_, response) = try await session.data(for: request)
        try check(response)
    }

    private static func check(_ response: URLResponse) throws {
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else { throw WaqarFeedbackError.server(status: code) }
    }
}

/// D184: the reply notification. Only a phone that has sent a note asks for notifications for this,
/// right after the note is sent, and registers with Apple; its address is then stored against its
/// own notes only, so a reply reaches that phone and nobody else.
enum WaqarFeedbackPush {
    /// The key a reply notification carries: the note's reference.
    static let referenceKey = "waqar_feedback_ref"
    static let tokenKey = "waqar.feedback.pushToken.v1"

    static func hex(_ token: Data) -> String { token.map { String(format: "%02x", $0) }.joined() }

    static func reference(in userInfo: [AnyHashable: Any]) -> UUID? {
        (userInfo[referenceKey] as? String).flatMap(UUID.init(uuidString:))
    }

    /// Asks for notifications if never asked (adhan reminders use the same permission), then
    /// registers with Apple when allowed. Quiet when declined.
    @MainActor
    static func registerIfAllowed(asking: Bool) async {
        let center = UNUserNotificationCenter.current()
        var status = await center.notificationSettings().authorizationStatus
        if status == .notDetermined, asking {
            _ = try? await center.requestAuthorization(options: [.alert, .badge, .sound])
            status = await center.notificationSettings().authorizationStatus
        }
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }
        UIApplication.shared.registerForRemoteNotifications()
    }
}

/// The notes sent from this phone, shared by the «شاركنا رأيك» card and «ملاحظاتي».
@MainActor
final class WaqarMyFeedback: ObservableObject {
    static let shared = WaqarMyFeedback()

    @Published private(set) var notes: [WaqarSentFeedback]
    private var lastRefresh: Date?
    private let defaults: UserDefaults
    private var isUITest: Bool { defaults.string(forKey: WaqarFeedbackService.uiTestKey) != nil }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        notes = WaqarSentFeedbackList.decode(defaults.data(forKey: WaqarSentFeedbackList.storageKey))
    }

    var hasUpdate: Bool { notes.contains(where: \.hasUpdate) }

    func record(_ feedback: WaqarFeedback) {
        save(WaqarSentFeedbackList.adding(feedback, at: Date(), to: notes))
        guard !isUITest else { return }
        // D184: so a reply can reach this phone. Apple calls back with the address (see `registerPush`).
        Task { await WaqarFeedbackPush.registerIfAllowed(asking: true) }
    }

    /// At launch: a phone that has sent notes keeps its notification address current.
    func registerPushAtLaunch() {
        guard !notes.isEmpty, !isUITest else { return }
        Task { await WaqarFeedbackPush.registerIfAllowed(asking: false) }
    }

    /// Apple gave this phone's notification address; it is stored against this phone's notes.
    func registerPush(_ token: Data) {
        let hex = WaqarFeedbackPush.hex(token)
        defaults.set(hex, forKey: WaqarFeedbackPush.tokenKey)
        let refs = notes.map(\.reference)
        guard !refs.isEmpty, !isUITest, let request = try? WaqarFeedbackStatusService.pushRequest(for: refs, token: hex) else { return }
        Task { try? await WaqarFeedbackStatusService.send(request) }
    }

    /// Asks for the latest statuses; `force` skips the one-minute pause between lookups. Quietly keeps
    /// the last known statuses when offline. UI tests never reach the server.
    func refresh(force: Bool = false) async {
        guard !notes.isEmpty, !isUITest else { return }
        if !force, let lastRefresh, Date().timeIntervalSince(lastRefresh) < 60 { return }
        lastRefresh = Date()
        guard let answers = try? await WaqarFeedbackStatusService.fetch(notes.map(\.reference)) else { return }
        save(WaqarSentFeedbackList.applying(answers, to: notes))
    }

    /// Opening «ملاحظاتي» clears «جديد», and tells the server which replies were opened.
    func markSeen() {
        guard hasUpdate else { return }
        let opened = notes.filter(\.hasUnseenReply).map(\.reference)
        save(WaqarSentFeedbackList.markingSeen(notes))
        guard !opened.isEmpty, !isUITest, let request = try? WaqarFeedbackStatusService.seenRequest(for: opened) else { return }
        Task { try? await WaqarFeedbackStatusService.send(request) }
    }

    private func save(_ list: [WaqarSentFeedback]) {
        notes = list
        defaults.set(WaqarSentFeedbackList.encode(list), forKey: WaqarSentFeedbackList.storageKey)
    }
}
