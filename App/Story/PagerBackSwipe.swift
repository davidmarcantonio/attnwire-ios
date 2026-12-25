import SwiftUI
import UIKit

/// Shares the right swipe between `StoryPager` and the navigation stack it sits in.
///
/// Left alone, the pager's scroll view takes every horizontal drag: on iOS 27.3 neither the swipe back from anywhere
/// in the content nor the one from the left edge reaches the stack, even on the first page. So the pager's pan is
/// made to wait for both of the stack's swipes, and the one from anywhere is switched on only while the first story
/// is showing. That gives: first story, a right swipe goes back to the list; any later story, a right swipe shows the
/// story before and the left edge still goes back.
///
/// Put it in the background of the scroll view's content: it finds the scroll view and the stack from there.
struct PagerBackSwipe: UIViewRepresentable {
    /// The first story is showing, so there's no page a right swipe could go to.
    var onFirstPage: Bool
    /// The pager is the page on top of the stack. Under another page it stays in the window, and must then leave
    /// the stack's swipe alone.
    var isOnTop: Bool

    func makeUIView(context: Context) -> Hook { Hook() }
    func updateUIView(_ hook: Hook, context: Context) { hook.state = (onFirstPage, isOnTop) }
    static func dismantleUIView(_ hook: Hook, coordinator: ()) { hook.restore() }

    final class Hook: UIView {
        var state = (onFirstPage: false, isOnTop: false) { didSet { apply() } }
        private weak var navigation: UINavigationController?
        private var isWaiting = false
        /// The pager now on top. A story's timeline can push a second pager onto the same stack, and the one
        /// underneath may hear that it's covered after the new one has set the swipe up for itself.
        private static weak var onScreen: Hook?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

        /// The stack's swipe belongs to every page in it, so it's handed back whenever the pager leaves the screen:
        /// when it's popped, and (see `apply`) while another page is pushed on top of it.
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil {
                restore()
            } else {
                // The hosting controller may not have joined the stack yet when its view first reaches the window.
                DispatchQueue.main.async { [weak self] in self?.apply() }
            }
        }

        private func apply() {
            guard window != nil else { return }
            guard state.isOnTop else { return restore() }
            if navigation == nil { wire() }
            guard let navigation else { return }
            // The pager comes back on top as soon as a swipe back to it starts. Switching that swipe off under the
            // finger would cancel it, so wait for the push or pop to end, and leave things alone if it was called off.
            if let transition = navigation.transitionCoordinator {
                guard !isWaiting else { return }
                isWaiting = true
                transition.animate(alongsideTransition: nil) { [weak self] context in
                    self?.isWaiting = false
                    if !context.isCancelled { self?.apply() }
                }
                return
            }
            Self.onScreen = self
            navigation.interactiveContentPopGestureRecognizer?.isEnabled = state.onFirstPage
        }

        func restore() {
            guard Self.onScreen == nil || Self.onScreen === self else { return }
            Self.onScreen = nil
            navigation?.interactiveContentPopGestureRecognizer?.isEnabled = true
        }

        /// Failure requirements can't be taken back, which is fine: they end with the pager's scroll view.
        private func wire() {
            guard let scrollView = sequence(first: superview, next: { $0?.superview }).lazy.compactMap({ $0 as? UIScrollView }).first,
                  let stack = sequence(first: next, next: { $0?.next }).lazy.compactMap({ ($0 as? UIViewController)?.navigationController }).first
            else { return }
            navigation = stack
            for swipe in [stack.interactivePopGestureRecognizer, stack.interactiveContentPopGestureRecognizer].compactMap({ $0 }) {
                scrollView.panGestureRecognizer.require(toFail: swipe)
            }
        }
    }
}
