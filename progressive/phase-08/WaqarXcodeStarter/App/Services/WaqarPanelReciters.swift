import Foundation
import UIKit
import WaqarAudioCatalogCore
import WaqarAudioPlaybackCore

/// D243: the panel's key `reciters`: `[{"id","name"?,"hidden"?,"image"?}]` in order, and new reciters
/// `{"id":"r-<a-z0-9->","name","image"?,"base":"https://…mp3quran.net/…/"}` whose surah n plays `<base><nnn>.mp3`.
/// Listed first in the listed order, the app's reciters not listed after; at least one stays shown. The widget
/// list follows the same order. A missing or bad key keeps the app's own list.
struct WaqarPanelReciters: Equatable {
    struct Entry: Equatable {
        let id: String
        var name: String?
        var hidden = false
        var image: String?
        /// Only for a new reciter: where its surahs are.
        var base: URL?
    }

    var listed: [Entry] = []

    static let limit = 30

    /// https, an mp3quran.net host or one under it, no query, ending in "/" (the same host rule as the tracks).
    static func safeBase(_ value: Any?) -> URL? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespaces), text.count <= 300, text.hasSuffix("/"),
              let url = URL(string: text), WaqarAudioAuthorization.validURL(url) else { return nil }
        return url
    }

    static func decode(_ value: Any?, builtIn: Set<String>) -> WaqarPanelReciters {
        guard let list = value as? [Any] else { return WaqarPanelReciters() }
        var result = WaqarPanelReciters()
        for item in list where result.listed.count < limit {
            guard let fields = item as? [String: Any], let id = fields["id"] as? String,
                  !result.listed.contains(where: { $0.id == id }) else { continue }
            let name = WaqarPanelContent.text(fields["name"], limit: 60)
            let image = (fields["image"] as? String).flatMap { WaqarPanelContent.isSafePath($0) ? $0 : nil }
            let hidden = WaqarRemoteConfig.flag(fields["hidden"]) == true
            if builtIn.contains(id) {
                result.listed.append(Entry(id: id, name: name, hidden: hidden, image: image, base: nil))
            } else if WaqarAudioAuthorization.isPanelReciterKey(id), let name, let base = safeBase(fields["base"]) {
                result.listed.append(Entry(id: id, name: name, hidden: hidden, image: image, base: base))
            }
        }
        // At least one reciter stays shown.
        let builtInLeft = builtIn.contains { id in !result.listed.contains { $0.id == id } }
        if !builtInLeft && !result.listed.contains(where: { !$0.hidden }) {
            for index in result.listed.indices { result.listed[index].hidden = false }
        }
        return result
    }

    /// The reciters to show: the listed ones first, then the app's own not listed; the hidden ones left out.
    func apply(to bundled: [ResolvedReciter]) -> [ResolvedReciter] {
        guard !listed.isEmpty else { return bundled }
        var result: [ResolvedReciter] = []
        for entry in listed where !entry.hidden {
            if let own = bundled.first(where: { $0.ownerKey == entry.id }) {
                result.append(own)
            } else if let base = entry.base, let name = entry.name {
                result.append(.panelReciter(key: entry.id, name: name, server: base.absoluteString))
            }
        }
        for own in bundled where !listed.contains(where: { $0.id == own.ownerKey }) { result.append(own) }
        return result.isEmpty ? bundled : result
    }

    func entry(_ key: String) -> Entry? { listed.first { $0.id == key } }

    /// A new reciter's surah: `<base><nnn>.mp3`.
    func track(reciterKey: String, surah: Int) -> WaqarAudioTrack? {
        guard (1...114).contains(surah), let base = entry(reciterKey)?.base,
              let url = URL(string: base.absoluteString + String(format: "%03d.mp3", surah)),
              WaqarAudioAuthorization.validURL(url) else { return nil }
        return WaqarAudioTrack(reciterKey: reciterKey, mushafID: 1, surahNumber: surah, exactURL: url)
    }

    /// The same written basis as the app's own reciters (D28: MP3Quran's policy page), approved by the owner
    /// when they add the reciter on the panel.
    static func grant(for track: WaqarAudioTrack) -> VerifiedAudioGrant {
        VerifiedAudioGrant(trackID: track.id, exactSourceURL: track.exactURL.absoluteString,
                           grantEvidenceURL: "https://www.mp3quran.net/ar/privacy",
                           reviewedBy: "owner, control panel (D243)", reviewedAt: Date(timeIntervalSince1970: 1_790_000_000),
                           expiresAt: nil, scopes: [.streaming, .offlineDownload], approvedForRelease: true)
    }

    // MARK: - What the app shows now

    static let builtInKeys: Set<String> = Set(WaqarApprovedAudio.reciters.map(\.key))
    private static let cache = WaqarPanelCache<WaqarPanelReciters>()

    static var current: WaqarPanelReciters {
        cache.value(for: WaqarPanelContent.raw("reciters")) { decode(WaqarPanelContent.json($0), builtIn: builtInKeys) }
    }

    /// The panel's name for the reciter, as written.
    static func name(_ key: String) -> String? { current.entry(key)?.name }

    /// The reciter's photo: the panel's once it is on the phone, else the app's own.
    @MainActor
    static func photo(_ key: String) -> UIImage? {
        if let path = current.entry(key)?.image, let image = WaqarPanelImages.shared.image(path) { return image }
        return UIImage(named: "Reciter-" + key)
    }
}
