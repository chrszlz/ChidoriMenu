//
//  MenuActionOperation.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 10/28/26.
//

import UIKit

@MainActor
final class MenuActionOperation {
    static let stateDidChange = Notification.Name("ChidoriMenu.MenuActionOperationStateDidChange")
    let lifetime: ChidoriActionLifetime
    let onError: @MainActor (Error) -> Void
    private let handler: @MainActor (UIAction) async throws -> Void
    private(set) var task: Task<Void, Never>?
    var isRunning: Bool { task != nil }

    init(lifetime: ChidoriActionLifetime,
         onError: @escaping @MainActor (Error) -> Void,
         handler: @escaping @MainActor (UIAction) async throws -> Void) {
        self.lifetime = lifetime
        self.onError = onError
        self.handler = handler
    }

    @discardableResult
    func start(_ action: UIAction,
               completion: @escaping @MainActor (Result<Void, Error>) -> Void = { _ in }) -> Task<Void, Never>? {
        guard task == nil else { return nil }
        let task = Task { @MainActor in
            let result: Result<Void, Error>
            do {
                try Task.checkCancellation()
                try await handler(action)
                try Task.checkCancellation()
                result = .success(())
            } catch {
                result = .failure(Task.isCancelled ? CancellationError() : error)
            }
            self.task = nil
            completion(result)
            NotificationCenter.default.post(name: Self.stateDidChange, object: self)
            // Error ownership belongs to the operation, even after its presentation disappears.
            if case let .failure(error) = result, !(error is CancellationError), !Task.isCancelled {
                onError(error)
            }
        }
        self.task = task
        NotificationCenter.default.post(name: Self.stateDidChange, object: self)
        return task
    }
}
