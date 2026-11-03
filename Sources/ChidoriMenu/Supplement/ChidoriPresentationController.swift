//
//  ChidoriPresentationController.swift
//  Chidori
//
//  Created by Christian Selig on 2021-02-15.
//

import UIKit

class ChidoriPresentationController: UIPresentationController {
    let dimmView: UIButton = .init()
    var minimalEdgeInset: CGFloat = 10

    @MainActor protocol Delegate: AnyObject {
        func didTapOverlayView(_ chidoriPresentationController: ChidoriPresentationController)
    }

    weak var transitionDelegate: Delegate?
    private var lastContainerBounds = CGRect.zero

    override func presentationTransitionWillBegin() {
        super.presentationTransitionWillBegin()
        presentingViewController.view.tintAdjustmentMode = .dimmed

        guard let containerView else { return }
        containerView.addSubview(dimmView)
        dimmView.addTarget(self, action: #selector(dimmViewTapped), for: .touchUpInside)
        dimmView.backgroundColor = MenuLayout.dimmingBackgroundColor
        dimmView.isAccessibilityElement = false

        dimmView.alpha = 0.0
        if let transitionCoordinator = presentingViewController.transitionCoordinator {
            transitionCoordinator.animate { _ in self.dimmView.alpha = 1.0 }
        }
    }

    override func dismissalTransitionWillBegin() {
        super.dismissalTransitionWillBegin()
        presentingViewController.view.tintAdjustmentMode = .automatic

        if let transitionCoordinator = presentingViewController.transitionCoordinator {
            transitionCoordinator.animate { _ in self.dimmView.alpha = 0.0 }
        }
    }

    override func containerViewWillLayoutSubviews() {
        super.containerViewWillLayoutSubviews()
        dimmView.frame = containerView?.bounds ?? .zero
        guard let containerView, containerView.bounds != lastContainerBounds,
              let menu = presentedViewController as? ChidoriMenu else { return }
        lastContainerBounds = containerView.bounds
        menu.resolvedWidth = nil
        menu.tableView.reloadData()
        menu.tableView.layoutIfNeeded()
        menu.anchor(to: frameOfPresentedViewInContainerView)
    }

    override var frameOfPresentedViewInContainerView: CGRect {
        guard let menu = presentedViewController as? ChidoriMenu else {
            return .zero
        }

        let menuSize = menu.preferredContentSize
        let originatingPoint = calculateOriginatingPoint(
            anchorPoint: containerView?.convert(menu.anchorPoint, from: containerView?.window) ?? menu.anchorPoint,
            menuSize: menuSize
        )
        return CGRect(origin: originatingPoint, size: menuSize)
    }

    private func calculateOriginatingPoint(
        anchorPoint: CGPoint,
        menuSize: CGSize
    ) -> CGPoint {
        guard let containerView else { return .zero }

        let x: CGFloat = {
            let requiredMinX = anchorPoint.x - menuSize.width / 2
            let maxPossibleX = minimalEdgeInset
                + containerView.safeAreaInsets.left
            let rightMostPermissableXPosition = containerView.bounds.width
                - minimalEdgeInset
                - containerView.safeAreaInsets.right
                - menuSize.width
            return max(maxPossibleX, min(rightMostPermissableXPosition, requiredMinX))
        }()

        let y: CGFloat = {
            let maxY = anchorPoint.y + menuSize.height + minimalEdgeInset + MenuLayout.offsetY
            let allowedY = containerView.bounds.height - containerView.safeAreaInsets.bottom
            let minimumY = minimalEdgeInset + containerView.safeAreaInsets.top
            if maxY < allowedY { return max(minimumY, anchorPoint.y + MenuLayout.offsetY) }
            // if not, iOS tries to keep as much in the bottom half of the screen as possible
            // to be closer to where the thumb normally is, presumably
            return max(minimumY, containerView.bounds.height
                - minimalEdgeInset
                - containerView.safeAreaInsets.bottom
                - menuSize.height)
        }()

        return CGPoint(x: x, y: y)
    }

    @objc func dimmViewTapped() {
        transitionDelegate?.didTapOverlayView(self)
    }
}
