//
//  ChidoriDeferredMenu.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 10/28/26.
//

import UIKit

/// Creates deferred elements usable by both native UIKit menus and Chidori.
/// Build UIKit elements on the main actor after awaiting your service's result.
@MainActor
public enum ChidoriDeferredMenu {
    private static let sources = NSMapTable<UIDeferredMenuElement, DeferredMenuSource>(
        keyOptions: [.weakMemory, .objectPointerPersonality], valueOptions: .strongMemory
    )

    /// Loads on demand and reuses successful results across presentations.
    public static func cached(
        _ provider: @escaping @MainActor () async throws -> [UIMenuElement]
    ) -> UIDeferredMenuElement {
        makeElement(cachesResults: true, provider: provider)
    }

    /// Loads once per presentation or explicit reload. Failures can be retried in place.
    public static func uncached(
        _ provider: @escaping @MainActor () async throws -> [UIMenuElement]
    ) -> UIDeferredMenuElement {
        makeElement(cachesResults: false, provider: provider)
    }

    static func source(for element: UIDeferredMenuElement) -> DeferredMenuSource? {
        sources.object(forKey: element)
    }

    private static func makeElement(
        cachesResults: Bool,
        provider: @escaping @MainActor () async throws -> [UIMenuElement]
    ) -> UIDeferredMenuElement {
        let source = DeferredMenuSource(cachesResults: cachesResults, provider: provider)
        // Own caching so native menus can retry a failed load on the next presentation.
        let element = UIDeferredMenuElement.uncached { completion in source.provideNativeElements(completion) }
        sources.setObject(source, forKey: element)
        return element
    }
}
