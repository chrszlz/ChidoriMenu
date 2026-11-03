//
//  UIAction.swift
//  ChidoriMenu
//
//  Created by 秋星桥 on 1/19/25.
//

import UIKit

extension UIAction {
    func execute(sender: UIControl? = nil) {
        // UIKit sets UIAction.sender and invokes its handler through this public API.
        (sender ?? UIControl()).sendAction(self)
    }
}
