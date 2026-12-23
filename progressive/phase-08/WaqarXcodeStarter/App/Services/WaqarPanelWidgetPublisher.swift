import Foundation
import ImageIO
import UniformTypeIdentifiers
import WidgetKit
import WaqarPresentationCore

/// D243: hands the «من وقار» widget what the control panel's `panel_widget` says, through the shared App Group
/// (the widget cannot download). The picture is fetched once, made small and kept in the shared container;
/// until it is there the widget draws the words alone.
@MainActor
enum WaqarPanelWidgetPublisher {
    /// The panel path of the picture now in the shared container.
    private static let pictureKey = "waqar.panel.widget.picture"
    /// Widgets have little memory: the picture is kept at most this many pixels on its long side.
    private static let pictureSide = 800
    private static var generation = 0

    /// `attempt` counts the tries for a picture that did not come; it is asked again a minute later, three times.
    static func publish(_ content: WaqarPanelWidgetContent?, attempt: Int = 1) async {
        generation += 1
        let mine = generation
        let group = UserDefaults(suiteName: WaqarWidgetStorage.appGroup)
        var shown = content
        if let path = content?.image, let file = WaqarPanelWidgetContent.imageFile,
           group?.string(forKey: pictureKey) != path || !FileManager.default.fileExists(atPath: file.path) {
            shown?.image = nil
            write(shown, to: group)
            guard let data = await WaqarPanelFiles.download(path, maxBytes: WaqarPanelFiles.imageBytes, check: WaqarPanelFiles.isImage),
                  let small = shrink(data) else {
                guard mine == generation, attempt < 3 else { return }
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                if mine == generation { await publish(content, attempt: attempt + 1) }
                return
            }
            guard mine == generation else { return }
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            guard (try? small.write(to: file, options: .atomic)) != nil else { return }
            group?.set(path, forKey: pictureKey)
            shown = content
        }
        write(shown, to: group)
    }

    private static func write(_ content: WaqarPanelWidgetContent?, to group: UserDefaults?) {
        if WaqarPanelWidgetContent.save(content, to: group) {
            WidgetCenter.shared.reloadTimelines(ofKind: WaqarPanelWidgetContent.kind)
        }
    }

    /// A JPEG of at most `pictureSide` pixels, turned upright.
    private static func shrink(_ data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: pictureSide]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }
}
