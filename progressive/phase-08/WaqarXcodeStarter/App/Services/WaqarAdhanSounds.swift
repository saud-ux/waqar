import Combine
import Foundation
import WaqarWords

/// D242: one sound in «صوت الأذان»: one of the app's own three (D60) or a muezzin's recording the owner adds
/// from the control panel (app_config key `adhan_sounds`). The person's choice is kept by `id`, so the
/// values saved before ("first", "second", "system") stay valid.
struct WaqarAdhanChoice: Hashable, Sendable {
    let id: String
    /// The panel's name; nil keeps the app's own name.
    var name: String? = nil
    /// A recording from the panel: its file in the bucket «adhan-sounds» and in Library/Sounds.
    var file: String? = nil
    /// The recording's length in seconds (the app's own sounds know theirs).
    var seconds: Double = 0

    static let first = WaqarAdhanChoice(id: WaqarAdhanSound.first.rawValue)
    static let second = WaqarAdhanChoice(id: WaqarAdhanSound.second.rawValue)
    static let system = WaqarAdhanChoice(id: WaqarAdhanSound.system.rawValue)
    static let fallback = first
    /// The app's own list, as without the panel.
    static let builtIns: [WaqarAdhanChoice] = WaqarAdhanSound.allCases.map { WaqarAdhanChoice(id: $0.rawValue) }

    /// The app's own sound this is, if it is one.
    var builtIn: WaqarAdhanSound? { file == nil ? WaqarAdhanSound(rawValue: id) : nil }

    /// Its name in the language on screen. The panel's name is shown as the owner wrote it.
    var title: String { name ?? builtIn?.title ?? tr("الأذان") }

    /// Seconds, for the «0:06 / 0:24» label (0 for the system sound).
    var clipLength: Double { builtIn?.clipLength ?? seconds }

    /// False only for the system sound, which has no clip to play in the app.
    var hasClip: Bool { builtIn?.resourceName != nil || file != nil }

    /// The clip the preview plays: the bundled one, or the recording on the phone.
    var playableURL: URL? {
        if let builtIn { return builtIn.bundledURL }
        guard let file else { return nil }
        let url = WaqarRemoteAdhanSounds.url(for: file)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}

/// D242: reading the `adhan_sounds` key and keeping its recordings on the phone. The same rules on Android
/// (docs/backend/app-config/D242-apps.md, 2026-12-23-live-and-sounds-D242.sql).
enum WaqarRemoteAdhanSounds {
    static let limit = 12
    /// The bucket refuses more; so does the phone.
    static let maxBytes = 3 * 1024 * 1024
    static let maxSeconds = 30.0

    static func fileURL(_ file: String) -> URL? {
        URL(string: WaqarRemoteBackgrounds.base + "/storage/v1/object/public/adhan-sounds/" + file)
    }

    /// Library/Sounds: where iOS looks for `UNNotificationSound(named:)`. Not Caches, which the phone may empty
    /// while the notices still name the file.
    static var folder: URL {
        let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        return library.appendingPathComponent("Sounds", isDirectory: true)
    }
    static func url(for file: String) -> URL { folder.appendingPathComponent(file) }

    /// UI tests run with `-waqar.uitest.*` launch arguments; they never reach the network.
    private static var isUITest: Bool {
        UserDefaults.standard.string(forKey: "waqar.uitest.resetPrayerSettings") != nil
            || UserDefaults.standard.string(forKey: WaqarFeedbackService.uiTestKey) != nil
    }

    static func isSafeID(_ id: String) -> Bool { id.range(of: "^[a-z0-9-]{1,40}$", options: .regularExpression) != nil }
    static func isSafeFile(_ file: String) -> Bool {
        file.range(of: "^[A-Za-z0-9._-]{1,80}\\.wav$", options: .regularExpression) != nil
    }

