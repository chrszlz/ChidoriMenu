//
//  UIView.swift
//
//
//  Created by QAQ on 2023/9/16.
//

import UIKit

extension UIView {
    var menuPresentationController: UIViewController? {
        guard let owner = parentViewController else { return nil }
        var ancestor: UIViewController? = owner
        while let controller = ancestor {
            // Embedded renderers must not interrupt the presenting-menu chain.
            if controller is ChidoriMenu { return controller }
            ancestor = controller.parent
        }
        return owner
    }

    var menuFirstResponder: UIResponder? {
        if isFirstResponder { return self }
        for subview in subviews {
            if let responder = subview.menuFirstResponder { return responder }
        }
        return nil
    }

    var parentViewController: UIViewController? {
        var parentResponder: UIResponder? = next
        while let responder = parentResponder {
            if let viewController = responder as? UIViewController {
                return viewController
            }
            parentResponder = responder.next
        }
        return nil
    }
}
