import CoreText
import SwiftUI
import UIKit
import WaqarWords

/// The typefaces a user can pick for duas and adhkar on a share card (owner, 2026-11-21, D102).
/// Ayat always keep the official mushaf font. The files are in App/Resources/ShareFonts/ from the
/// Google Fonts repository, each under the SIL Open Font License 1.1 (shown in «الحقوق والتراخيص»).
/// A missing file falls back to the system font.
enum WaqarShareFont: String, CaseIterable, Identifiable {
    case system, amiri, markazi, elMessiri, reemKufi, ibmPlex, readex, tajawal, arefRuqaa

    static let storageKey = "waqar.share.font"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return tr("خط الجوال")
        case .amiri: return tr("أميري")
        case .markazi: return tr("مركزي")
        case .elMessiri: return tr("المسيري")
        case .reemKufi: return tr("ريم كوفي")
        case .ibmPlex: return tr("بلكس")
        case .readex: return tr("ريدكس")
        case .tajawal: return tr("تجوال")
        case .arefRuqaa: return tr("عارف رقعة")
        }
    }

    /// File name (without .ttf) and PostScript name, read from the files with fontTools.
    private var file: (name: String, postScript: String)? {
        switch self {
        case .system: return nil
        case .amiri: return ("Amiri-Regular", "Amiri-Regular")
        case .markazi: return ("MarkaziText-Variable", "MarkaziText-Regular")
        case .elMessiri: return ("ElMessiri-Variable", "ElMessiri-Regular")
        case .reemKufi: return ("ReemKufi-Variable", "ReemKufi")
        case .ibmPlex: return ("IBMPlexSansArabic-Medium", "IBMPlexSansArabic-Medium")
        case .readex: return ("ReadexPro-Variable", "ReadexPro-Regular")
        case .tajawal: return ("Tajawal-Medium", "Tajawal-Medium")
        case .arefRuqaa: return ("ArefRuqaa-Bold", "ArefRuqaa-Bold")
        }
    }

    /// This typeface at a fixed `size`, so the card looks the same whatever the Dynamic Type setting.
    func font(size: CGFloat) -> Font {
        guard let file, Self.register(file.name, postScript: file.postScript) else {
            return .system(size: size, weight: .medium)
        }
        return .custom(file.postScript, fixedSize: size)
    }

    private static func register(_ fileName: String, postScript: String) -> Bool {
        if UIFont(name: postScript, size: 12) != nil { return true }
        guard let url = Bundle.main.url(forResource: fileName, withExtension: "ttf") else { return false }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return UIFont(name: postScript, size: 12) != nil
    }
}
