import Foundation
import UIKit
import WidgetKit
import WaqarPresentationCore
import WaqarQuranCore

/// D268: writes the coming days' names for the «اسم اليوم» widget (`WaqarNameWidgetContent`). Called when the app opens
/// and when the names change; the words go first, then each photo as it is made small.
@MainActor
enum WaqarNameWidgetPublisher {
    /// Two weeks: someone who does not open the app for longer sees the verse of the day until they do.
    static let days = 14
    /// Raise it when one of the app's own photos changes under the same name, so the small ones already made are made again
    /// (2: the green sky of «المتكبر» made night blue, D288).
    private static let photosRevision = 2
    private static var generation = 0

    static func publish(_ quran: WaqarQuranLibrary, now: Date = Date()) async {
        generation += 1
        let mine = generation
        let group = UserDefaults(suiteName: WaqarWidgetStorage.appGroup)
        guard let list = WaqarNames.shared.shown, let folder = WaqarNameWidgetContent.folder else {
            write(nil, to: group)
            if let folder = WaqarNameWidgetContent.folder { try? FileManager.default.removeItem(at: folder) }
            return
        }
        let zone = TimeZone.current
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let coming = (0..<days).compactMap { calendar.date(byAdding: .day, value: $0, to: now) }
            .map { ($0, list.ofDay($0, timeZone: zone)) }
        func file(_ name: WaqarNamesOfAllah.Name) -> String {
            (name.image ?? "\(name.photo)-r\(photosRevision)").replacingOccurrences(of: "/", with: "~")
        }
        typealias Shape = WaqarNameWidgetContent.Shape
        func has(_ name: WaqarNamesOfAllah.Name) -> Bool {
            Shape.allCases.allSatisfy { FileManager.default.fileExists(atPath: folder.appendingPathComponent($0.file(file(name))).path) }
        }
        func content() -> WaqarNameWidgetContent {
            WaqarNameWidgetContent(days: coming.map { date, name in
                let verse = name.verses.compactMap { quran.verse(WaqarVerseKey(surah: $0.surah, ayah: $0.ayah)) }
                    .min { $0.uthmaniText.count < $1.uthmaniText.count }
                return .init(day: WaqarNameWidgetContent.key(date, timeZone: zone), name: name.name, latin: WaqarNames.shared.latin(name), verse: verse?.uthmaniText,
                             place: verse.map { "\(quran.surahShortName($0.surah)) \($0.ayah)" },
                             tint: name.tintRGB, photo: has(name) ? file(name) : nil)
            }, size: WaqarNames.shared.panel.nameSize)
        }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        write(content(), to: group)
        for (_, name) in coming where !has(name) {
            guard let photo = await WaqarNames.photo(name) else { continue }
            guard mine == generation else { return }
            let base = file(name)
            await Task.detached(priority: .utility) {
                for shape in Shape.allCases {
                    try? cut(photo, to: shape.pixels).write(to: folder.appendingPathComponent(shape.file(base)), options: .atomic)
                }
            }.value
        }
        guard mine == generation else { return }
        write(content(), to: group)
        // The days gone by need theirs no more.
        let kept = Set(coming.flatMap { day in Shape.allCases.map { $0.file(file(day.1)) } })
        for old in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] where !kept.contains(old.lastPathComponent) {
            try? FileManager.default.removeItem(at: old)
        }
    }

    /// The middle of `photo` filling `size`.
    nonisolated private static func cut(_ photo: UIImage, to size: CGSize) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let scale = max(size.width / photo.size.width, size.height / photo.size.height)
        let drawn = CGSize(width: photo.size.width * scale, height: photo.size.height * scale)
        let frame = CGRect(x: (size.width - drawn.width) / 2, y: (size.height - drawn.height) / 2, width: drawn.width, height: drawn.height)
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.86) { _ in photo.draw(in: frame) }
    }

    private static func write(_ content: WaqarNameWidgetContent?, to group: UserDefaults?) {
        if WaqarNameWidgetContent.save(content, to: group) { WidgetCenter.shared.reloadTimelines(ofKind: WaqarNameWidgetContent.kind) }
    }
}
