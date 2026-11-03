import SwiftUI
import UIKit
import WaqarPresentationCore

/// Owner-chosen screen transition (D20, 2026-11-03, option «كشف دائري»): the new screen appears
/// through a circle that grows from the point the user touched, over the screen they left.
///
/// It works with the native tab bar (kept for VoiceOver and the UI tests): a snapshot of the window
/// is laid over everything, the change is made underneath, and a growing hole in the snapshot's mask
/// reveals the new screen. Nothing is drawn when Reduce Motion is on.
@MainActor
enum WaqarReveal {
    /// 520 ms, slow in and out, matching the approved demo.
    static let duration: CFTimeInterval = 0.52
    private static let timing = CAMediaTimingFunction(controlPoints: 0.65, 0, 0.35, 1)

    /// Where the next tab change starts, set by a shortcut just before it changes the tab
    /// (window coordinates). Used once; a tab-bar tap starts from its tab item instead.
    static var pendingOrigin: CGPoint?

    /// Runs `change` (a tab switch or a push) under a circular reveal from `origin` (window points).
    static func perform(from origin: CGPoint?, _ change: () -> Void) {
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
        grow.duration = duration
        grow.timingFunction = timing
        CATransaction.begin()
        CATransaction.setCompletionBlock { snapshot.removeFromSuperview() }
        mask.add(grow, forKey: "reveal")
        CATransaction.commit()
    }

    /// The tab bar binding: every change of tab — from the bar or from a shortcut — goes through the
    /// reveal. Deep links set `router.tab` directly and switch without it.
    static func tabSelection(_ router: WaqarRouter) -> Binding<WaqarTab> {
        Binding(
            get: { router.tab },
            set: { newValue in
                guard newValue != router.tab else { return }
                let origin = pendingOrigin ?? tabItemCenter(newValue)
                pendingOrigin = nil
                perform(from: origin) { router.tab = newValue }
            })
    }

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
/// the reveal from the control that was touched.
final class WaqarFrameBox {
    private var frames: [String: CGRect] = [:]
    func set(_ id: String, _ frame: CGRect) { frames[id] = frame }
    func center(_ id: String) -> CGPoint? { frames[id].map { CGPoint(x: $0.midX, y: $0.midY) } }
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
