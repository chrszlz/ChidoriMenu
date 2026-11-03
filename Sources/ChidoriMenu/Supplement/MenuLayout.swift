//
//  MenuLayout.swift
//  ChidoriMenu
//
//  Created by 秋星桥 on 1/19/25.
//

import UIKit

enum MenuLayout {
    // Measurements from the same UIMenu on macOS and iOS 26. Catalyst uses
    // UIKit points, which are scaled relative to AppKit points.
    #if targetEnvironment(macCatalyst)
        static let cornerRadius: CGFloat = 18
        static let horizontalPadding: CGFloat = 24
        static let verticalPadding: CGFloat = 4.5
        static let iconSize: CGFloat = 18
        static let spacing: CGFloat = 8
        static let minRowHeight: CGFloat = 31
        static let outerPadding: CGFloat = 6
        static let sectionSpacing: CGFloat = 14
        static let stateColumnWidth: CGFloat = 8
        static let highlightInset: CGFloat = 6
        static let highlightRadius: CGFloat = 8
        static let minimumWidth: CGFloat = 228
        static let glassBackingOpacity: CGFloat = 0.2
    #else
        static let cornerRadius: CGFloat = 32
        static let horizontalPadding: CGFloat = 30
        static let verticalPadding: CGFloat = 10
        static let iconSize: CGFloat = 22
        static let spacing: CGFloat = 12
        static let minRowHeight: CGFloat = 42
        static let outerPadding: CGFloat = 8
        static let sectionSpacing: CGFloat = 20
        static let stateColumnWidth: CGFloat = 16
        static let highlightInset: CGFloat = 8
        static let highlightRadius: CGFloat = 24
        static let minimumWidth: CGFloat = 250
        // Regular glass already supplies adaptive contrast. An extra fill hides
        // its backdrop and makes the surface read as an opaque card on iOS.
        static let glassBackingOpacity: CGFloat = 0
    #endif

    static let offsetY: CGFloat = 10
    static let stackScaleFactor: CGFloat = 0.05
    static let dimmingBackgroundColor = UIColor.clear
    static let accessorySize: CGFloat = 14
    static func titleFont(compatibleWith traits: UITraitCollection) -> UIFont {
        .preferredFont(forTextStyle: .body, compatibleWith: traits)
    }
    static func subtitleFont(compatibleWith traits: UITraitCollection) -> UIFont {
        .preferredFont(forTextStyle: .subheadline, compatibleWith: traits)
    }

    static func titleLeading(hasIcon: Bool, hasStates: Bool) -> CGFloat {
        horizontalPadding + (hasStates ? stateColumnWidth : 0)
            + (hasIcon ? iconSize + spacing : 0)
    }

    static func textWidth(menuWidth: CGFloat, hasIcon: Bool, hasStates: Bool, hasSubmenu: Bool) -> CGFloat {
        max(1, menuWidth - titleLeading(hasIcon: hasIcon, hasStates: hasStates)
            - horizontalPadding - (hasSubmenu ? accessorySize + spacing : 0))
    }
}
