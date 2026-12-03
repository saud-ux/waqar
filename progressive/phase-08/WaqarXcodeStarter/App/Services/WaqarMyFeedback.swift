import Combine
import Foundation

/// D183 (owner, 2026-12-03, option «أ» without its summary chips or privacy line): «ملاحظاتي» shows
/// the person who sent a note what became of it. The notes sent from this phone are kept here (their
/// kind, text, time and random reference); their status comes from `public.feedback_status`, which
/// answers for the references it is given and returns the status alone, never a message.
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
        case .new: return "وصلت"
        case .inProgress: return "قيد المعالجة"
        case .done: return "تمت"
        case .ignored: return "اطّلعنا عليها"
        }
    }

    static let steps = ["وصلت", "قيد المعالجة", "تمت"]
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

    var id: UUID { reference }
    var hasUpdate: Bool { status != seenStatus }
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

    /// Applies the statuses the server returned; a note it did not mention keeps what it had.
    static func applying(_ statuses: [UUID: WaqarFeedbackStatus], to list: [WaqarSentFeedback]) -> [WaqarSentFeedback] {
        list.map { note in
            var note = note
            if let status = statuses[note.reference] { note.status = status }
            return note
        }
    }

    static func markingSeen(_ list: [WaqarSentFeedback]) -> [WaqarSentFeedback] {
        list.map { note in
            var note = note
            note.seenStatus = note.status
            return note
        }
    }
}

enum WaqarFeedbackStatusService {
    static let endpoint = URL(string: "https://oirphxkoynjmqwaloexa.supabase.co/rest/v1/rpc/feedback_status")!

    static func request(for references: [UUID]) throws -> URLRequest {
        var request = URLRequest(url: endpoint, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue(WaqarFeedbackService.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let refs = references.prefix(100).map { $0.uuidString.lowercased() }
        request.httpBody = try JSONSerialization.data(withJSONObject: ["refs": refs], options: [.sortedKeys])
        return request
    }

    /// `[{"client_ref": "…", "status": "done"}, …]`; rows with an unknown status are skipped.
    static func decode(_ data: Data) -> [UUID: WaqarFeedbackStatus] {
        guard let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [:] }
        var result: [UUID: WaqarFeedbackStatus] = [:]
        for row in rows {
            guard let ref = (row["client_ref"] as? String).flatMap(UUID.init(uuidString:)),
                  let status = (row["status"] as? String).flatMap(WaqarFeedbackStatus.init(rawValue:)) else { continue }
            result[ref] = status
        }
        return result
    }

    static func fetch(_ references: [UUID], session: URLSession = .shared) async throws -> [UUID: WaqarFeedbackStatus] {
        guard !references.isEmpty else { return [:] }
        let (data, response) = try await session.data(for: request(for: references))
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else { throw WaqarFeedbackError.server(status: code) }
        return decode(data)
    }
}

/// The notes sent from this phone, shared by the «شاركنا رأيك» card and «ملاحظاتي».
@MainActor
final class WaqarMyFeedback: ObservableObject {
    static let shared = WaqarMyFeedback()

    @Published private(set) var notes: [WaqarSentFeedback]
    private var lastRefresh: Date?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        notes = WaqarSentFeedbackList.decode(defaults.data(forKey: WaqarSentFeedbackList.storageKey))
    }

    var hasUpdate: Bool { notes.contains(where: \.hasUpdate) }

    func record(_ feedback: WaqarFeedback) {
        save(WaqarSentFeedbackList.adding(feedback, at: Date(), to: notes))
    }

    /// Asks for the latest statuses; `force` skips the one-minute pause between lookups. Quietly keeps
    /// the last known statuses when offline. UI tests never reach the server.
    func refresh(force: Bool = false) async {
        guard !notes.isEmpty, defaults.string(forKey: WaqarFeedbackService.uiTestKey) == nil else { return }
        if !force, let lastRefresh, Date().timeIntervalSince(lastRefresh) < 60 { return }
        lastRefresh = Date()
        guard let statuses = try? await WaqarFeedbackStatusService.fetch(notes.map(\.reference)) else { return }
        save(WaqarSentFeedbackList.applying(statuses, to: notes))
    }

    func markSeen() {
        guard hasUpdate else { return }
        save(WaqarSentFeedbackList.markingSeen(notes))
    }

    private func save(_ list: [WaqarSentFeedback]) {
        notes = list
        defaults.set(WaqarSentFeedbackList.encode(list), forKey: WaqarSentFeedbackList.storageKey)
    }
}