    /// The sounds to offer, in order: the listed first, then the app's own not listed in the app's order; minus
    /// the hidden; at most 12. nil when the value is not a list (the app's own list stays). Bad items are left out.
    static func decode(_ value: Any) -> [WaqarAdhanChoice]? {
        guard let items = value as? [Any] else { return nil }
        var listed: [WaqarAdhanChoice] = []
        var hidden = Set<String>()
        for item in items {
            guard let fields = item as? [String: Any], let id = fields["id"] as? String,
                  !listed.contains(where: { $0.id == id }) else { continue }
            let name = (fields["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let shownName = name.flatMap { !$0.isEmpty && $0.count <= 40 ? $0 : nil }
            if WaqarAdhanSound(rawValue: id) != nil {
                listed.append(WaqarAdhanChoice(id: id, name: shownName))
            } else {
                guard isSafeID(id), let file = fields["file"] as? String, isSafeFile(file),
                      let seconds = number(fields["seconds"]), seconds > 0, seconds <= maxSeconds else { continue }
                listed.append(WaqarAdhanChoice(id: id, name: shownName, file: file, seconds: seconds))
            }
            if WaqarRemoteConfig.flag(fields["hidden"]) == true { hidden.insert(id) }
        }
        let rest = WaqarAdhanChoice.builtIns.filter { own in !listed.contains { $0.id == own.id } }
        return Array((listed + rest).filter { !hidden.contains($0.id) }.prefix(limit))
    }

    /// A JSON number only (not true or false, which JSONSerialization also reads as numbers).
    static func number(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber, CFGetTypeID(number as CFTypeRef) != CFBooleanGetTypeID() else { return nil }
        let double = number.doubleValue
        return double.isFinite ? double : nil
    }

    /// The listed sounds that can be offered now: the app's own, and the recordings already on the phone. Never
    /// empty: with nothing left, «الأذان الأول».
    static func onPhone(_ listed: [WaqarAdhanChoice],
                        exists: (String) -> Bool = {
                            FileManager.default.fileExists(atPath: WaqarRemoteAdhanSounds.url(for: $0).path)
                        })
        -> [WaqarAdhanChoice] {
        let ready = listed.filter { choice in choice.file.map(exists) ?? true }
        return ready.isEmpty ? [.first] : ready
    }

    /// A WAV file starts with «RIFF» and has «WAVE» at byte 8.
    static func isWave(_ data: Data) -> Bool {
        let head = [UInt8](data.prefix(12))
        return head.count == 12 && head[0..<4].elementsEqual("RIFF".utf8) && head[8..<12].elementsEqual("WAVE".utf8)
    }

    /// Downloads the listed recordings that are not on the phone and deletes the ones no longer listed. True when
    /// a file came or went. Any failure leaves that sound out until the next try.
    static func sync(_ listed: [WaqarAdhanChoice], session: URLSession = .shared) async -> Bool {
        guard !isUITest else { return false }
        let manager = FileManager.default
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let files = listed.compactMap(\.file)
        var changed = false
        for file in files where !manager.fileExists(atPath: url(for: file).path) {
            guard let address = fileURL(file),
                  let download = try? await session.data(for: URLRequest(url: address, timeoutInterval: 30)),
                  (download.1 as? HTTPURLResponse)?.statusCode == 200,
                  download.0.count <= maxBytes, isWave(download.0) else { continue }
            if (try? download.0.write(to: url(for: file), options: .atomic)) != nil { changed = true }
        }
        let keep = Set(files)
        for name in (try? manager.contentsOfDirectory(atPath: folder.path)) ?? []
        where name.hasSuffix(".wav") && !keep.contains(name) {
            if (try? manager.removeItem(at: url(for: name))) != nil { changed = true }
        }
        return changed
    }

    /// The loudness of a 16-bit PCM WAV in `steps` bars, 7 to 34 points high like the app's own clips' waveforms
    /// (PrayerSoundInfoView); nil when the file is not that.
    static func loudness(_ data: Data, steps: Int = 32) -> [Double]? {
        guard steps > 0, isWave(data) else { return nil }
        let bytes = [UInt8](data)
        func u16(_ i: Int) -> Int { Int(bytes[i]) | Int(bytes[i + 1]) << 8 }
        func u32(_ i: Int) -> Int { u16(i) | u16(i + 2) << 16 }
        var offset = 12
        var bits = 0
        var channels = 1
        var samples: Range<Int>?
        while offset + 8 <= bytes.count {
            let id = String(decoding: bytes[offset..<offset + 4], as: UTF8.self)
            let size = u32(offset + 4)
            let start = offset + 8
            if id == "fmt ", start + 16 <= bytes.count {
                channels = max(1, u16(start + 2))
                bits = u16(start + 14)
            }
            if id == "data" {
                samples = start..<min(bytes.count, start + size)
                break
            }
            offset = start + size + (size & 1)
        }
        guard bits == 16, let samples else { return nil }
        let frameBytes = 2 * channels
        let frames = samples.count / frameBytes
        guard frames >= steps else { return nil }
        var levels: [Double] = []
        for step in 0..<steps {
            let from = frames * step / steps
            let to = frames * (step + 1) / steps
            var sum = 0.0
            for frame in from..<to {
                let i = samples.lowerBound + frame * frameBytes
                sum += abs(Double(Int16(bitPattern: UInt16(bytes[i]) | UInt16(bytes[i + 1]) << 8)))
            }
            levels.append(sum / Double(max(1, to - from)))
        }
        guard let top = levels.max(), top > 0 else { return Array(repeating: 7, count: steps) }
        return levels.map { 7 + 27 * $0 / top }
    }
}

/// D242: the sounds «صوت الأذان» offers now. It follows the panel's list (WaqarApp hands it over at launch and
/// on each change) and downloads the new recordings in the background; a recording shows once it is on the phone.
@MainActor
final class WaqarAdhanSounds: ObservableObject {
    static let shared = WaqarAdhanSounds(listed: WaqarPanel.shared.config.adhanSounds)

    @Published private(set) var list: [WaqarAdhanChoice]
    private var listed: [WaqarAdhanChoice]
    /// One download round at a time, in the order the lists came.
    private var syncing: Task<Void, Never>?
    private var levels: [String: [Double]] = [:]

    init(listed: [WaqarAdhanChoice]) {
        self.listed = listed
        list = WaqarRemoteAdhanSounds.onPhone(listed)
    }

    func use(_ new: [WaqarAdhanChoice]) {
        listed = new
        show()
        let previous = syncing
        syncing = Task { [weak self] in
            await previous?.value
            guard await WaqarRemoteAdhanSounds.sync(new) else { return }
            self?.show()
        }
    }

    private func show() {
        let fresh = WaqarRemoteAdhanSounds.onPhone(listed)
        if fresh != list { list = fresh }
    }

    /// What a notice plays for the chosen id: that sound when it is offered, otherwise «الأذان الأول» until it is
    /// ready again (the choice itself is kept).
    func resolve(_ id: String) -> WaqarAdhanChoice {
        list.first { $0.id == id } ?? list.first { $0.id == WaqarAdhanChoice.first.id } ?? .first
    }

    /// The waveform of a recording on the phone, read once.
    func levels(for choice: WaqarAdhanChoice) -> [Double]? {
        guard let file = choice.file else { return nil }
        if let known = levels[file] { return known }
        guard let data = try? Data(contentsOf: WaqarRemoteAdhanSounds.url(for: file)),
              let found = WaqarRemoteAdhanSounds.loudness(data) else { return nil }
        levels[file] = found
        return found
    }
}
