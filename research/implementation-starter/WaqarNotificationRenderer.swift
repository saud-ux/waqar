import Foundation

/// Exact approved wording is read from config/WAQAR_NOTIFICATION_COPY_AR.json.
/// This renderer does not decide WHEN to schedule a notification.
public struct WaqarNotificationCatalog: Decodable {
    public let locale: String
    public let notifications: [WaqarNotificationTemplate]
    public let handling: WaqarNotificationHandling
}

public struct WaqarNotificationHandling: Decodable {
    public let no_quran_reading_history: WaqarTextPair
}

public struct WaqarTextPair: Decodable, Equatable {
    public let title: String
    public let body: String
}

public struct WaqarNotificationTemplate: Decodable {
    public let id: String
    public let title: String
    public let body: String
    public let variables: [String]
}

public enum WaqarNotificationRenderError: Error, Equatable {
    case unknownCategory(String)
    case missingVariable(String)
    case invalidVariable(String)
}

public struct WaqarNotificationRenderer {
    public let catalog: WaqarNotificationCatalog

    public init(catalogData: Data) throws {
        self.catalog = try JSONDecoder().decode(WaqarNotificationCatalog.self, from: catalogData)
    }

    /// time_remaining is a complete, correctly inflected Arabic duration (e.g. "10 دقائق").
    /// surah_name and page_num must come from verified Quran metadata, not guessed text.
    public func render(id: String, fields: [String: String]) throws -> WaqarTextPair {
        guard let template = catalog.notifications.first(where: { $0.id == id }) else {
            throw WaqarNotificationRenderError.unknownCategory(id)
        }
        if id == "daily_quran" &&
            (fields["surah_name"]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false ||
             fields["page_num"]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false) {
            return catalog.handling.no_quran_reading_history
        }

        // The owner approved location-free fallback where the city is unknown.
        // All normal city-inclusive copy stays byte-for-byte sourced from JSON.
        if ["adhan", "iftar"].contains(id) &&
           fields["city_name"]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false {
            let fallback = id == "adhan"
                ? "دخل وقت الصلاة. تقبّل الله طاعتك."
                : "دخل وقت المغرب. تقبّل الله صيامك."
            return WaqarTextPair(title: try substitute(template.title, fields: fields), body: fallback)
        }
        return WaqarTextPair(title: try substitute(template.title, fields: fields),
                             body: try substitute(template.body, fields: fields))
    }

    private func substitute(_ template: String, fields: [String: String]) throws -> String {
        var output = template
        let pattern = try! NSRegularExpression(pattern: #"\{([a-z_]+)\}"#)
        let matches = pattern.matches(in: template, range: NSRange(template.startIndex..., in: template))
        // Iterate backwards to preserve positions and avoid substring collisions.
        for match in matches.reversed() {
            guard let fullRange = Range(match.range(at: 0), in: output),
                  let keyRange = Range(match.range(at: 1), in: template) else { continue }
            let key = String(template[keyRange])
            guard let value = fields[key] else { throw WaqarNotificationRenderError.missingVariable(key) }
            let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty, !clean.contains("{"), !clean.contains("}") else {
                throw WaqarNotificationRenderError.invalidVariable(key)
            }
            output.replaceSubrange(fullRange, with: clean)
        }
        return output
    }
}
