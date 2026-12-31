import Foundation
import WidgetKit
import WaqarPresentationCore

/// D293: writes the coming days' hadiths for the «حديث اليوم» widget (`WaqarHadithWidgetContent`). Called when the app opens and
/// when the panel's answer changes.
@MainActor
enum WaqarHadithWidgetPublisher {
    /// Two weeks, as the names: someone who does not open the app for longer sees the verse of the day until they do.
    static let days = 14

    static func publish(now: Date = Date()) {
        let zone = TimeZone.current
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let content = WaqarHadiths.shared.shown.map { list in
            WaqarHadithWidgetContent(days: (0..<days).compactMap { calendar.date(byAdding: .day, value: $0, to: now) }.map {
                .init(day: WaqarNameWidgetContent.key($0, timeZone: zone), text: list.ofDay($0, timeZone: zone).quote)
            })
        }
        if WaqarHadithWidgetContent.save(content, to: UserDefaults(suiteName: WaqarWidgetStorage.appGroup)) {
            WidgetCenter.shared.reloadTimelines(ofKind: WaqarHadithWidgetContent.kind)
        }
    }
}
