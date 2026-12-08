//
//  Present+UIView.swift
//  ChidoriMenu
//
//  Created by 秋星桥 on 1/19/25.
//

import UIKit

public extension UIView {
    /// Presents a menu and returns a controller for explicit refreshes or dismissal.
    /// Returns nil when the anchor has no window or its presenter is already presenting.
    @discardableResult
    func present(
        menu: UIMenu,
        anchorPoint: CGPoint? = nil,
        controllerDidLoad: @escaping (UIViewController) -> Void = { _ in },
        controllerDidPresent: @escaping (UIViewController) -> Void = { _ in }
    ) -> ChidoriMenu? {
        guard window != nil, let presenter = menuPresentationController,
              presenter.presentedViewController == nil,
              !presenter.isBeingDismissed else { return nil }
        let chidoriMenu = ChidoriMenu(
            menu: menu,
            anchorPoint: convert(.init(
                x: anchorPoint?.x ?? bounds.midX,
                y: anchorPoint?.y ?? bounds.midY
            ), to: window)
        )
        let parentMenu = presenter as? ChidoriMenu
        chidoriMenu.actionSender = (self as? UIControl) ?? parentMenu?.actionSender
        chidoriMenu.commandResponder = parentMenu?.commandResponder ?? window?.menuFirstResponder ?? presenter
        controllerDidLoad(chidoriMenu)
        presenter.present(chidoriMenu, animated: true) {
            controllerDidPresent(chidoriMenu)
            chidoriMenu.dismissIfEmpty()
        }
        return chidoriMenu
    }

    /// Rebuilds from current application state after each keep-open action and explicit reload.
    @discardableResult
    func present(
        menuProvider: @escaping @MainActor () -> UIMenu,
        anchorPoint: CGPoint? = nil,
        controllerDidLoad: @escaping (UIViewController) -> Void = { _ in },
        controllerDidPresent: @escaping (UIViewController) -> Void = { _ in }
    ) -> ChidoriMenu? {
        present(menu: menuProvider(), anchorPoint: anchorPoint, controllerDidLoad: { controller in
            (controller as? ChidoriMenu)?.menuProvider = menuProvider
            controllerDidLoad(controller)
        }, controllerDidPresent: controllerDidPresent)
    }
}
