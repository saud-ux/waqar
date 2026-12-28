import Combine
import Foundation
import WaqarPresentationCore
import WaqarWords

/// D240: a small card the owner puts at the top of «يومك» from the control panel. The person closes it once per id.
struct WaqarAnnouncement: Equatable {
    let id: String
    let title: String
    let body: String
    let link: URL?
    /// D267: a picture in `panel-files`, and the first and last day it shows, as `yyyy-MM-dd` on the phone's calendar.
    var image: String?
    var from: String?
    var until: String?

    func isOn(_ date: Date = Date()) -> Bool {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        let day = String(format: "%04d-%02d-%02d", locale: Locale(identifier: "en_US_POSIX"), parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        // Days written this way sort as they come.
        return (from.map { $0 <= day } ?? true) && (until.map { day <= $0 } ?? true)
    }
}

/// The settings the control panel changes without an update (D240, docs/backend/app-config/app_config.sql).
/// `WaqarAppConfig()` is the app exactly as without the panel. Each key is read alone: a bad value in one leaves
/// the others, and a key that is missing or not the agreed shape keeps its default. Same rules as Android's
/// `AppConfig`.
struct WaqarAppConfig: Equatable {
    /// The «يومك» cards in the app's own order.
    static let homeSectionIDs = ["friday", "reading", "progress", "verse"]
    static let ramadanHomeCard = "ramadan_home_card"
    static let verseShare = "verse_share"
    static let moreShareCards = "more_share_cards"
    static let featureNames = [ramadanHomeCard, verseShare, moreShareCards]
    static let wordsPerLanguage = 2000

    /// The «يومك» cards to show, in order.
    var homeSections: [String] = WaqarAppConfig.homeSectionIDs
    var announcement: WaqarAnnouncement? = nil
    /// Only the switches that are off matter: a missing one is on.
    var features: [String: Bool] = [:]
    /// Language code → Arabic key → the owner's word.
    var strings: [String: [String: String]] = [:]
    /// D242: the adhan sounds to offer, in order, the recordings not downloaded yet included.
    var adhanSounds: [WaqarAdhanChoice] = WaqarAdhanChoice.builtIns
    /// D243: every key as the server sent it (JSON), so each area of the panel reads its own key in its own file.
    var raw: [String: Data] = [:]

    /// D243: one key's value as JSON objects (arrays, dictionaries, strings, numbers, Bools), or nil.
    func value(_ key: String) -> Any? {
        raw[key].flatMap { try? JSONSerialization.jsonObject(with: $0, options: [.fragmentsAllowed]) }
    }

    func isOn(_ feature: String) -> Bool { features[feature] != false }
}

enum WaqarRemoteConfig {
    static let url = URL(string: WaqarRemoteBackgrounds.base + "/rest/v1/app_config?select=key,value")!
    /// A mistake on the panel cannot fill the phone.
    static let maxBytes = 1024 * 1024

    /// Not the caches folder: the owner's choices must not vanish when the phone frees space.
    static var file: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent("AppConfig", isDirectory: true).appendingPathComponent("config.json")
    }

