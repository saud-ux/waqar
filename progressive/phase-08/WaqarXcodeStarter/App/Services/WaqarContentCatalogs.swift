import Foundation
import WaqarAdhkarCore
import WaqarAudioCatalogCore

/// Read-only content catalogs bundled with the app. Nothing here performs network requests.
enum WaqarContentCatalogs {
    /// The bundled adhkar corpus (Hisn al-Muslim, owner-approved D16). The UI may show ONLY
    /// `releasedItems(in:verifiedQuranCorpus:)`, which enforces the full review + rights gate.
    static func adhkar() -> AdhkarCatalog? { try? AdhkarCatalog.loadEditorialBundle() }

    /// Decoded once for the screens that read it on every render (Adhkar, Home, widget snapshot).
    static let bundledAdhkar: AdhkarCatalog? = adhkar()

    /// D243: the bundled adhkar with the control panel's changes now (key `adhkar`); the gate still applies.
    static var sharedAdhkar: AdhkarCatalog? { WaqarPanelAdhkar.catalog(from: bundledAdhkar) }

    /// True when at least one dhikr passes the gate (text-only entries need no Quran corpus).
    static var hasReleasedAdhkar: Bool {
        sharedAdhkar?.entries.contains { $0.mayPublish(verifiedQuranCorpus: false) } ?? false
    }

    struct ReciterSnapshotInfo: Decodable {
        let provider: String
        let retrieved_utc: String
    }

    /// The five owner-approved reciters resolved against the bundled MP3Quran metadata snapshot.
    /// A reciter missing from the provider stays in the list as `missingFromCatalog`.
    static func reciters(bundle: Bundle = .main) -> (reciters: [ResolvedReciter], retrievedUTC: String)? {
        guard let url = bundle.url(forResource: "mp3quran_approved_reciters_snapshot", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let info = try? JSONDecoder().decode(ReciterSnapshotInfo.self, from: data),
              let catalog = try? JSONDecoder().decode(ProviderCatalog.self, from: data) else { return nil }
        return (WaqarReciterResolver.resolve(catalog), info.retrieved_utc)
    }
}
