//
//  ChidoriAnimationController.swift
//  Chidori
//
//  Created by Christian Selig on 2021-02-15.
//

import UIKit

class ChidoriAnimationController: NSObject, MenuTransitionController {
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
        let isPresenting = type == .presentation
        let reducedMotion = UIAccessibility.isReduceMotionEnabled
        let propertyAnimator: UIViewPropertyAnimator
        #if targetEnvironment(macCatalyst)
            propertyAnimator = UIViewPropertyAnimator(duration: duration, curve: .easeOut)
        #else
            if isPresenting && !reducedMotion {
                propertyAnimator = UIViewPropertyAnimator(duration: duration, dampingRatio: 0.82)
            } else {
                propertyAnimator = UIViewPropertyAnimator(duration: duration, curve: .easeInOut)
            }
        #endif

        propertyAnimator.isInterruptible = true
        propertyAnimator.isUserInteractionEnabled = true

        guard let menu = (
            isPresenting
                ? context.viewController(forKey: .to)
                : context.viewController(forKey: .from)
        ) as? ChidoriMenu else {
            preconditionFailure()
        }

        if isPresenting {
            context.containerView.addSubview(menu.view)
            let finalFrame = context.finalFrame(for: menu)
            menu.view.frame = finalFrame
            menu.anchor(to: finalFrame)
            menu.view.layoutIfNeeded()
        } else {
            menu.removeAnchor()
        }

        // Preserve stacked-menu scale. On iOS, expand from and settle toward
        // the trigger, with bounded travel even for tall menus near screen edges.
        let restingTransform = menu.view.transform
        let scale = isPresenting ? MenuMotion.openingScale : MenuMotion.closingScale
        let offset: CGPoint
        #if targetEnvironment(macCatalyst)
            offset = CGPoint(x: 0, y: isPresenting ? MenuMotion.openingOffset : 0)
        #else
            let anchor = context.containerView.convert(menu.anchorPoint, from: context.containerView.window)
            let deltaX = max(-menu.view.bounds.width / 2, min(menu.view.bounds.width / 2, anchor.x - menu.view.center.x))
            let deltaY = max(-menu.view.bounds.height / 2, min(menu.view.bounds.height / 2, anchor.y - menu.view.center.y))
            offset = CGPoint(x: deltaX * (1 - scale), y: deltaY * (1 - scale))
        #endif
        let collapsedTransform = reducedMotion ? restingTransform : CGAffineTransform(
            translationX: offset.x, y: offset.y
        ).scaledBy(x: scale, y: scale).concatenating(restingTransform)

        let animatingGlass = menu.animatesGlassMaterial
        menu.view.transform = isPresenting ? collapsedTransform : restingTransform
        menu.setTransitionVisible(!isPresenting, animatingGlass: animatingGlass)

        propertyAnimator.addAnimations {
            menu.view.transform = isPresenting ? restingTransform : collapsedTransform
            menu.setTransitionVisible(isPresenting, animatingGlass: animatingGlass)
        }

        propertyAnimator.addCompletion { _ in
            if isPresenting != context.transitionWasCancelled {
                menu.view.transform = restingTransform
                menu.setTransitionVisible(true, animatingGlass: animatingGlass)
            }
            context.completeTransition(!context.transitionWasCancelled)
            self.animator = nil
        }

        animator = propertyAnimator
        return propertyAnimator
    }
}
