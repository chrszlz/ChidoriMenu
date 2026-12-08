//
//  Present+UIButton.swift
//
//
//  Created by QAQ on 2023/9/16.
//

import UIKit

public extension UIButton {
    /// Presents the button's public `menu` property. For a context-menu delegate,
    /// pass the menu explicitly with `present(menu:)` or `present(menuProvider:)`.
    @discardableResult
    func presentMenu(
        controllerDidLoad: @escaping (UIViewController) -> Void = { _ in },
        controllerDidPresent: @escaping (UIViewController) -> Void = { _ in }
    ) -> ChidoriMenu? {
        guard let menu else { return nil }
        return present(menu: menu, controllerDidLoad: controllerDidLoad,
                       controllerDidPresent: controllerDidPresent)
    }
}
