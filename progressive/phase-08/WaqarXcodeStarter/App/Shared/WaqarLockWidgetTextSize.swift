import CoreGraphics
import Foundation
import WaqarWords

/// D206 (owner, 2026-12-08, «اعتمد 1»): the user picks how large the text of Waqar's Lock Screen
/// widgets is, once, for all of them, on «المزيد» under «المظهر». «كبير» is the D199 size, the
/// largest the Lock Screen families allow, and stays the default so nobody's widgets change.
/// Saved in the App Group so the widget extension reads the same choice. Kept free of SwiftUI so
/// the factors are tested on their own; compiled in the app, the widget extension and the tests.
enum WaqarLockWidgetTextSize: String, CaseIterable, Identifiable {
    case small
    case medium
    case large

    static let storageKey = "waqar.lockWidget.textSize.v1"
    static let standard: WaqarLockWidgetTextSize = .large

    var id: String { rawValue }

    var title: String {
        switch self {
        case .small: return tr("صغير")
        case .medium: return tr("متوسط")
        case .large: return tr("كبير")
        }
    }

    /// The factor every Lock Screen widget's text size is multiplied by.
    var scale: CGFloat {
        switch self {
        case .small: return 0.76
        case .medium: return 0.88
        case .large: return 1
        }
    }

    /// The saved choice; nothing saved, or a value this version does not know, reads as «كبير».
    static func current(in defaults: UserDefaults?) -> WaqarLockWidgetTextSize {
        defaults?.string(forKey: storageKey).flatMap(WaqarLockWidgetTextSize.init(rawValue:)) ?? standard
    }
}
