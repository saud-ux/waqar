import CoreText
import SwiftUI

/// Owner-chosen typeface for numbers (2026-11-02): «خط ثمانية» (thmanyah Sans, font.thmanyah.com).
///
/// Its license allows embedding in a mobile app but forbids uploading or hosting the font files, so
/// they are never committed (App/Resources/Fonts/ is git-ignored). A release build that has them adds
/// them to the bundle; without them — Debug, tests, CI — every call returns the system fallback, so
/// the app looks exactly as before. PostScript names are read from the files, never hard-coded.
enum WaqarBrandFont {
    private static let byWeight: [String: String] = registerBundledFonts()

    /// The brand face at `size`, scaled with Dynamic Type like `style`; `fallback` when not bundled.
    static func numbers(size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight, fallback: Font) -> Font {
        guard let name = postScriptName(for: weight) else { return fallback }
        return .custom(name, size: size, relativeTo: style).monospacedDigit()
    }

    static var isAvailable: Bool { !byWeight.isEmpty }

    private static func postScriptName(for weight: Font.Weight) -> String? {
        let preferred: [String]
        switch weight {
        case .black, .heavy, .bold, .semibold: preferred = ["bold", "medium", "regular"]
        case .medium: preferred = ["medium", "regular", "bold"]
        default: preferred = ["regular", "medium", "bold"]
        }
        return preferred.lazy.compactMap { byWeight[$0] }.first
    }

    /// Registers the bundled thmanyah Sans Regular, Medium and Bold files for this process and maps
    /// "regular", "medium" and "bold" to their PostScript names. Other files are left alone.
    private static func registerBundledFonts() -> [String: String] {
        var result: [String: String] = [:]
        let urls = ["otf", "ttf"].flatMap { Bundle.main.urls(forResourcesWithExtension: $0, subdirectory: nil) ?? [] }
        for url in urls {
            guard let provider = CGDataProvider(url: url as CFURL),
                  let font = CGFont(provider),
                  let name = font.postScriptName as String?,
                  let weight = weightKey(forPostScriptName: name),
                  result[weight] == nil else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            result[weight] = name
        }
        return result
    }

    /// "regular", "medium" or "bold" for a thmanyah Sans PostScript name such as "thmanyahsans-Bold";
    /// nil for other families and for the weights Home does not use (Light, Black, SemiBold…), so an
    /// extra weight in the bundle can never stand in for Regular.
    /// Mirrored by scripts/thmanyah_numbers_preview.py (keep both in step).
    static func weightKey(forPostScriptName name: String) -> String? {
        let lower = name.lowercased()
        guard lower.contains("thmanyah"), let sans = lower.range(of: "sans", options: .backwards) else { return nil }
        let style = lower[sans.upperBound...].filter { !"-_ ".contains($0) }
        switch style {
        case "", "regular", "book": return "regular"
        case "medium": return "medium"
        case "bold": return "bold"
        default: return nil
        }
    }
}
