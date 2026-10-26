import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct DownloadedTransportFile {
    public let temporaryURL: URL
    public let finalURL: URL
    public let status: Int
    public let mimeType: String?
    public init(temporaryURL: URL, finalURL: URL, status: Int, mimeType: String?) {
        self.temporaryURL=temporaryURL;self.finalURL=finalURL;self.status=status;self.mimeType=mimeType
    }
}
public protocol WaqarAudioDownloading {
    func download(_ url: URL) async throws -> DownloadedTransportFile
}
public struct URLSessionAudioDownloading: WaqarAudioDownloading {
    public init() {}
    public func download(_ url: URL) async throws -> DownloadedTransportFile {
        var request=URLRequest(url:url)
        request.timeoutInterval=120
        request.setValue("audio/mpeg",forHTTPHeaderField:"Accept")
        let (file,response)=try await URLSession.shared.download(for:request)
        guard let http=response as? HTTPURLResponse,let final=http.url else {throw WaqarAudioError.badHTTP(0)}
        return DownloadedTransportFile(temporaryURL:file,finalURL:final,status:http.statusCode,mimeType:http.mimeType)
    }
}

public struct OfflineRecording: Codable, Equatable, Sendable {
    public let trackID: String
    public let sourceURL: String
    public let filename: String
    public let storedBytes: Int64
    public let savedAt: Date
}
private struct OfflineManifest: Codable {
    let version: Int
    var recordings: [OfflineRecording]
}

