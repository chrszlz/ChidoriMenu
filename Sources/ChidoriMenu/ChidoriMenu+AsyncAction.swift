//
//  ChidoriMenu+AsyncAction.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 10/28/26.
//

import UIKit

extension ChidoriMenu {
    @objc func actionOperationChanged(_ notification: Notification) {
        guard let operation = notification.object as? MenuActionOperation,
              dataSource.flatMap(\.contents).contains(where: { item in
                  guard case let .action(action) = item.content else { return false }
                  return ChidoriAction.operation(for: action) === operation
              }) else { return }
        updateDataSource()
    }

    func executeAsyncAction(_ action: UIAction, operation: MenuActionOperation) {
        guard !operation.isRunning else { return }
        isExecutingAction = true
        runningActionID = action.identifier
        actionLifetime = operation.lifetime
        failedActionID = nil
        let generation = UUID()
        actionGeneration = generation
        updateDataSource()
        actionTask = operation.start(action) { [weak self] result in
            guard let self, !self.hasEndedPresentation, self.actionGeneration == generation else { return }
            self.actionTask = nil
            self.runningActionID = nil
            self.isExecutingAction = false
            switch result {
            case .success:
                if action.chidoriKeepsMenuPresented {
                    self.reload()
                } else {
                    self.dismissEntireMenu()
                }
            case let .failure(error):
                self.failedActionID = error is CancellationError ? nil : action.identifier
                self.updateDataSource()
            }
        }
    }

    func cancelRunningAction() {
        actionGeneration = UUID()
        if actionLifetime == .menu { actionTask?.cancel() }
        actionTask = nil
        runningActionID = nil
        isExecutingAction = false
    }

    func dismissEntireMenu(completion: (() -> Void)? = nil) {
        var root = self
        while let parent = root.presentingViewController as? ChidoriMenu { root = parent }
        root.endPresentationTree()
        if let presenter = root.presentingViewController {
            presenter.dismiss(animated: true, completion: completion)
        } else {
            completion?()
        }
    }
}
