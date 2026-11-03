//
//  UIView.swift
//
//
//  Created by QAQ on 2023/9/16.
//

import UIKit

extension UIView {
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
