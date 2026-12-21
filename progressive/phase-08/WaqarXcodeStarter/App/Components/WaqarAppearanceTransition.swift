import UIKit

/// D231 (owner, 2026-12-21, «تلاشي هادئ», replaces D174 «عمق»): changing «المظهر» lays a picture of the
/// app as it was over everything, applies the new look underneath it, then simply fades the picture
/// away (about 0.38 s, eased). Nothing moves or scales, so the two looks cross softly.
@MainActor
enum WaqarAppearanceTransition {
    /// Applies `change` with the fade when the visible look really changes; otherwise
    /// (the same look, Reduce Motion, no window) applies it directly.
    static func change(from old: String, to new: String, apply: () -> Void) {
        guard let window = keyWindow, !UIAccessibility.isReduceMotionEnabled,
              look(old, in: window) != look(new, in: window),
              let picture = window.snapshotView(afterScreenUpdates: false) else {
            apply()
            return
        }
        picture.frame = window.bounds
        picture.isUserInteractionEnabled = false
        window.addSubview(picture)
        apply()
        // The new look is drawn on the next pass; the motion starts only after that, so drawing it
        // never eats its first frames. Until then the picture
        // simply covers the screen, unchanged.
        DispatchQueue.main.async {
            window.layoutIfNeeded()
            fade(picture)
        }
    }

    private static func fade(_ picture: UIView) {
        UIView.animate(withDuration: 0.38, delay: 0, options: [.curveEaseInOut, .allowUserInteraction]) {
            picture.alpha = 0
        } completion: { _ in
            picture.removeFromSuperview()
        }
    }

    private static var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
    }

    /// The palette a choice shows on this device: «تلقائي» follows the device's own setting.
    private static func look(_ raw: String, in window: UIWindow) -> WaqarAppearance {
        let choice = WaqarAppearance(rawValue: raw) ?? .system
        guard choice == .system else { return choice }
        let deviceDark = (window.windowScene?.screen.traitCollection.userInterfaceStyle ?? .light) == .dark
        return deviceDark ? .dark : .light
    }
}
