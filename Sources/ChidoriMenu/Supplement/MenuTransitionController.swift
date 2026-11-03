//
//  MenuTransitionController.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 11/3/26.
//

import UIKit

@MainActor
protocol MenuTransitionController: UIViewControllerAnimatedTransitioning, UIViewControllerInteractiveTransitioning {
    func cancelTransition()
}
