//
//  ChidoriActionLifetime.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 11/3/26.
//

/// Determines whether an asynchronous action outlives its Chidori presentation.
public enum ChidoriActionLifetime: Sendable {
    /// Closing, reloading, or releasing the menu requests cancellation. The default.
    case menu
    /// Work continues after the menu closes or reloads. Errors still reach `onError`.
    /// Use for saves or exports that belong to the document; cancel explicitly when needed.
    case independent
}
