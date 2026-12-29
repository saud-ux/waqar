import Combine
import Foundation
import WaqarPresentationCore
import WaqarWords

/// D234, D282: the files of meanings inside the app, read as the downloaded ones are (`WaqarQuranMeanings` in
/// WaqarPresentationCore).
extension WaqarQuranMeanings {
    static func resourceName(_ language: WaqarLanguage) -> String { "quran_meanings_\(language.code)" }

    /// The meanings bundled for `language`; nil in Arabic, which has the Quran itself, and for a language without a file.
    static func load(_ language: WaqarLanguage, bundle: Bundle = .main) -> WaqarQuranMeanings? {
        guard language != .arabic,
              let url = bundle.url(forResource: resourceName(language), withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? WaqarQuranMeanings(data: data, isRightToLeft: language.isRightToLeft)
    }

    /// The tafsir inside the app; nil for one that is only downloaded.
    static func load(_ key: WaqarTafsirKey, bundle: Bundle = .main) -> WaqarQuranMeanings? {
        guard let url = bundle.url(forResource: "tafsir_\(key.rawValue).json", withExtension: "gz"),
              let data = try? Data(contentsOf: url), let json = WaqarEncGzip.unpack(data) else { return nil }
        return try? WaqarQuranMeanings(data: json, isRightToLeft: true)
    }
}

/// The meanings of the Quran shown now (D282): those the person chose in «لغة معاني القرآن», in any language, or those
/// of the app's language, of what is on the phone. Read once, away from the main thread; none in Arabic until chosen.
@MainActor
final class WaqarMeanings: ObservableObject {
    static let shared = WaqarMeanings()
    static let key = "waqar.quran.meaning"

    @Published private(set) var current: WaqarQuranMeanings?
    /// Nil follows the app's language; `WaqarMeaningChoice.none` is «بدون ترجمة»; else the file's id.
    var saved: String? { pick.saved }
    @Published private var pick: WaqarMeaningPick

    private let store = WaqarEncStore.shared
    /// The id and version that `current` was read from.
    private var shown: String?
    private var watch: AnyCancellable?

    private init() {
        pick = WaqarMeaningPick(saved: UserDefaults.standard.string(forKey: Self.key))
        // Published before the value changes, so it is read on the next turn.
        watch = store.$installed.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] _ in
            MainActor.assumeIsolated { self?.changed() }
        }
    }

    private func isOnPhone(_ id: String) -> Bool { WaqarMeaningChoice.onPhone(store.installed).contains { $0.id == id } }

    private func changed() {
        if pick.arrived(isOnPhone: { store.isOnPhone(WaqarEncRef(.meanings, $0)) }) { keep() }
        Task { await follow() }
    }

    /// A row of the list: shown at once when it is on the phone, else downloaded first. The last row tapped is the one shown.
    func choose(_ item: WaqarEncItem) {
        if pick.tap(item.id, isOnPhone: isOnPhone(item.id)) {
            store.download(.meanings, item)
        } else {
            keep()
            Task { await follow() }
        }
    }

    /// The download of a row was cancelled.
    func cancel(_ id: String) {
        pick.drop(id)
        store.cancel(WaqarEncRef(.meanings, id))
    }

    private func keep() {
        if let id = pick.saved {
            UserDefaults.standard.set(id, forKey: Self.key)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.key)
        }
    }

    /// What is chosen now, whether or not it has been read yet.
    var item: WaqarEncItem? {
        WaqarMeaningChoice.shown(saved: saved, language: WaqarWords.language.code, onPhone: WaqarMeaningChoice.onPhone(store.installed))
    }

    /// Nil follows the app's language; `WaqarMeaningChoice.none` is «بدون ترجمة».
    func choose(_ id: String?) {
        pick.choose(id)
        keep()
        Task { await follow() }
    }

    /// Reads what is chosen now, if it is not the one already read. Safe to call often.
    func follow() async {
        let item = self.item
        let wanted = item.map { "\($0.id) \($0.version) \($0.sha256)" }
        guard wanted != shown else { return }
        shown = wanted
        guard let item else {
            current = nil
            return
        }
        var read: WaqarQuranMeanings?
        if let json = await store.json(WaqarEncRef(.meanings, item.id)) {
            let right = item.isRightToLeft
            read = await Task.detached(priority: .userInitiated) { try? WaqarQuranMeanings(data: json, isRightToLeft: right) }.value
        } else if item == WaqarEncBundled.english {
            read = await Task.detached(priority: .userInitiated) { WaqarQuranMeanings.load(.english) }.value
        }
        // Another choice was made while this one was read.
        guard shown == wanted else { return }
        current = read
        if read == nil {
            // Damaged since it was checked: the list says so, and the default takes its place.
            shown = nil
            store.drop(damaged: WaqarEncRef(.meanings, item.id))
        }
    }
}

/// D282: the Arabic tafsirs. Al-Muyassar is inside the app; the others, and a newer al-Muyassar, are downloaded. Each is
/// read once when it is first asked for, away from the main thread; the last two read stay in memory.
@MainActor
final class WaqarTafsirs: ObservableObject {
    static let shared = WaqarTafsirs()

