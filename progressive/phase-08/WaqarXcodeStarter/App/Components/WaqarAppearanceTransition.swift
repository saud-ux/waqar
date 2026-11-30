import UIKit

/// D174 (owner, 2026-11-30, «عمق»): changing «المظهر» no longer flips every colour at once. A picture
/// of the app as it was is laid over everything; the new look is applied underneath it (for
/// «زيتوني» that includes the fresh view tree of D129, hidden under the picture); then the picture
/// steps back and fades out early while the app, already in its new colours, settles from a little
/// closer. The two looks never show together as a double image.
@MainActor
enum WaqarAppearanceTransition {
    /// Applies `change` with the depth animation when the visible look really changes; otherwise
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
        // The new look (and, for «زيتوني», the fresh view tree) is built on the next pass; the motion
        // starts only after that, so the rebuild never eats its first frames. Until then the picture
        // simply covers the screen, unchanged.
        DispatchQueue.main.async {
            window.layoutIfNeeded()
            animate(picture, over: window.rootViewController?.view)
        }
    }

    private static func animate(_ picture: UIView, over app: UIView?) {
        // The app underneath, in its new colours, starts a touch closer and settles in place.
        app?.transform = CGAffineTransform(scaleX: 1.04, y: 1.04)
        UIView.animate(withDuration: 0.56, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            app?.transform = .identity
        }
        // The old look steps back and is nearly gone by 40% of the way.
        UIView.animateKeyframes(withDuration: 0.42, delay: 0, options: [.calculationModeCubic]) {
            UIView.addKeyframe(withRelativeStartTime: 0, relativeDuration: 0.4) {
                picture.alpha = 0.12
                picture.transform = CGAffineTransform(scaleX: 0.955, y: 0.955)
            }
            UIView.addKeyframe(withRelativeStartTime: 0.4, relativeDuration: 0.6) {
                picture.alpha = 0
                picture.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
            }
        } completion: { _ in
            picture.removeFromSuperview()
            app?.transform = .identity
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
