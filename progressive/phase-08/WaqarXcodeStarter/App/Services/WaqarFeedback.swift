import Foundation
import WaqarWords

/// Beta feedback written in «المزيد» and sent without leaving the app (owner, 2026-11-25, D92).
///
/// Where it goes: the `public.feedback` table of the owner's Supabase project «waqar». The table
/// only accepts INSERT from the publishable key (row-level security; no SELECT, UPDATE or DELETE),
/// so a key shipped inside the app can add a message but can never read anyone's messages.
/// The owner reads them in the Supabase dashboard (Table Editor → feedback).
///
/// What is sent: the kind, the text the user typed, the app version, the iOS version and the
/// device model. No name, account, location or reading/prayer data is attached.
///
/// D183 (owner, 2026-12-03): each note also carries `client_ref`, a random UUID made for that note
/// alone and kept on this phone, so «ملاحظاتي» can ask for the note's status (and only its status)
/// through `public.feedback_status`. It is new for every note and tied to no person or device.
enum WaqarFeedbackKind: String, CaseIterable, Identifiable {
    case suggestion
    case problem

    var id: String { rawValue }

    var title: String {
        switch self {
        case .suggestion: return tr("اقتراح")
        case .problem: return tr("مشكلة")
        }
    }

    var placeholder: String {
        switch self {
        // D176 (owner, 2026-11-30, option «أ»): light Arabic any Arab reader understands.
        case .suggestion: return tr("عندك فكرة تجعل وقار أفضل؟ اكتبها هنا…")
        case .problem: return tr("ماذا حدث؟ وفي أي صفحة؟")
        }
    }
}

struct WaqarFeedback: Equatable {
    /// Matches the table's `char_length(message) <= 2000` check, which counts Unicode scalars.
    static let maxLength = 2000

    var kind: WaqarFeedbackKind
    var message: String
    var appVersion: String
    var osVersion: String
    var device: String
    /// D183: this note's own random reference (see the type's comment).
    var reference = UUID()

    var trimmedMessage: String { message.trimmingCharacters(in: .whitespacesAndNewlines) }

    var canSend: Bool {
        let text = trimmedMessage
        return !text.isEmpty && text.unicodeScalars.count <= Self.maxLength
    }

    /// Keeps typed or pasted text within the limit the server accepts.
    static func clamp(_ text: String) -> String {
        guard text.unicodeScalars.count > maxLength else { return text }
        var scalars = String.UnicodeScalarView()
        scalars.append(contentsOf: text.unicodeScalars.prefix(maxLength))
        return String(scalars)
    }

    /// The JSON body; column names are those of `public.feedback`.
    var body: [String: String] {
        ["kind": kind.rawValue,
         "message": trimmedMessage,
         "app_version": String(appVersion.prefix(40)),
         "os_version": String(osVersion.prefix(40)),
         "device": String(device.prefix(40)),
         "client_ref": reference.uuidString.lowercased()]
    }
}

enum WaqarFeedbackError: Error, Equatable {
    case emptyMessage
    case server(status: Int)
}

enum WaqarFeedbackService {
    static let endpoint = URL(string: "https://oirphxkoynjmqwaloexa.supabase.co/rest/v1/feedback")!
    /// Supabase publishable key, meant to ship in clients. With it the table accepts inserts only.
    static let publishableKey = "sb_publishable_R-BG_tD3-9CVAU3rL2yFwQ_nak88-jo"

    /// UI tests pass `-waqar.uitest.feedback sent` (or `failed`) so the form is exercised without
    /// sending anything to the real table.
    static let uiTestKey = "waqar.uitest.feedback"

    static func request(for feedback: WaqarFeedback) throws -> URLRequest {
        guard feedback.canSend else { throw WaqarFeedbackError.emptyMessage }
        var request = URLRequest(url: endpoint, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue(publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // The key cannot read the table back, so ask for no row in the response.
        request.setValue("return=minimal", forHTTPHeaderField: "Prefer")
        request.httpBody = try JSONSerialization.data(withJSONObject: feedback.body, options: [.sortedKeys])
        return request
    }

    static func send(_ feedback: WaqarFeedback, session: URLSession = .shared) async throws {
        switch UserDefaults.standard.string(forKey: uiTestKey) {
        case "sent":
            try await Task.sleep(nanoseconds: 300_000_000)
            return
        case "failed":
            try await Task.sleep(nanoseconds: 300_000_000)
            throw WaqarFeedbackError.server(status: 503)
        default:
            break
        }
        let (_, response) = try await session.data(for: request(for: feedback))
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw WaqarFeedbackError.server(status: status) }
    }

    /// The model identifier, e.g. "iPhone15,2" (the simulator reports the model it simulates).
    static var deviceModel: String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return simulated
        }
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { buffer in
            String(decoding: buffer.prefix(while: { $0 != 0 }), as: UTF8.self)
        }
    }
}
