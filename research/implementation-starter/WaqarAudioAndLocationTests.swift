import Foundation

@main struct WaqarAudioAndLocationTests {
    static func main() throws {
        let pending = WaqarAudioRightsRecord(
            assetID: "adhan-yasser-pending", sourceURL: "https://example.org/pending.mp3",
            status: .pending, allowedUses: [], permissionBasis: nil, evidenceReference: nil)
        let synthetic = WaqarAudioRightsRecord(
            assetID: "TEST_ONLY_synthetic", sourceURL: "https://example.org/test-only.mp3",
            status: .cleared, allowedUses: [.streaming],
            permissionBasis: "SYNTHETIC TEST ONLY — NOT ACTUAL RIGHTS",
            evidenceReference: "TEST FIXTURE ONLY")
        let gate = WaqarAudioRightsGate(records: [pending, synthetic])
        do { _ = try gate.authorize(assetID: "adhan-yasser-pending", for: .streaming); fatalError("Unauthorized") }
        catch WaqarAudioAuthorizationError.notCleared { }
        do { _ = try gate.authorize(assetID: "TEST_ONLY_synthetic", for: .download); fatalError("Unauthorized") }
        catch WaqarAudioAuthorizationError.useNotApproved { }
        let allowedURL = try gate.authorize(assetID: "TEST_ONLY_synthetic", for: .streaming)
        precondition(allowedURL.host == "example.org")
        let missingEvidence = WaqarAudioRightsRecord(
            assetID: "missing-evidence", sourceURL: "https://example.org/a.mp3",
            status: .cleared, allowedUses: [.streaming], permissionBasis: "unreviewed", evidenceReference: nil)
        do { _ = try WaqarAudioRightsGate(records: [missingEvidence]).authorize(assetID: "missing-evidence", for: .streaming); fatalError("Unauthorized") }
        catch WaqarAudioAuthorizationError.evidenceMissing { }
        let riyadh = WaqarPrayerCity(cityName: "الرياض", latitude: 24.7, longitude: 46.7,
                                     timeZoneID: "Asia/Riyadh")
        let jeddah = WaqarPrayerCity(cityName: "جدة", latitude: 21.5, longitude: 39.2,
                                     timeZoneID: "Asia/Riyadh")
        precondition(WaqarLocationDecision.shouldAcceptLocation(mode: .whileUsing, event: .foreground, candidate: riyadh))
        precondition(!WaqarLocationDecision.shouldAcceptLocation(mode: .whileUsing, event: .significantChangeInBackground, candidate: jeddah))
        precondition(WaqarLocationDecision.shouldAcceptLocation(mode: .always, event: .significantChangeInBackground, candidate: jeddah))
        precondition(WaqarLocationDecision.requiresPrayerRecalculation(previous: riyadh, next: jeddah))
        precondition(!WaqarLocationDecision.requiresPrayerRecalculation(previous: riyadh, next: riyadh))
        let invalid = WaqarPrayerCity(cityName: "invalid", latitude: 300, longitude: 46, timeZoneID: "Asia/Riyadh")
        precondition(!WaqarLocationDecision.shouldAcceptLocation(mode: .always, event: .foreground, candidate: invalid))
        print("PASS: denied media blocked, use-specific rights, missing evidence, foreground/background location policy")
    }
}
