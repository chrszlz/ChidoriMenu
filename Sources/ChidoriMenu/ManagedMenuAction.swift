//
//  ManagedMenuAction.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 11/3/26.
//

import UIKit

final class ManagedMenuAction: UIAction {
    var operation: MenuActionOperation?

    override func copy(with zone: NSZone? = nil) -> Any {
        guard let operation else { return super.copy(with: zone) }
        // UIKit's base copy returns a plain UIAction. Recreate through its public
        // initializer so every generation of copies retains the operation.
        let result = ManagedMenuAction(title: title, subtitle: subtitle, image: image,
                                       selectedImage: selectedImage, identifier: identifier,
                                       discoverabilityTitle: discoverabilityTitle,
                                       attributes: attributes, state: state) { action in
            operation.start(action)
        }
        result.operation = operation
        result.accessibilityIdentifier = accessibilityIdentifier
        if #available(iOS 26.0, macCatalyst 26.0, *) { result.repeatBehavior = repeatBehavior }
        return result
    }
}
