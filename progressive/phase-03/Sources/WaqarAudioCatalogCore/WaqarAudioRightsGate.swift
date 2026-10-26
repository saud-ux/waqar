import Foundation

/// A documented grant is checked separately for streaming, downloads, bundling,
/// and notification use. Availability in a public API does NOT automatically
/// mean every downstream use is approved.
public enum WaqarAudioUse: String, Codable, Hashable {
    case streaming, download, bundled, notificationSound
}
public enum WaqarRightsStatus: String, Codable {
    case pending, cleared, rejected
}

public struct WaqarAudioRightsRecord: Codable {
    public let assetID: String
    public let sourceURL: String
    public let status: WaqarRightsStatus
    public let allowedUses: Set<WaqarAudioUse>
    /// Nonempty documented permission basis or URL to a public provider grant.
    public let permissionBasis: String?
    /// Reference to a saved permission/evidence record for later audit.
    public let evidenceReference: String?

    public init(assetID: String, sourceURL: String, status: WaqarRightsStatus,
                allowedUses: Set<WaqarAudioUse>, permissionBasis: String?,
                evidenceReference: String?) {
        self.assetID = assetID
        self.sourceURL = sourceURL
        self.status = status
        self.allowedUses = allowedUses
        self.permissionBasis = permissionBasis
        self.evidenceReference = evidenceReference
    }
}

public enum WaqarAudioAuthorizationError: Error, Equatable {
    case missingRecord, notCleared, useNotApproved, evidenceMissing, invalidURL
}

public struct WaqarAudioRightsGate {
    public let records: [String: WaqarAudioRightsRecord]

    public init(records: [WaqarAudioRightsRecord]) {
        self.records = Dictionary(records.map { ($0.assetID, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Must be called before AVPlayer, URLSession downloads or packaging assets.
    /// Expects an **exact** source URL verified by QA; does not fabricate MP3 file paths.
    public func authorize(assetID: String, for use: WaqarAudioUse) throws -> URL {
        guard let record = records[assetID] else { throw WaqarAudioAuthorizationError.missingRecord }
        guard record.status == .cleared else { throw WaqarAudioAuthorizationError.notCleared }
        guard record.allowedUses.contains(use) else { throw WaqarAudioAuthorizationError.useNotApproved }
        guard let permission = record.permissionBasis?.trimmingCharacters(in: .whitespacesAndNewlines),
              !permission.isEmpty,
              let evidence = record.evidenceReference?.trimmingCharacters(in: .whitespacesAndNewlines),
              !evidence.isEmpty else { throw WaqarAudioAuthorizationError.evidenceMissing }
        guard let url = URL(string: record.sourceURL), url.scheme == "https",
              let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil,
              url.fragment == nil else { throw WaqarAudioAuthorizationError.invalidURL }
        return url
    }
}
