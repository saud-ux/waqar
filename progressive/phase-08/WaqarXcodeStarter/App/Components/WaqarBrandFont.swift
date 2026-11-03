import CoreText
import SwiftUI

/// Owner-chosen typeface for Home numbers (D19, 2026-11-03): Noto Kufi Arabic Regular, Medium and
/// Bold, bundled in App/Resources/NotoKufiArabic/ under the SIL Open Font License 1.1 (notice in
/// NOTO_KUFI_ARABIC_OFL.txt, shown in «المصادر والتراخيص»). It replaces «خط ثمانية» (D15), whose
/// files could not be added to the build. If the files are ever missing, every call returns the
/// system fallback. PostScript names are read from the files, never hard-coded.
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

    /// Registers the bundled Noto Kufi Arabic Regular, Medium and Bold files for this process and maps
    /// "regular", "medium" and "bold" to their PostScript names. Other files (the Quran font) are left alone.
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

    /// "regular", "medium" or "bold" for a Noto Kufi Arabic PostScript name such as
    /// "NotoKufiArabic-Bold"; nil for other families and for weights Home does not use, so an extra
    /// weight in the bundle can never stand in for Regular.
    static func weightKey(forPostScriptName name: String) -> String? {
        let lower = name.lowercased()
        guard lower.hasPrefix("notokufiarabic") else { return nil }
        let style = lower.dropFirst("notokufiarabic".count).filter { !"-_ ".contains($0) }
        switch style {
        case "", "regular": return "regular"
        case "medium": return "medium"
        case "bold": return "bold"
        default: return nil
        }
    }
}
