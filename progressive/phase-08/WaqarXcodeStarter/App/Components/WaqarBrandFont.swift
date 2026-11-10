import CoreText
import SwiftUI

/// Owner-chosen typeface for Home numbers (D19, 2026-11-03): Noto Kufi Arabic Regular, Medium and
/// Bold, bundled in App/Resources/NotoKufiArabic/ under the SIL Open Font License 1.1 (notice in
/// NOTO_KUFI_ARABIC_OFL.txt, shown in «المصادر والتراخيص»). It replaces «خط ثمانية» (D15), whose
/// files could not be added to the build. If the files are ever missing, every call returns the
/// system fallback. PostScript names are read from the files, never hard-coded.
enum WaqarBrandFont {
    private static let byWeight: [String: String] = registerBundledFonts(family: "notokufiarabic")
    /// Rubik Medium and Bold (SIL OFL 1.1, App/Resources/Rubik/), the owner's choice for the Home
    /// clock and times with Western digits (2026-11-10).
    private static let rubikByWeight: [String: String] = registerBundledFonts(family: "rubik")

    /// The Home time face (Rubik) at `size`, scaled with Dynamic Type like `style`; `fallback` when
    /// the files are not bundled. Only Medium and Bold ship: lighter weights use Medium.
    static func time(size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight, fallback: Font) -> Font {
        let preferred: [String]
        switch weight {
        case .black, .heavy, .bold: preferred = ["bold", "medium"]
        default: preferred = ["medium", "bold"]
        }
        guard let name = preferred.lazy.compactMap({ rubikByWeight[$0] }).first else { return fallback }
        return .custom(name, size: size, relativeTo: style).monospacedDigit()
    }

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

    /// Registers the bundled Regular, Medium and Bold files of `family` (a lowercase PostScript-name
    /// prefix) for this process and maps "regular", "medium" and "bold" to their PostScript names.
    /// Other files (the Quran font, the other brand family) are left alone.
    private static func registerBundledFonts(family: String) -> [String: String] {
        var result: [String: String] = [:]
        let urls = ["otf", "ttf"].flatMap { Bundle.main.urls(forResourcesWithExtension: $0, subdirectory: nil) ?? [] }
        for url in urls {
            guard let provider = CGDataProvider(url: url as CFURL),
                  let font = CGFont(provider),
                  let name = font.postScriptName as String?,
                  let weight = weightKey(forPostScriptName: name, family: family),
                  result[weight] == nil else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            result[weight] = name
        }
        return result
    }

    /// "regular", "medium" or "bold" for a Noto Kufi Arabic PostScript name such as
    /// "NotoKufiArabic-Bold"; nil for other families and for weights Home does not use, so an extra
    /// weight in the bundle can never stand in for Regular.
    static func weightKey(forPostScriptName name: String, family: String = "notokufiarabic") -> String? {
        let lower = name.lowercased()
        guard lower.hasPrefix(family) else { return nil }
        let style = lower.dropFirst(family.count).filter { !"-_ ".contains($0) }
        switch style {
        case "", "regular": return "regular"
        case "medium": return "medium"
        case "bold": return "bold"
        default: return nil
        }
    }
}
