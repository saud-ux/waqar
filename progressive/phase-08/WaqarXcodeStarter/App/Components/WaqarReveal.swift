import SwiftUI
import UIKit
import WaqarPresentationCore

/// Owner-chosen screen transitions:
/// - **Tab bar → «تلاشي هادئ» (D205, 2026-12-08; replaced D20's circular reveal):** the new tab fades in
///   over the one left behind, with no movement (300 ms, ease-out).
/// - **Home shortcuts → «طيران الأيقونة» (D20, 2026-11-03):** the shortcut's icon flies and grows to the title corner of
///   the new screen while the old screen fades away (620 ms, slowed down at the owner's request).
///   Home cards and buttons without an icon use the same fade alone.
///
/// Both work with the native tab bar (kept for VoiceOver and the UI tests): a snapshot of the window
/// is laid over everything, the change is made underneath, and the snapshot is animated away. Touches
/// pass through to the new screen. Deep links switch without a transition, and nothing is drawn when
/// Reduce Motion is on.
@MainActor
enum WaqarReveal {
    /// The icon a Home shortcut flies: its frame in window points and its SF Symbol.
    struct FlyingIcon {
        let frame: CGRect
        let symbol: String
    }

    private enum Style {
        case fade
        case fly(FlyingIcon?)
    }

    /// Set by Home just before it changes the tab, so that change uses icon flight instead of the
    /// tab bar's fade. Used once.
    private static var pendingStyle: Style?

    /// Home: the next tab change is a shortcut tap (`icon` nil for a card or button without one).
    static func prepareFlight(_ icon: FlyingIcon?) { pendingStyle = .fly(icon) }

    /// The tab bar binding: a tab-bar tap fades to the new tab; a Home shortcut flies its icon.
    /// Deep links set `router.tab` directly and switch without a transition.
    static func tabSelection(_ router: WaqarRouter) -> Binding<WaqarTab> {
        Binding(
            get: { router.tab },
            set: { newValue in
                guard newValue != router.tab else {
                    // Tapping the open tab again returns it to its first screen.
                    if newValue == .home { router.homeReselected += 1 }
                    return
                }
                let style = pendingStyle ?? .fade
                pendingStyle = nil
                run(style) {
                    router.tab = newValue
                    if newValue == .quran { router.showQuranTabHome() }
                }
            })
    }

    /// Icon flight for a change that is not a tab switch (opening Qibla from Home).
    static func fly(_ icon: FlyingIcon?, _ change: () -> Void) { run(.fly(icon), change) }

    // MARK: - Animation

    private static func run(_ style: Style, _ change: () -> Void) {
        guard !UIAccessibility.isReduceMotionEnabled,
              let window = keyWindow,
              let snapshot = window.snapshotView(afterScreenUpdates: false) else {
            change()
            return
        }
        snapshot.frame = window.bounds
        // Touches pass through to the new screen underneath, so a quick next tap is never lost.
        snapshot.isUserInteractionEnabled = false
        snapshot.accessibilityElementsHidden = true
        window.addSubview(snapshot)
        change()
        switch style {
        case .fade: fade(snapshot)
        case .fly(let icon): fly(snapshot, in: window, icon: icon)
        }
    }

    /// D205: the old tab's snapshot fades away over the new one, which stays still: the new screen
    /// appears to fade in, 300 ms, ease-out.
    private static func fade(_ snapshot: UIView) {
        let animator = UIViewPropertyAnimator(duration: 0.30, curve: .easeOut) { snapshot.alpha = 0 }
        animator.addCompletion { _ in snapshot.removeFromSuperview() }
        animator.startAnimation()
    }

    /// iOS-style deceleration used for the flight.
    private static let flightTiming = UICubicTimingParameters(controlPoint1: CGPoint(x: 0.32, y: 0.72),
                                                              controlPoint2: CGPoint(x: 0, y: 1))

    private static func fly(_ snapshot: UIView, in window: UIWindow, icon: FlyingIcon?) {
        // The old screen fades away and uncovers the new one: 280 ms after a 110 ms beat.
        let fade = UIViewPropertyAnimator(duration: 0.28, curve: .easeOut) { snapshot.alpha = 0 }
        fade.addCompletion { _ in snapshot.removeFromSuperview() }
        fade.startAnimation(afterDelay: 0.11)

        guard let icon else { return }
        let tile = UIView(frame: icon.frame)
        tile.backgroundColor = UIColor(WaqarHorizonPalette.soft)
        tile.layer.cornerRadius = 18
        tile.layer.cornerCurve = .continuous
        tile.isUserInteractionEnabled = false
        tile.accessibilityElementsHidden = true
        let glyph = UIImageView(image: UIImage(systemName: icon.symbol,
                                               withConfiguration: UIImage.SymbolConfiguration(textStyle: .title3)))
        glyph.tintColor = UIColor(WaqarHorizonPalette.accent)
        glyph.center = CGPoint(x: tile.bounds.midX, y: tile.bounds.midY)
        tile.addSubview(glyph)
        window.addSubview(tile)

        // Lands in the title corner of the new screen: top right in the RTL layout.
        let rightToLeft = window.effectiveUserInterfaceLayoutDirection == .rightToLeft
        let target = CGPoint(x: rightToLeft ? window.bounds.maxX - 52 : window.bounds.minX + 52,
                             y: window.safeAreaInsets.top + 48)
        let flight = UIViewPropertyAnimator(duration: 0.62, timingParameters: flightTiming)
        flight.addAnimations {
            tile.center = target
            tile.transform = CGAffineTransform(scaleX: 1.25, y: 1.25)
        }
        flight.addCompletion { _ in tile.removeFromSuperview() }
        flight.startAnimation()
        // Fades out over the last fifth of the flight, as it settles.
        let vanish = UIViewPropertyAnimator(duration: 0.14, curve: .easeIn) { tile.alpha = 0 }
        vanish.startAnimation(afterDelay: 0.48)
    }

    private static var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
    }
}

/// Remembers a view's frame in window coordinates without causing a re-render, so a tap can start
/// its transition from the control that was touched.
final class WaqarFrameBox {
    private var frames: [String: CGRect] = [:]
    func set(_ id: String, _ frame: CGRect) { frames[id] = frame }
    func frame(_ id: String) -> CGRect? { frames[id] }
}

extension View {
    /// Records this view's global frame under `id` in `box` (global = window points on iPhone).
    func waqarTrackFrame(_ id: String, in box: WaqarFrameBox) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { box.set(id, proxy.frame(in: .global)) }
                    .onChange(of: proxy.frame(in: .global)) { _, frame in box.set(id, frame) }
            }
        }
    }
}