public actor WaqarOfflineAudioLibrary {
    private let directory: URL
    private let manifest: URL
    private let downloader: any WaqarAudioDownloading
    private let maxTrackBytes: Int64
    private let maxTotalBytes: Int64
    private var recordings: [String:OfflineRecording] = [:]
    private var inProgress: Set<String> = []

    public init(root: URL, downloader: any WaqarAudioDownloading = URLSessionAudioDownloading(),
                maxTrackBytes: Int64 = 150_000_000, maxTotalBytes: Int64 = 3_000_000_000) throws {
        guard maxTrackBytes > 0,maxTotalBytes >= maxTrackBytes else {throw WaqarAudioError.storageQuotaExceeded}
        self.directory=root.appendingPathComponent("recitations",isDirectory:true)
        self.manifest=root.appendingPathComponent("waqar_audio_manifest.json")
        self.downloader=downloader
        self.maxTrackBytes=maxTrackBytes;self.maxTotalBytes=maxTotalBytes
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        if FileManager.default.fileExists(atPath:manifest.path) {
            guard let data=try? Data(contentsOf:manifest),data.count < 5_000_000,
                  let index=try? JSONDecoder().decode(OfflineManifest.self,from:data),index.version==1,
                  index.recordings.allSatisfy({ Self.safeFilename($0.filename) && $0.trackID.count < 180 && $0.storedBytes > 0 }),
                  Set(index.recordings.map(\.trackID)).count == index.recordings.count
            else {throw WaqarAudioError.invalidManifest}
            self.recordings=Dictionary(uniqueKeysWithValues:index.recordings.map{($0.trackID,$0)})
        }
    }

    private static func safeFilename(_ name: String) -> Bool {
        !name.isEmpty && name == (name as NSString).lastPathComponent &&
        !name.contains("..") && name.hasSuffix(".mp3") && name.count < 200
    }
    private func keyFilename(_ track: WaqarAudioTrack) throws -> String {
        guard track.reciterKey.allSatisfy({$0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_")}) else {
            throw WaqarAudioError.invalidIdentifier
        }
        return "\(track.id).mp3"
    }
    private func fileURL(_ rec: OfflineRecording) -> URL {directory.appendingPathComponent(rec.filename)}
    private func persist(_ new: [String:OfflineRecording]) throws {
        let content=try JSONEncoder().encode(OfflineManifest(version:1,recordings:new.values.sorted(by:{$0.trackID < $1.trackID})))
        try content.write(to:manifest,options:.atomic)
        recordings=new
    }
    private func validMP3(_ url: URL) -> Bool {
        guard let handle=try? FileHandle(forReadingFrom:url) else {return false}
        defer {try? handle.close()}
        guard let head=try? handle.read(upToCount:12),head.count >= 3 else {return false}
        if head.prefix(3) == Data("ID3".utf8) {return true}
        return head[0] == 0xFF && (head[1] & 0xE0) == 0xE0 && (head[1] & 0x06) != 0
    }

    public func savedRecordings() -> [OfflineRecording] {recordings.values.sorted{$0.trackID < $1.trackID}}
    public func storageUsageBytes() -> Int64 {recordings.values.reduce(0){$0+$1.storedBytes}}
    public func localPlaybackURL(track: WaqarAudioTrack, grant: VerifiedAudioGrant?, now: Date=Date()) throws -> URL? {
        try WaqarAudioAuthorization.validate(track,grant:grant,scope:.offlineDownload,now:now)
        guard let rec=recordings[track.id],rec.sourceURL==track.exactURL.absoluteString else {return nil}
        let u=fileURL(rec)
        guard FileManager.default.fileExists(atPath:u.path),validMP3(u) else {return nil}
        return u
    }
    public func downloadableURL(track: WaqarAudioTrack, grant: VerifiedAudioGrant?, now:Date=Date()) throws -> URL {
        try WaqarAudioAuthorization.validate(track,grant:grant,scope:.offlineDownload,now:now)
        return track.exactURL
    }
    /// Safe foreground download. For background and resumable transfers use iOS URLSession delegate integration.
    @discardableResult
    public func download(track: WaqarAudioTrack, grant: VerifiedAudioGrant?,now:Date=Date()) async throws -> OfflineRecording {
        try WaqarAudioAuthorization.validate(track,grant:grant,scope:.offlineDownload,now:now)
        guard !inProgress.contains(track.id) else {throw WaqarAudioError.alreadyDownloading}
        inProgress.insert(track.id)
        defer {inProgress.remove(track.id)}
        if let old=recordings[track.id],old.sourceURL==track.exactURL.absoluteString,validMP3(fileURL(old)) {return old}
        let item=try await downloader.download(track.exactURL)
        // URLSession's temporary file may disappear; validate immediately after completion.
        defer {try? FileManager.default.removeItem(at:item.temporaryURL)}
        guard item.status == 200 else {throw WaqarAudioError.badHTTP(item.status)}
        guard item.finalURL == track.exactURL else {throw WaqarAudioError.unexpectedRedirect}
        if let mime=item.mimeType?.lowercased(), !["audio/mpeg","audio/mp3","application/octet-stream"].contains(mime) {
            throw WaqarAudioError.badContentType
        }
        let attrs=try FileManager.default.attributesOfItem(atPath:item.temporaryURL.path)
        guard let bytes=(attrs[.size] as? NSNumber)?.int64Value,bytes > 100,bytes <= maxTrackBytes else {
            throw WaqarAudioError.emptyOrOversizedFile
        }
        guard validMP3(item.temporaryURL) else {throw WaqarAudioError.invalidAudio}
        let previous=recordings[track.id]
        let priorBytes=previous?.storedBytes ?? 0
        guard storageUsageBytes()-priorBytes+bytes <= maxTotalBytes else {throw WaqarAudioError.storageQuotaExceeded}
        let name=try keyFilename(track),target=directory.appendingPathComponent(name)
        // Stage the new bytes, write manifest, then retire previous data. All writes happen inside the actor.
        let staged=directory.appendingPathComponent(UUID().uuidString+".pending")
        try FileManager.default.copyItem(at:item.temporaryURL,to:staged)
        var backup:URL?=nil
        if FileManager.default.fileExists(atPath:target.path) {
            let oldBackup=directory.appendingPathComponent(UUID().uuidString+".backup")
            try FileManager.default.moveItem(at:target,to:oldBackup)
            backup=oldBackup
        }
        do {
            try FileManager.default.moveItem(at:staged,to:target)
            let record=OfflineRecording(trackID:track.id,sourceURL:track.exactURL.absoluteString,
                                        filename:name,storedBytes:bytes,savedAt:now)
            var next=recordings;next[track.id]=record
            try persist(next)
            if let backup {try? FileManager.default.removeItem(at:backup)}
            return record
        } catch {
            try? FileManager.default.removeItem(at:staged)
            try? FileManager.default.removeItem(at:target)
            if let backup {try? FileManager.default.moveItem(at:backup,to:target)}
            throw error
        }
    }
    public func delete(trackID: String) throws {
        guard let existing=recordings[trackID] else {return}
        var next=recordings;next.removeValue(forKey:trackID)
        try persist(next)
        try? FileManager.default.removeItem(at:fileURL(existing))
    }
}
