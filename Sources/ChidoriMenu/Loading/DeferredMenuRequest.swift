//
//  DeferredMenuRequest.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 10/28/26.
//

import UIKit

/// A shared load that runs only while it has consumers. All UIKit values stay on the main actor.
@MainActor
final class DeferredMenuRequest {
    enum State {
        case idle
        case loading
        case loaded([UIMenuElement])
        case failed(Error)
    }

    private(set) var state: State = .idle
    private let provider: @MainActor () async throws -> [UIMenuElement]
    private var task: Task<Void, Never>?
    private var generation = UUID()
    private var observers: [UUID: @MainActor (State) -> Void] = [:]

    init(provider: @escaping @MainActor () async throws -> [UIMenuElement]) {
        self.provider = provider
    }

    @discardableResult
    func subscribe(_ observer: @escaping @MainActor (State) -> Void) -> UUID {
        let id = UUID()
        observers[id] = observer
        if case .idle = state { start() }
        observer(state)
        return id
    }

    func unsubscribe(_ id: UUID) {
        observers.removeValue(forKey: id)
        guard observers.isEmpty, case .loading = state else { return }
        generation = UUID()
        task?.cancel()
        task = nil
        state = .idle
    }

    func retry() {
        guard case .failed = state else { return }
        start()
        notifyObservers()
    }

    private func start() {
        state = .loading
        let generation = UUID()
        self.generation = generation
        task = Task { @MainActor [weak self, provider] in
            let result: State
            do {
                let elements = try await provider()
                try Task.checkCancellation()
                result = .loaded(elements)
            } catch {
                guard !Task.isCancelled else { return }
                result = .failed(error)
            }
            guard let self, self.generation == generation else { return }
            self.task = nil
            self.state = result
            self.notifyObservers()
        }
    }

    private func notifyObservers() {
        for observer in Array(observers.values) { observer(state) }
    }

    deinit { task?.cancel() }
}
