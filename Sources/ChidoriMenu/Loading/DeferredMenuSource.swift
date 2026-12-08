//
//  DeferredMenuSource.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 10/28/26.
//

import UIKit

@MainActor
final class DeferredMenuSource {
    private let cachesResults: Bool
    private let provider: @MainActor () async throws -> [UIMenuElement]
    private var cachedRequest: DeferredMenuRequest?

    init(cachesResults: Bool, provider: @escaping @MainActor () async throws -> [UIMenuElement]) {
        self.cachesResults = cachesResults
        self.provider = provider
    }

    func makeRequest() -> DeferredMenuRequest {
        if let cachedRequest {
            if case .failed = cachedRequest.state {
                self.cachedRequest = nil
            } else {
                return cachedRequest
            }
        }
        let request = DeferredMenuRequest(provider: provider)
        if cachesResults { cachedRequest = request }
        return request
    }

    func invalidate() { cachedRequest = nil }

    /// UIKit owns the lifetime of its native completion callback; it offers no cancellation callback.
    func provideNativeElements(_ completion: @escaping ([UIMenuElement]) -> Void) {
        let request = makeRequest()
        var subscription: UUID?
        subscription = request.subscribe { state in
            switch state {
            case let .loaded(elements):
                completion(elements)
            case .failed:
                completion([UIAction(title: NSLocalizedString("Unable to Load Menu", comment: "Menu loading error"),
                                     image: UIImage(systemName: "exclamationmark.triangle"),
                                     attributes: .disabled) { _ in }])
            case .idle, .loading:
                return
            }
            // A cached request can complete during subscribe, before its token is assigned.
            Task { @MainActor in
                if let subscription { request.unsubscribe(subscription) }
            }
        }
    }
}
