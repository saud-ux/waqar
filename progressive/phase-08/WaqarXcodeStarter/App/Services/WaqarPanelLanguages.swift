import Combine
import Foundation
import WaqarWords

/// D243: keeps the panel's language files on the phone (in the App Group, for the widgets too): downloads the new
/// ones, drops the ones no longer listed, and tells the app when the choices or the words changed.
@MainActor
final class WaqarPanelLanguages: ObservableObject {
    static let shared = WaqarPanelLanguages()

    /// Moves on whenever a language file arrives or goes; the app redraws its words then.
    @Published private(set) var version = 0
    private var working: Set<String> = []

    /// Follows the panel's list now. Safe to call often: only what changed is downloaded.
    func sync() {
        let wanted = WaqarPanelLanguageList.decode(WaqarPanelContent.json(WaqarPanelContent.raw("languages")))
        let kept = WaqarLanguageStore.downloaded
        // Gone from the list: forget them and their files.
        var still = kept.filter { old in wanted.contains { $0.code == old.code } }
        for old in kept where !still.contains(old) {
            try? FileManager.default.removeItem(at: WaqarLanguageStore.downloadedFile(old.code))
        }
        // The same file: the new name and direction at once.
        still = still.map { old in
            guard let now = wanted.first(where: { $0.code == old.code }), now.file == old.file else { return old }
            return WaqarLanguageStore.Downloaded(code: now.code, name: now.name, rtl: now.rtl, file: now.file)
        }
        let order = wanted.map(\.code)
        still.sort { (order.firstIndex(of: $0.code) ?? 0) < (order.firstIndex(of: $1.code) ?? 0) }
        if still != kept { save(still, reloadCurrent: false) }
        for entry in wanted where !working.contains(entry.code) {
            let have = still.first { $0.code == entry.code }
            if have?.file != entry.file || !FileManager.default.fileExists(atPath: WaqarLanguageStore.downloadedFile(entry.code).path) {
                download(entry)
            }
        }
    }

    private func save(_ list: [WaqarLanguageStore.Downloaded], reloadCurrent: Bool) {
        WaqarLanguageStore.downloaded = list
        WaqarLanguageStore.registerDownloaded()
        WaqarLanguages.shared.downloadedChanged(reloadCurrent: reloadCurrent)
        version += 1
    }

    private func download(_ entry: WaqarPanelLanguageList.Entry) {
        guard let url = WaqarPanelContent.fileURL(entry.file) else { return }
        working.insert(entry.code)
        Task {
            defer { working.remove(entry.code) }
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
            request.setValue(WaqarFeedbackService.publishableKey, forHTTPHeaderField: "apikey")
            guard let reply = try? await URLSession.shared.data(for: request),
                  (reply.1 as? HTTPURLResponse)?.statusCode == 200, reply.0.count <= WaqarPanelLanguageList.maxBytes,
                  let table = WaqarWords.table(fromFile: reply.0), !table.isEmpty else { return }
            // The list may have changed while the file was on its way.
            let wanted = WaqarPanelLanguageList.decode(WaqarPanelContent.json(WaqarPanelContent.raw("languages")))
            guard let now = wanted.first(where: { $0.code == entry.code }), now.file == entry.file else { return }
            try? FileManager.default.createDirectory(at: WaqarLanguageStore.downloadedFolder, withIntermediateDirectories: true)
            guard (try? reply.0.write(to: WaqarLanguageStore.downloadedFile(entry.code), options: .atomic)) != nil else { return }
            var list = WaqarLanguageStore.downloaded.filter { $0.code != entry.code }
            list.append(WaqarLanguageStore.Downloaded(code: now.code, name: now.name, rtl: now.rtl, file: now.file))
            let order = wanted.map(\.code)
            list.sort { (order.firstIndex(of: $0.code) ?? 0) < (order.firstIndex(of: $1.code) ?? 0) }
            save(list, reloadCurrent: true)
        }
    }
}
