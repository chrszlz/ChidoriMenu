//
//  ChidoriAction.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 10/28/26.
//

import UIKit

/// Actions that expose their asynchronous lifetime to the menu renderer.
@MainActor
public enum ChidoriAction {
    /// Shows progress, prevents duplicate activation, and refreshes after success.
    /// Identifiers may be reused across documents. Copies share the original operation.
    /// With `.menu` lifetime, closing or reloading Chidori requests cancellation.
    /// With `.independent` lifetime, work and error reporting continue without the menu.
    /// Cancellation is cooperative. Native UIKit menus cannot report dismissal to this API.
    public static func asynchronous(
        title: String,
        image: UIImage? = nil,
        identifier: UIAction.Identifier? = nil,
        attributes: UIMenuElement.Attributes = [],
        state: UIMenuElement.State = .off,
        keepsMenuPresented: Bool = true,
        lifetime: ChidoriActionLifetime = .menu,
        onError: @escaping @MainActor (Error) -> Void,
        handler: @escaping @MainActor (UIAction) async throws -> Void
    ) -> UIAction {
        let identifier = identifier ?? UIAction.Identifier(UUID().uuidString)
        let operation = MenuActionOperation(lifetime: lifetime,
                                            onError: onError, handler: handler)
        var attributes = attributes
        if keepsMenuPresented {
            attributes.insert(.keepsMenuPresented)
        } else {
            attributes.remove(.keepsMenuPresented)
        }
        let action = ManagedMenuAction(title: title, image: image, identifier: identifier,
                              attributes: attributes, state: state) { action in
            operation.start(action)
        }
        action.operation = operation
        return action
    }

    /// Requests cancellation of the action's current operation, including an independent one.
    /// Copies share an operation, so cancelling any copy cancels that same running work.
    public static func cancel(_ action: UIAction) {
        operation(for: action)?.task?.cancel()
    }

    static func operation(for action: UIAction) -> MenuActionOperation? {
        (action as? ManagedMenuAction)?.operation
    }
}
