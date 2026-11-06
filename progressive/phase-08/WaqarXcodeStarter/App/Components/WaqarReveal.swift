import SwiftUI
import UIKit
import WaqarPresentationCore

/// Owner-chosen screen transitions (D20, 2026-11-03):
/// - **Tab bar → «كشف دائري»:** the new tab appears through a circle growing from the tapped tab item,
///   over the screen left behind (520 ms, cubic-bezier 0.65, 0, 0.35, 1).
/// - **Home shortcuts → «طيران الأيقونة»:** the shortcut's icon flies and grows to the title corner of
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
        case reveal(from: CGPoint?)
        case fly(FlyingIcon?)
    }

    /// Set by Home just before it changes the tab, so that change uses icon flight instead of the
    /// tab bar's reveal. Used once.
    private static var pendingStyle: Style?

    /// Home: the next tab change is a shortcut tap (`icon` nil for a card or button without one).
    static func prepareFlight(_ icon: FlyingIcon?) { pendingStyle = .fly(icon) }

    /// The approved Home (2026-11-06) renders its own floating tab bar.
    /// Use that *visible button's* centre, not the now-hidden native tab item's inferred centre.
    /// No change to the existing native tab animation on the other screens.
    static func prepareReveal(from origin: CGPoint?) { pendingStyle = .reveal(from: origin) }

    /// The tab bar binding: a tab-bar tap reveals from its tab item; a Home shortcut flies its icon.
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
                let style = pendingStyle ?? .reveal(from: tabItemCenter(newValue))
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
        case .reveal(let origin): reveal(snapshot, in: window, from: origin)
        case .fly(let icon): fly(snapshot, in: window, icon: icon)
        }
    }

    private static func reveal(_ snapshot: UIView, in window: UIWindow, from origin: CGPoint?) {
        let bounds = window.bounds
        let center = origin ?? CGPoint(x: bounds.midX, y: bounds.maxY - 40)
        let radius = [CGPoint(x: bounds.minX, y: bounds.minY), CGPoint(x: bounds.maxX, y: bounds.minY),
                      CGPoint(x: bounds.minX, y: bounds.maxY), CGPoint(x: bounds.maxX, y: bounds.maxY)]
            .map { hypot($0.x - center.x, $0.y - center.y) }.max()! + 8
        func holed(_ r: CGFloat) -> CGPath {
            let path = UIBezierPath(rect: bounds)
            path.append(UIBezierPath(arcCenter: center, radius: max(r, 0.5), startAngle: 0, endAngle: 2 * .pi, clockwise: true))
            return path.cgPath
        }
        let mask = CAShapeLayer()
        mask.fillRule = .evenOdd
        mask.path = holed(radius)
        snapshot.layer.mask = mask

        let grow = CABasicAnimation(keyPath: "path")
        grow.fromValue = holed(0)
        grow.toValue = holed(radius)
        grow.duration = 0.52
        grow.timingFunction = CAMediaTimingFunction(controlPoints: 0.65, 0, 0.35, 1)
        CATransaction.begin()
        CATransaction.setCompletionBlock { snapshot.removeFromSuperview() }
        mask.add(grow, forKey: "reveal")
        CATransaction.commit()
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

    // MARK: - Geometry

    /// Centre of a tab item in window points. iPhone tab items are equal-width; in the RTL layout the
    /// first tab is on the right.
    static func tabItemCenter(_ tab: WaqarTab) -> CGPoint? {
        guard let window = keyWindow, let index = WaqarTab.allCases.firstIndex(of: tab) else { return nil }
        let count = CGFloat(WaqarTab.allCases.count)
        let width = window.bounds.width / count
        let slot = window.effectiveUserInterfaceLayoutDirection == .rightToLeft ? count - 1 - CGFloat(index) : CGFloat(index)
        return CGPoint(x: width * (slot + 0.5), y: window.bounds.maxY - window.safeAreaInsets.bottom - 24)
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
