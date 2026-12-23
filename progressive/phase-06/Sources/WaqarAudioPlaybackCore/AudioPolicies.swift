import Foundation

public enum AudioRightsScope: String, Codable, Hashable, Sendable {
    case streaming, offlineDownload, redistribution
}

public enum WaqarAudioError: Error, Equatable {
    case unsupportedTrack, insecureURL, unreviewedRights, missingScope, mismatchedLicense
    case expiredLicense, alreadyDownloading, badHTTP(Int), badContentType
    case unexpectedRedirect, emptyOrOversizedFile, invalidAudio, invalidManifest
    case fileNotFound, storageQuotaExceeded, invalidIdentifier
}

/// A URL appearing in a public API does not automatically confer these permissions.
/// Entries MUST be manually confirmed by the publisher before deployment.
public struct VerifiedAudioGrant: Codable, Sendable, Equatable {
    public let trackID: String
    public let exactSourceURL: String
    public let grantEvidenceURL: String
    public let reviewedBy: String
    public let reviewedAt: Date
    public let expiresAt: Date?
    public let scopes: Set<AudioRightsScope>
    public let approvedForRelease: Bool
    public init(trackID: String, exactSourceURL: String, grantEvidenceURL: String,
                reviewedBy: String, reviewedAt: Date, expiresAt: Date?,
                scopes: Set<AudioRightsScope>, approvedForRelease: Bool) {
        self.trackID=trackID;self.exactSourceURL=exactSourceURL
        self.grantEvidenceURL=grantEvidenceURL;self.reviewedBy=reviewedBy
        self.reviewedAt=reviewedAt;self.expiresAt=expiresAt
        self.scopes=scopes;self.approvedForRelease=approvedForRelease
    }
}

/// Use the exact verified track URL from provider metadata or curation.
/// Never guess it from a server base path and surah number.
public struct WaqarAudioTrack: Codable, Sendable, Equatable {
    public let reciterKey: String
    public let mushafID: Int
    public let surahNumber: Int
    public let exactURL: URL
    public init(reciterKey: String, mushafID: Int, surahNumber: Int, exactURL: URL) {
        self.reciterKey=reciterKey;self.mushafID=mushafID
        self.surahNumber=surahNumber;self.exactURL=exactURL
    }
    public var id: String { "\(reciterKey)__\(mushafID)__\(surahNumber)" }
}

public enum WaqarAudioAuthorization {
    public static let approvedReciterKeys: Set<String> = [
        // D132: محمد صديق المنشاوي replaced عمر بن ضياء; the key must match the verified tracks.
        // D207: بدر التركي replaced هزاع البلوشي.
        "yasser_aldossary", "muhammad_alminshawi", "badr_alturki",
        "maher_almuaiqly", "abdullah_albuayjan",
        // D175: علي جابر.
        "ali_jaber"
    ]
    /// D243: a reciter the owner adds from the control panel ("r-…"); its address still passes `validURL`.
    public static func isPanelReciterKey(_ key: String) -> Bool {
        key.range(of: "^r-[a-z0-9-]{1,40}$", options: .regularExpression) != nil
    }
    public static func validURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil,
              let host = url.host?.lowercased(), url.port == nil else {return false}
        // mp3quran-owned hosts. Not a claim that those files are licensed.
        return host == "mp3quran.net" || host.hasSuffix(".mp3quran.net")
    }
    public static func validate(_ track: WaqarAudioTrack, grant: VerifiedAudioGrant?,
                                scope: AudioRightsScope, now: Date = Date()) throws {
        guard approvedReciterKeys.contains(track.reciterKey) || isPanelReciterKey(track.reciterKey), track.mushafID > 0,
              (1...114).contains(track.surahNumber) else {throw WaqarAudioError.unsupportedTrack}
        guard validURL(track.exactURL) else {throw WaqarAudioError.insecureURL}
        guard let grant, grant.approvedForRelease, !grant.reviewedBy.trimmingCharacters(in:.whitespaces).isEmpty,
              let evidence=URL(string:grant.grantEvidenceURL), evidence.scheme == "https", evidence.host != nil,
              grant.reviewedAt <= now else {throw WaqarAudioError.unreviewedRights}
        guard grant.trackID == track.id, grant.exactSourceURL == track.exactURL.absoluteString else {
            throw WaqarAudioError.mismatchedLicense
        }
        guard grant.expiresAt.map({$0 > now}) ?? true else {throw WaqarAudioError.expiredLicense}
        guard grant.scopes.contains(scope) else {throw WaqarAudioError.missingScope}
    }
}
