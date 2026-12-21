import SwiftUI
import UIKit
import XCTest

/// «زيتوني» reaches a page that is already open: the same view, never rebuilt, is drawn in the olive
/// colours after the choice and in the charcoal ones after going back. The colours are read from pixels,
/// because nothing else shows that they were asked again.
@MainActor
final class OliveAppearanceTests: XCTestCase {
    private final class Choice: ObservableObject { @Published var olive = false }

    /// A fill, a shape and a Canvas: the three ways the app draws its page colour (0x121110 / 0x1C2620).
    private struct Page: View {
        static let page = Color(light: 0xF5F0E8, dark: 0x121110)
        @ObservedObject var choice: Choice
        let appeared: () -> Void
        var body: some View {
            Bands(appeared: appeared)
                .environment(\.waqarOlive, choice.olive)
                .environment(\.colorScheme, .dark)
        }
        /// Takes nothing from the choice, like the app's pages, so only its colours can change.
        struct Bands: View {
            let appeared: () -> Void
            var body: some View {
                VStack(spacing: 0) {
                    Page.page
                    Rectangle().fill(Page.page)
                    Canvas { context, size in
                        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Page.page))
                    }
                }
                .ignoresSafeArea()
                .onAppear(perform: appeared)
            }
        }
    }

    func testTheOpenPageChangesColourWithoutBeingRebuilt() throws {
        let choice = Choice()
        var appearances = 0
        WaqarAppearance.willChoose("dark")
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 90, height: 90)
        window.overrideUserInterfaceStyle = .dark
        window.rootViewController = UIHostingController(rootView: Page(choice: choice) { appearances += 1 })
        window.makeKeyAndVisible()
        defer {
            window.isHidden = true
            WaqarAppearance.willChoose(WaqarAppearance.system.rawValue)
        }

        XCTAssertEqual(try colours(of: window), [0x121110, 0x121110, 0x121110], "charcoal first")
        WaqarAppearance.willChoose("olive")
        choice.olive = true
        XCTAssertEqual(try colours(of: window), [0x1C2620, 0x1C2620, 0x1C2620], "olive: fill, shape, Canvas")
        WaqarAppearance.willChoose("dark")
        choice.olive = false
        XCTAssertEqual(try colours(of: window), [0x121110, 0x121110, 0x121110], "and back")
        XCTAssertEqual(appearances, 1, "the page was never rebuilt")
    }

    func testEveryCharcoalToneHasAnOliveOne() {
        XCTAssertEqual(WaqarOlive.night(for: 0x121110), 0x1C2620)
        XCTAssertEqual(WaqarOlive.night(for: 0xD9B56E), 0xD9B56E, "gold stays")
    }

    /// The middle of each of the three bands, as 0xRRGGBB.
    private func colours(of window: UIWindow) throws -> [UInt32] {
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        window.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        let picture = try XCTUnwrap(image.cgImage)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        var bytes = [UInt8](repeating: 0, count: 90 * 90 * 4)
        let context = try XCTUnwrap(CGContext(data: &bytes, width: 90, height: 90, bitsPerComponent: 8, bytesPerRow: 360,
                                              space: space,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(picture, in: CGRect(x: 0, y: 0, width: 90, height: 90))
        return [15, 45, 75].map { y in
            let at = (y * 90 + 45) * 4
            return UInt32(bytes[at]) << 16 | UInt32(bytes[at + 1]) << 8 | UInt32(bytes[at + 2])
        }
    }
}
