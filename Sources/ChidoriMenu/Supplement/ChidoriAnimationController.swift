//
//  ChidoriAnimationController.swift
//  Chidori
//
//  Created by Christian Selig on 2021-02-15.
//

import UIKit

private typealias ChidoriDelegateProtocol = AnyObject
    & UIViewControllerAnimatedTransitioning
    & UIViewControllerInteractiveTransitioning

class ChidoriAnimationController: NSObject, ChidoriDelegateProtocol {
    enum AnimationControllerType { case presentation, dismissal }

    let type: AnimationControllerType
    var animator: UIViewPropertyAnimator?

    weak var context: UIViewControllerContextTransitioning?

    init(type: AnimationControllerType) {
        self.type = type
    }

    func transitionDuration(
        using _: UIViewControllerContextTransitioning?
    ) -> TimeInterval {
        if UIAccessibility.isReduceMotionEnabled { return MenuMotion.reducedMotionDuration }
        return type == .presentation ? MenuMotion.presentationDuration : MenuMotion.dismissalDuration
    }

    func startInteractiveTransition(
        _ transitionContext: UIViewControllerContextTransitioning
    ) {
        context = transitionContext
        animateTransition(using: transitionContext)
    }

    func cancelTransition() {
        guard let context, let animator else { return }
        context.cancelInteractiveTransition()
        animator.isReversed = true
        animator.startAnimation()

        guard type == .presentation else { return }
        if let presentingController = context.viewController(forKey: .from) {
            presentingController.view.tintAdjustmentMode = .automatic
        }
    }

    func animateTransition(using transitionContext: UIViewControllerContextTransitioning) {
        let interruptableAnimator = interruptibleAnimator(using: transitionContext)

        switch type {
        case .presentation:
            if let menu = transitionContext.viewController(
                forKey: .to
            ) as? ChidoriMenu { transitionContext.containerView.addSubview(menu.view) }

            if let presentingController = transitionContext.viewController(
                forKey: .from
            ) { presentingController.view.tintAdjustmentMode = .dimmed }
        case .dismissal:
            if let presentingController = transitionContext.viewController(
                forKey: .to
            ) { presentingController.view.tintAdjustmentMode = .automatic }
        }

        interruptableAnimator.startAnimation()
    }

    func interruptibleAnimator(
        using context: UIViewControllerContextTransitioning
    ) -> UIViewImplicitlyAnimating {
        if let animator { return animator }

        let duration = transitionDuration(using: context)
        let propertyAnimator = UIViewPropertyAnimator(duration: duration, curve: .easeOut)

        propertyAnimator.isInterruptible = true
        propertyAnimator.isUserInteractionEnabled = true

        let isPresenting = type == .presentation

        guard let menu = (
            isPresenting
                ? context.viewController(forKey: .to)
                : context.viewController(forKey: .from)
        ) as? ChidoriMenu else {
            preconditionFailure()
        }

        if isPresenting {
            let finalFrame = context.finalFrame(for: menu)
            menu.view.frame = finalFrame
            menu.anchor(to: finalFrame)
        } else {
            menu.removeAnchor()
        }

        // Keep travel independent of menu height. Long menus should not sweep
        // across the screen, and dismissing a stacked menu must not reset its scale.
        let restingTransform = menu.view.transform
        let reducedMotion = UIAccessibility.isReduceMotionEnabled
        let scale: CGFloat = isPresenting ? MenuMotion.openingScale : 0.99
        let offset: CGFloat = isPresenting ? MenuMotion.openingOffset : 0
        let collapsedTransform = reducedMotion ? restingTransform : CGAffineTransform(
            translationX: 0, y: offset
        ).scaledBy(x: scale, y: scale).concatenating(restingTransform)

        menu.view.transform = isPresenting ? collapsedTransform : restingTransform
        menu.view.alpha = isPresenting ? 0 : 1

        propertyAnimator.addAnimations {
            menu.view.transform = isPresenting ? restingTransform : collapsedTransform
            menu.view.alpha = isPresenting ? 1 : 0
        }

        propertyAnimator.addCompletion { _ in
            context.completeTransition(!context.transitionWasCancelled)
            self.animator = nil
        }

        animator = propertyAnimator
        return propertyAnimator
    }
}
