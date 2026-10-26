// Add this file to the actual iOS app target. It is not built by Linux Swift Package tests.
#if canImport(AVFoundation) && canImport(UIKit)
import Foundation
import AVFoundation
import UIKit
import WaqarAudioPlaybackCore

/// Minimal iOS bridge. No raw public `play(url:)` entrypoint: rights are checked
/// *before* constructing AVPlayerItem. Device testing still required.
@MainActor
public final class WaqarAVPlayerAdapter {
    private let player = AVPlayer()
    public private(set) var currentlyPlaying: URL?
    public init() {}

    public func stream(track: WaqarAudioTrack, grant: VerifiedAudioGrant?, now: Date = Date()) throws {
        try WaqarAudioAuthorization.validate(track, grant: grant, scope: .streaming, now: now)
        try playValidated(track.exactURL)
    }

    /// `fileURL` must come from `WaqarOfflineAudioLibrary.localPlaybackURL`.
    public func playDownloaded(track: WaqarAudioTrack, grant: VerifiedAudioGrant?,
                               fileURL: URL, now: Date = Date()) throws {
        try WaqarAudioAuthorization.validate(track, grant: grant, scope: .offlineDownload, now: now)
        guard fileURL.isFileURL, FileManager.default.fileExists(atPath: fileURL.path),
              fileURL.pathExtension.lowercased() == "mp3" else { throw WaqarAudioError.fileNotFound }
        try playValidated(fileURL)
    }

    private func playValidated(_ url: URL) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        currentlyPlaying = url
        player.play()
    }

    public func pause() { player.pause() }
    public func resume() { if player.currentItem != nil { player.play() } }
    public func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        currentlyPlaying = nil
    }
    public func setRate(_ rate: Float) {
        guard player.currentItem != nil else {return}
        player.rate = max(0.75, min(1.5, rate))
    }
}
#endif
