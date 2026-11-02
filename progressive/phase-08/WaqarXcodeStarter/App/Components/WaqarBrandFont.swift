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

    /// Registers every bundled thmanyah Sans file for this process and maps "regular", "medium" and
    /// "bold" to its PostScript name. Other families (Serif, Display) are ignored.
    private static func registerBundledFonts() -> [String: String] {
        var result: [String: String] = [:]
        let urls = ["otf", "ttf"].flatMap { Bundle.main.urls(forResourcesWithExtension: $0, subdirectory: nil) ?? [] }
        for url in urls {
            guard let provider = CGDataProvider(url: url as CFURL),
                  let font = CGFont(provider),
                  let name = font.postScriptName as String? else { continue }
            let lower = name.lowercased()
            guard lower.contains("thmanyah"), lower.contains("sans") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            let weight = lower.contains("bold") && !lower.contains("semi") ? "bold"
                : lower.contains("medium") ? "medium"
                : (lower.contains("regular") || lower.contains("book") || !lower.contains("light")) ? "regular"
                : nil
            if let weight, result[weight] == nil { result[weight] = name }
        }
        return result
    }
}
