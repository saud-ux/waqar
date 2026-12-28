import CoreGraphics
import Foundation
import os
import WaqarPresentationCore

/// D267: the panel's rows `look`, `numbers`, `lists` and `defaults` as the app uses them, from any thread. At start they
/// are the last good answer kept on the phone, so the first page is already drawn with them.
enum WaqarLook {
    private struct Kept: Sendable {
        var look = WaqarPanelLook()
        var numbers: [WaqarPanelNumber: Double] = [:]
        var lists: Data?

        init(_ config: WaqarAppConfig?) {
            guard let config else { return }
            look = WaqarPanelLook(json: config.value(WaqarPanelLook.key))
            let values = config.value(WaqarPanelNumber.key)
            numbers = Dictionary(uniqueKeysWithValues: WaqarPanelNumber.allCases.map { ($0, $0.value(in: values)) })
            lists = config.raw[WaqarPanelLists.key]
        }
    }

    private static let state = OSAllocatedUnfairLock(initialState: Kept(WaqarRemoteConfig.kept()))

    static var shown: WaqarPanelLook { state.withLock { $0.look } }

    /// Takes a new answer of the panel; true when a page would draw differently.
    static func follow(_ config: WaqarAppConfig) -> Bool {
        registerDefaults(config)
        let new = Kept(config)
        return state.withLock { kept in
            let changed = kept.look != new.look || kept.lists != new.lists || kept.numbers != new.numbers
            kept = new
            return changed
        }
    }

    static func shows(_ part: WaqarPanelLook.Part) -> Bool { shown.shows(part) }
    static func number(_ number: WaqarPanelNumber) -> Double { state.withLock { $0.numbers[number] } ?? number.own }

    /// One of the app's rounded corners.
    static func corner(_ own: CGFloat) -> CGFloat { own * shown.corners }

    /// A fixed text or icon size on `page`. The panel's `size` of a page is only its words and icons on the iPhone; Android
    /// can also draw its spaces and cards larger.
    static func text(_ own: CGFloat, _ page: WaqarPanelLook.Page) -> CGFloat { own * factor(page) }
    static func factor(_ page: WaqarPanelLook.Page) -> CGFloat {
        let look = shown
        return look.text(page) * look.size(page)
    }

    // MARK: - Lists

    private static var lists: Any? {
        state.withLock { $0.lists }.flatMap { try? JSONSerialization.jsonObject(with: $0, options: [.fragmentsAllowed]) }
    }
    static func ids(_ list: WaqarPanelLists.Adhkar, own: [String]) -> [String] { WaqarPanelLists.ids(list, own: own, in: lists) }
    static func arranged<T>(_ order: WaqarPanelLists.Order, _ items: [T], id: (T) -> String) -> [T] {
        WaqarPanelLists.arranged(order, items, in: lists, id: id)
    }

    // MARK: - First choices

    /// What `@AppStorage` and `UserDefaults` answer while the person has not chosen. Call it before anything reads one. The
    /// panel's change shows from the next opening.
    static func registerDefaults(_ config: WaqarAppConfig? = WaqarRemoteConfig.kept()) {
        let values = WaqarPanelDefaults.registration(config?.value(WaqarPanelDefaults.key))
        // The whole domain, so a default taken off the panel goes away; nothing else in the app registers any.
        UserDefaults.standard.setVolatileDomain(values, forName: UserDefaults.registrationDomain)
    }
}
