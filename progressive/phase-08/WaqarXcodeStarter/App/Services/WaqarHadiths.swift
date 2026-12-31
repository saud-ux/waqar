import SwiftUI
import WaqarPresentationCore

/// «حديث اليوم» as shown now (D289): the bundled list, and the panel's row `hadith_of_the_day` for whether it shows.
@MainActor
final class WaqarHadiths: ObservableObject {
    static let shared = WaqarHadiths()

    @Published private(set) var visible: Bool?
    @Published private(set) var onHome = true
    private let bundled: WaqarDailyHadith?

    private init() {
        bundled = Bundle.main.url(forResource: WaqarDailyHadith.fileName, withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }.flatMap { try? WaqarDailyHadith(data: $0) }
        follow(WaqarPanel.shared.config)
    }

    /// Nil while it must stay hidden: a build from the App Store shows it when the owner says so on the panel, or, with
    /// nothing said there, after the list's review (`reviewed`). Debug and TestFlight builds always show it.
    var shown: WaqarDailyHadith? {
        guard let bundled else { return nil }
        return !WaqarShareTemplates.isAppStoreBuild || (visible ?? bundled.reviewed) ? bundled : nil
    }

    func follow(_ config: WaqarAppConfig) {
        let fields = config.value(WaqarDailyHadith.panelKey) as? [String: Any] ?? [:]
        let visible = WaqarPanelJSON.flag(fields["visible"])
        let onHome = WaqarPanelJSON.flag(fields["home"]) ?? true
        if visible != self.visible { self.visible = visible }
        if onHome != self.onHome { self.onHome = onHome }
    }
}