    enum State {
        case ready(WaqarQuranMeanings)
        case reading
        /// Not on the phone: the card offers it.
        case missing
    }

    /// What was read of a key's file, and which version of it.
    private struct Read {
        let stamp: String
        let text: WaqarQuranMeanings?
    }

    @Published private var read: [WaqarTafsirKey: Read] = [:]
    private var order: [WaqarTafsirKey] = []
    private let store = WaqarEncStore.shared

    private init() {}

    nonisolated static func ref(_ key: WaqarTafsirKey) -> WaqarEncRef { WaqarEncRef(.tafsirs, key.rawValue) }

    /// What the key's file is now; it changes when another version comes or the file goes, and the card asks again.
    func stamp(_ key: WaqarTafsirKey) -> String {
        store.installed.item(Self.ref(key)).map { "\($0.version) \($0.sha256)" } ?? "app"
    }

    func state(_ key: WaqarTafsirKey) -> State {
        guard let known = read[key], known.stamp == stamp(key) else { return .reading }
        return known.text.map { State.ready($0) } ?? .missing
    }

    /// Reads the tafsir unless it is here.
    func load(_ key: WaqarTafsirKey) async {
        let stamp = self.stamp(key)
        guard read[key]?.stamp != stamp else { return }
        let ref = Self.ref(key)
        let isDownloaded = store.isOnPhone(ref)
        let json = isDownloaded ? await store.json(ref) : nil
        let text = await Task.detached(priority: .userInitiated) { () -> WaqarQuranMeanings? in
            isDownloaded ? json.flatMap { try? WaqarQuranMeanings(data: $0, isRightToLeft: true) } : WaqarQuranMeanings.load(key)
        }.value
        guard stamp == self.stamp(key) else { return }
        // Damaged since it was checked: letting it go changes the stamp, and the card asks again for what is left.
        if isDownloaded, text == nil { return store.drop(damaged: ref) }
        read[key] = Read(stamp: stamp, text: text)
        order.removeAll { $0 == key }
        order.append(key)
        while order.count > 2 { read[order.removeFirst()] = nil }
    }

    /// What the tafsir says of a verse, when its file has been read, and of which verses it says it.
    func tafsir(_ key: WaqarTafsirKey, surah: Int, ayah: Int) -> WaqarQuranMeanings.Explained? {
        guard case .ready(let text) = state(key) else { return nil }
        return text.explained(surah: surah, ayah: ayah)
    }
}

/// D282: the published meanings of the adhkar and of the names of Allah in the app's language, once they are on the
/// phone. Nothing in Arabic.
@MainActor
final class WaqarOwnLanguageTexts: ObservableObject {
    static let shared = WaqarOwnLanguageTexts()
    /// «إظهار المعنى» under the adhkar.
    static let showsKey = "waqar.adhkar.showMeaning"

    @Published private(set) var adhkar: WaqarDhikrMeanings?
    @Published private(set) var names: WaqarNameMeanings?

    private let store = WaqarEncStore.shared
    private var shown: [WaqarEncKind: String] = [:]
    private var watch: AnyCancellable?

    private init() {
        watch = store.$installed.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] _ in
            MainActor.assumeIsolated { self?.changed() }
        }
    }

    private func changed() { Task { await follow() } }

    func item(_ kind: WaqarEncKind) -> WaqarEncItem? {
        WaqarMeaningChoice.own(kind, language: WaqarWords.language.code, in: store.installed.items(kind))
    }

    /// Reads what the language on screen has now. Safe to call often.
    func follow() async {
        await read(.adhkar)
        await read(.names)
    }

    /// Marked as read only once it has been, so that what failed or was interrupted is read the next time.
    private func read(_ kind: WaqarEncKind) async {
        let item = self.item(kind)
        let stamp = item.map { Self.stamp($0) }
        guard stamp != shown[kind] else { return }
        // Another language's text never stays while its own is read.
        shown[kind] = nil
        if kind == .adhkar { adhkar = nil } else { names = nil }
        guard let item else { return }
        let ref = WaqarEncRef(kind, item.id)
        let json = await store.json(ref)
        let isAdhkar = kind == .adhkar
        let texts = await Task.detached(priority: .userInitiated) { () -> (adhkar: WaqarDhikrMeanings?, names: WaqarNameMeanings?) in
            guard let json else { return (nil, nil) }
            return isAdhkar ? (try? WaqarDhikrMeanings(data: json), nil) : (nil, try? WaqarNameMeanings(data: json))
        }.value
        // The language or the file changed meanwhile: whoever changed it reads again.
        guard self.item(kind).map({ Self.stamp($0) }) == stamp else { return }
        guard texts.adhkar != nil || texts.names != nil else { return store.drop(damaged: ref) }
        if isAdhkar { adhkar = texts.adhkar } else { names = texts.names }
        shown[kind] = stamp
    }

    private static func stamp(_ item: WaqarEncItem) -> String { "\(item.id) \(item.version) \(item.sha256)" }
}
