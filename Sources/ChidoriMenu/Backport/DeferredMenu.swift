//
//  DeferredMenu.swift
//  ChidoriMenu
//
//  Created by 秋星桥 on 5/19/25.
//

import Foundation
import UIKit

/// Legacy synchronous menu factory. For async children use `ChidoriDeferredMenu`;
/// for a live root menu prefer `present(menuProvider:)`.
public class DeferredMenu: UIMenu {
    var menuProvider: () -> UIMenu = { .init() }

}

public extension DeferredMenu {
    static func uncached(_ menuProvider: @escaping () -> UIMenu) -> DeferredMenu {
        let menu = DeferredMenu()
        menu.menuProvider = menuProvider
        return menu
    }
}
