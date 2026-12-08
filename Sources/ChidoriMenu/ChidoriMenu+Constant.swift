//
//  ChidoriMenu+Constant.swift
//  ChidoriMenu
//
//  Created by 秋星桥 on 1/19/25.
//

import UIKit

@MainActor
public enum ChidoriMenuConfiguration {
    #if targetEnvironment(macCatalyst)
        // AppKit's menu selection is less saturated than UIKit's system blue.
        public static var accentColor = UIColor(red: 0.23, green: 0.49, blue: 0.89, alpha: 1)
    #else
        public static var accentColor: UIColor = .systemBlue
    #endif
    public static var backgroundColor: UIColor = .systemBackground
    public static var hapticFeedback: UIImpactFeedbackGenerator.FeedbackStyle? = .light
    /// Leave nil to size the menu to its content and platform.
    public static var suggestedWidth: CGFloat?
    public static var prefersLiquidGlass: Bool = true
    /// The regular material adapts its contrast to the content behind it.
    public static var glassStyle: ChidoriMenuGlassStyle = .regular
    public static var glassTintColor: UIColor?
}
