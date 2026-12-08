//
//  MenuMotion.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 10/28/26.
//

import UIKit

enum MenuMotion {
    #if targetEnvironment(macCatalyst)
        static let presentationDuration: TimeInterval = 0.18
        static let dismissalDuration: TimeInterval = 0.12
        static let openingScale: CGFloat = 0.97
        static let openingOffset: CGFloat = -3
        static let closingScale: CGFloat = 0.99
    #else
        static let presentationDuration: TimeInterval = 0.38
        static let dismissalDuration: TimeInterval = 0.26
        static let openingScale: CGFloat = 0.88
        static let closingScale: CGFloat = 0.9
    #endif

    static let stackDuration: TimeInterval = 0.22
    static let reducedMotionDuration: TimeInterval = 0.12
}
