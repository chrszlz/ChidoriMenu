//
//  MenuGlassAnimationController.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 11/3/26.
//

#if !targetEnvironment(macCatalyst)
import UIKit

@available(iOS 26.0, *)
final class MenuGlassAnimationController: NSObject, MenuTransitionController {
    let isPresenting: Bool
    private weak var context: UIViewControllerContextTransitioning?
    private var host: MenuGlassHostingController?
    private var isCancelling = false

    init(isPresenting: Bool) {
        self.isPresenting = isPresenting
    }

    func transitionDuration(using context: UIViewControllerContextTransitioning?) -> TimeInterval {
        isPresenting ? MenuGlassHostingController.presentationDuration : MenuGlassHostingController.dismissalDuration
    }

    func startInteractiveTransition(_ transitionContext: UIViewControllerContextTransitioning) {
        animateTransition(using: transitionContext)
    }

    func animateTransition(using context: UIViewControllerContextTransitioning) {
        self.context = context
        guard let menu = context.viewController(forKey: isPresenting ? .to : .from) as? ChidoriMenu,
              let host = menu.swiftUIGlassHost else {
            context.completeTransition(false)
            self.context = nil
            return
        }
        self.host = host

        if isPresenting {
            context.containerView.addSubview(menu.view)
            let frame = context.finalFrame(for: menu)
            menu.view.frame = frame
            menu.anchor(to: frame)
            menu.view.layoutIfNeeded()
            host.preparePresentation()
            context.viewController(forKey: .from)?.view.tintAdjustmentMode = .dimmed
        } else {
            menu.removeAnchor()
            context.viewController(forKey: .to)?.view.tintAdjustmentMode = .automatic
        }

        host.setExpanded(isPresenting) { [self] in finish() }
    }

    func cancelTransition() {
        guard isPresenting, let context, let host, !isCancelling else { return }
        isCancelling = true
        context.cancelInteractiveTransition()
        context.viewController(forKey: .from)?.view.tintAdjustmentMode = .automatic
        host.setExpanded(false) { [self] in finish() }
    }

    private func finish() {
        guard let context else { return }
        self.context = nil
        host = nil
        let cancelled = isCancelling || context.transitionWasCancelled
        if context.isInteractive && !cancelled { context.finishInteractiveTransition() }
        // SwiftUI owns the complete settling phase; do not cut it off at the
        // spring's nominal duration when UIKit completes the presentation.
        context.completeTransition(!cancelled)
    }
}
#endif
