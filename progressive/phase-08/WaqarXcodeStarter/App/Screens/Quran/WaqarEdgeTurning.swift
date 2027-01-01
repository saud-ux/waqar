import SwiftUI
import UIKit

/// Turns a page from outside the pages: a tap on an edge.
@MainActor
final class WaqarPager {
    fileprivate weak var coordinator: WaqarPageTurner.Coordinator?

    func turn(forward: Bool) { coordinator?.turn(forward: forward) }
}

/// The mushaf's pages side by side (D296): the system's own paging (`UIPageViewController`), so the page follows the
/// finger, a quick flick turns it, and the next pull is taken while a page is still settling. The next page is always
/// the one on the left, whatever the language.
struct WaqarPageTurner: UIViewControllerRepresentable {
    let pager: WaqarPager
    /// The screenful being read. When it changes from outside (the slider, a verse that was opened) the page is simply
    /// shown.
    let leaf: WaqarLeaf
    /// Which screenful is beside another; a new layout makes the pages again.
    let pages: WaqarMushafPages
    /// Whether a tapped page moves (not with «تقليل الحركة»).
    let animates: Bool
    let content: (WaqarLeaf) -> AnyView
    /// The finger began to turn a page.
    let onStart: () -> Void
    /// Another screenful is the one being read.
    let onTurn: (WaqarLeaf) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let controller = UIPageViewController(transitionStyle: .scroll, navigationOrientation: .horizontal,
                                              options: [.interPageSpacing: WaqarEdgePull.gap])
        // Screen directions: «before» is the page on the left, in every language.
        controller.traitOverrides.layoutDirection = .leftToRight
        controller.view.semanticContentAttribute = .forceLeftToRight
        controller.view.backgroundColor = .clear
        controller.dataSource = context.coordinator
        controller.delegate = context.coordinator
        context.coordinator.start(controller)
        return controller
    }

    func updateUIViewController(_ controller: UIPageViewController, context: Context) {
        context.coordinator.update(self)
    }

    /// One page: a screenful of the mushaf with its lines above and below.
    final class Host: UIHostingController<AnyView> {
        let leaf: WaqarLeaf

        init(leaf: WaqarLeaf, content: AnyView) {
            self.leaf = leaf
            super.init(rootView: content)
            safeAreaRegions = []
            view.backgroundColor = .clear
        }

        @available(*, unavailable)
        required dynamic init?(coder aDecoder: NSCoder) { nil }
    }

    @MainActor
    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        private var parent: WaqarPageTurner
        private weak var controller: UIPageViewController?
        /// Every page that is still alive, so all of them follow the reader's colours, marks and fonts.
        private let hosts = NSHashTable<Host>.weakObjects()
        /// The screenful the reader and the pages last agreed on.
        private var known: WaqarLeaf
        /// The tapped turn under way.
        private var tapped: WaqarLeaf?

        init(_ parent: WaqarPageTurner) {
            self.parent = parent
            known = parent.leaf
            super.init()
            parent.pager.coordinator = self
        }

        func start(_ controller: UIPageViewController) {
            self.controller = controller
            show(known)
        }

        func update(_ parent: WaqarPageTurner) {
            let laidOutAgain = self.parent.pages !== parent.pages
            self.parent = parent
            parent.pager.coordinator = self
            if parent.leaf != known || laidOutAgain {
                known = parent.leaf
                // Shown afresh, so no page beside it is kept from before.
                show(known)
            }
            for host in hosts.allObjects { host.rootView = parent.content(host.leaf) }
        }

        private func host(_ leaf: WaqarLeaf) -> Host {
            let host = Host(leaf: leaf, content: parent.content(leaf))
            hosts.add(host)
            return host
        }

        private func show(_ leaf: WaqarLeaf) {
            controller?.setViewControllers([host(leaf)], direction: .forward, animated: false)
        }

        /// The page is drawn before it is needed, so nothing is drawn while it moves.
        private func beside(_ current: UIViewController, forward: Bool) -> UIViewController? {
            guard let current = current as? Host, let leaf = parent.pages.beside(current.leaf, forward: forward) else { return nil }
            let next = host(leaf)
            next.view.frame = CGRect(x: 0, y: 0, width: parent.pages.width, height: parent.pages.height)
            next.view.layoutIfNeeded()
            return next
        }

        private func arrived(at leaf: WaqarLeaf) {
            guard leaf != known else { return }
            known = leaf
            parent.onTurn(leaf)
        }

        /// One page for one tap; a page that is moving is left to settle first.
        func turn(forward: Bool) {
            guard tapped == nil, let controller, let current = controller.viewControllers?.first,
                  !controller.view.subviews.contains(where: { ($0 as? UIScrollView).map { $0.isDragging || $0.isDecelerating } ?? false }),
                  let next = beside(current, forward: forward) as? Host else { return }
            let leaf = next.leaf
            tapped = leaf
            // A finger must not pull the pages while they turn by themselves.
            controller.view.isUserInteractionEnabled = false
            controller.setViewControllers([next], direction: forward ? .reverse : .forward, animated: parent.animates) { [weak self] _ in
                self?.finish(leaf)
            }
            // The pages always take the finger again, even if the movement was cut short.
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(0.8))
                self?.finish(leaf)
            }
        }

        private func finish(_ leaf: WaqarLeaf) {
            guard tapped == leaf else { return }
            tapped = nil
            controller?.view.isUserInteractionEnabled = true
            if let shown = controller?.viewControllers?.first as? Host { arrived(at: shown.leaf) }
        }

        // MARK: - The pages beside the one being read

        func pageViewController(_ controller: UIPageViewController, viewControllerBefore current: UIViewController) -> UIViewController? {
            beside(current, forward: true)
        }

        func pageViewController(_ controller: UIPageViewController, viewControllerAfter current: UIViewController) -> UIViewController? {
            beside(current, forward: false)
        }

        func pageViewController(_ controller: UIPageViewController, willTransitionTo pending: [UIViewController]) {
            parent.onStart()
        }

        func pageViewController(_ controller: UIPageViewController, didFinishAnimating finished: Bool,
                                previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
            guard completed, let shown = controller.viewControllers?.first as? Host else { return }
            arrived(at: shown.leaf)
        }
    }
}