    /// The rows `[{"key": …, "value": …}]` as the server sends them; nil when the answer is not that list.
    static func decode(_ data: Data) -> WaqarAppConfig? {
        guard data.count <= maxBytes,
              let rows = (try? JSONSerialization.jsonObject(with: data)) as? [Any] else { return nil }
        var values: [String: Any] = [:]
        for row in rows {
            guard let fields = row as? [String: Any], let key = fields["key"] as? String, let value = fields["value"] else { continue }
            values[key] = value
        }
        var config = WaqarAppConfig()
        for (key, value) in values {
            if let json = try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed]) { config.raw[key] = json }
        }
        if let value = values["home_sections"] { config.homeSections = sections(value) }
        if let value = values["announcement"] { config.announcement = announcement(value) }
        if let value = values["features"] { config.features = features(value) }
        if let value = values["strings"] { config.strings = strings(value) }
        // D267: the Arabic words of the names' pages, set on their own tab; a word in `strings` wins.
        let names = WaqarPanelNames(json: values[WaqarPanelNames.key]).words.filter { WaqarWords.accepts(key: $0.key, word: $0.value) }
        if !names.isEmpty { config.strings["ar"] = names.merging(config.strings["ar"] ?? [:]) { $1 } }
        if let value = values["adhan_sounds"], let sounds = WaqarRemoteAdhanSounds.decode(value) { config.adhanSounds = sounds }
        return config
    }

    /// The listed cards first, in the listed order, then the others in the app's order; minus the hidden.
    static func sections(_ value: Any) -> [String] {
        guard let list = value as? [Any] else { return WaqarAppConfig.homeSectionIDs }
        var listed: [String] = []
        var hidden = Set<String>()
        for item in list {
            guard let fields = item as? [String: Any], let id = fields["id"] as? String,
                  WaqarAppConfig.homeSectionIDs.contains(id), !listed.contains(id) else { continue }
            listed.append(id)
            if flag(fields["hidden"]) == true { hidden.insert(id) }
        }
        let rest = WaqarAppConfig.homeSectionIDs.filter { !listed.contains($0) }
        return (listed + rest).filter { !hidden.contains($0) }
    }

    static func announcement(_ value: Any) -> WaqarAnnouncement? {
        guard let fields = value as? [String: Any], flag(fields["active"]) == true,
              let rawID = fields["id"] as? String else { return nil }
        let id = rawID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard id.range(of: "^[A-Za-z0-9._-]{1,64}$", options: .regularExpression) != nil else { return nil }
        let title = ((fields["title"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let body = ((fields["body"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard title.count <= 80, body.count <= 400, !(title.isEmpty && body.isEmpty) else { return nil }
        let link = (fields["link"] as? String).flatMap { safeLink($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        func day(_ name: String) -> String? {
            (fields[name] as? String).flatMap { $0.range(of: "^[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$", options: .regularExpression) != nil ? $0 : nil }
        }
        return WaqarAnnouncement(id: id, title: title, body: body, link: link,
                                 image: (fields["image"] as? String).flatMap { WaqarPanelFiles.url($0) != nil ? $0 : nil },
                                 from: day("from"), until: day("until"))
    }

    /// Only an ordinary https address; anything else shows no link.
    static func safeLink(_ text: String) -> URL? {
        guard text.count <= 500,
              text.range(of: "^https://[A-Za-z0-9.-]+(:[0-9]{1,5})?([/?#][^\\s]*)?$", options: .regularExpression) != nil
        else { return nil }
        return URL(string: text)
    }

    static func features(_ value: Any) -> [String: Bool] {
        guard let fields = value as? [String: Any] else { return [:] }
        var result: [String: Bool] = [:]
        for name in WaqarAppConfig.featureNames {
            if let on = flag(fields[name]) { result[name] = on }
        }
        return result
    }

    static func strings(_ value: Any) -> [String: [String: String]] {
        guard let fields = value as? [String: Any] else { return [:] }
        var result: [String: [String: String]] = [:]
        for language in WaqarLanguage.allCases {
            guard let words = fields[language.code] as? [String: Any] else { continue }
            var accepted: [String: String] = [:]
            // Sorted, so which words fit under the limit does not change from one opening to the next.
            for key in words.keys.sorted() where accepted.count < WaqarAppConfig.wordsPerLanguage {
                if let word = words[key] as? String, WaqarWords.accepts(key: key, word: word) { accepted[key] = word }
            }
            if !accepted.isEmpty { result[language.code] = accepted }
        }
        return result
    }

    /// A JSON true or false only: JSONSerialization also reads 1 and 0 as Bool.
    static func flag(_ value: Any?) -> Bool? {
        guard let number = value as? NSNumber, CFGetTypeID(number as CFTypeRef) == CFBooleanGetTypeID() else { return nil }
        return number.boolValue
    }

    /// The body of a 200 answer, or nil. Nothing about the user is sent.
    static func fetch(session: URLSession) async -> Data? {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue(WaqarFeedbackService.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let reply = try? await session.data(for: request),
              (reply.1 as? HTTPURLResponse)?.statusCode == 200, reply.0.count <= maxBytes else { return nil }
        return reply.0
    }

    /// The last good answer, kept for the next opening (offline included).
    static func keep(_ data: Data) {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }

    static func kept() -> WaqarAppConfig? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return decode(data)
    }
}

/// D240: what the screens show now. At start it is the last good answer kept on the phone, or the app's own
/// defaults; the app asks for a new one in the background when it opens. Any failure keeps what is shown.
@MainActor
final class WaqarPanel: ObservableObject {
    static let shared = WaqarPanel()
    static let dismissedKey = "waqar.panel.dismissedAnnouncements"
    /// The settings are asked for at most this often (seconds). D242: 15 s instead of ten minutes, so every
    /// return to the app reads them again; while it is open the live listener (WaqarLive) asks at once.
    static let pause: TimeInterval = 15

    @Published private(set) var config: WaqarAppConfig
    /// The announcements closed on this phone, newest last.
    @Published private(set) var dismissed: [String]
    private let defaults: UserDefaults
    private var lastAsked: Date?
    private var isRefreshing = false
    /// D242: a change heard while a read was on its way; that read may have left before it.
    private var askAgain = false

    /// UI tests run with `-waqar.uitest.*` launch arguments; they never reach the network.
    private var isUITest: Bool {
        defaults.string(forKey: "waqar.uitest.resetPrayerSettings") != nil
            || defaults.string(forKey: WaqarFeedbackService.uiTestKey) != nil
    }

    init(defaults: UserDefaults = .standard, config kept: WaqarAppConfig? = WaqarRemoteConfig.kept()) {
        self.defaults = defaults
        dismissed = defaults.stringArray(forKey: Self.dismissedKey) ?? []
        config = kept ?? WaqarAppConfig()
        WaqarWords.usePanelWords(config.strings)
    }

    /// The announcement to show: active, and not closed on this phone.
    var announcement: WaqarAnnouncement? {
        guard let shown = config.announcement, !dismissed.contains(shown.id), shown.isOn() else { return nil }
        return shown
    }

    func dismiss(_ shown: WaqarAnnouncement) {
        dismissed = Array((dismissed.filter { $0 != shown.id } + [shown.id]).suffix(20))
        defaults.set(dismissed, forKey: Self.dismissedKey)
    }

    /// True when what the app shows has changed. `force` skips the pause (D242: a change heard live).
    @discardableResult
    func refresh(force: Bool = false, session: URLSession = .shared) async -> Bool {
        guard !isUITest else { return false }
        guard !isRefreshing else {
            // D242: read again as soon as this read is back.
            if force { askAgain = true }
            return false
        }
        if !force, let lastAsked, Date().timeIntervalSince(lastAsked) < Self.pause { return false }
        isRefreshing = true
        defer { isRefreshing = false }
        var changed = false
        repeat {
            askAgain = false
            lastAsked = Date()
            if let data = await WaqarRemoteConfig.fetch(session: session),
               let fresh = WaqarRemoteConfig.decode(data) {
                WaqarRemoteConfig.keep(data)
                if use(fresh) { changed = true }
            }
        } while askAgain
        return changed
    }

    /// Shows `new`; true when it differs from what was shown.
    @discardableResult
    func use(_ new: WaqarAppConfig) -> Bool {
        let changed = new != config
        config = new
        WaqarWords.usePanelWords(new.strings)
        return changed
    }
}
