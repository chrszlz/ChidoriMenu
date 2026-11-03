//
//  AsyncActionTests.swift
//  ChidoriMenuTests
//
//  Created by Chris Zelazo on 10/28/26.
//

import Testing
import UIKit
@testable import ChidoriMenu

@Suite(.serialized, .timeLimit(.minutes(1)))
@MainActor
struct AsyncActionTests {
    @Test func actionsWithTheSameIdentifierExecuteTheirOwnHandlers() async throws {
        var documents: [String] = []
        let identifier = UIAction.Identifier("save")
        let first = ChidoriAction.asynchronous(title: "Save A", identifier: identifier, onError: { _ in }) { _ in documents.append("A") }
        let second = ChidoriAction.asynchronous(title: "Save B", identifier: identifier, onError: { _ in }) { _ in documents.append("B") }
        let a = makeController(first)
        let b = makeController(second)
        a.executeAction(IndexPath(row: 0, section: 0))
        await a.actionTask?.value
        b.executeAction(IndexPath(row: 0, section: 0))
        await b.actionTask?.value
        #expect(documents == ["A", "B"])
    }

    @Test func asyncActionShowsProgressAndExecutesOnlyOnce() async throws {
        var calls = 0
        let action = ChidoriAction.asynchronous(title: "Save", onError: { _ in Issue.record("Unexpected failure") }) { _ in
            calls += 1
            await Task.yield()
        }
        let controller = makeController(action)
        controller.executeAction(IndexPath(row: 0, section: 0))
        #expect(controller.dataSource.flatMap(\.contents).first?.isLoading == true)
        #expect(controller.dataSource.flatMap(\.contents).first?.isDisabled == true)
        controller.executeAction(IndexPath(row: 0, section: 0))
        await controller.actionTask?.value
        #expect(calls == 1)
        #expect(!controller.isExecutingAction)
        #expect(controller.dataSource.flatMap(\.contents).first?.isLoading == false)
        #expect(!controller.hasEndedPresentation)
    }

    @Test func asyncFailureStaysOpenAndCanBeRetried() async {
        var attempts = 0
        var errors = 0
        let action = ChidoriAction.asynchronous(title: "Save", onError: { _ in errors += 1 }) { _ in
            attempts += 1
            if attempts == 1 { throw CocoaError(.fileWriteUnknown) }
        }
        let controller = makeController(action)
        controller.executeAction(IndexPath(row: 0, section: 0))
        await controller.actionTask?.value
        #expect(errors == 1)
        #expect(controller.failedActionID == action.identifier)
        #expect(controller.dataSource.flatMap(\.contents).first?.isDisabled == false)
        #expect(!controller.hasEndedPresentation)
        controller.executeAction(IndexPath(row: 0, section: 0))
        await controller.actionTask?.value
        #expect(attempts == 2)
        #expect(controller.failedActionID == nil)
    }

    @Test func asyncSuccessCanDismissInsteadOfKeepingOpen() async {
        let action = ChidoriAction.asynchronous(title: "Save", keepsMenuPresented: false,
                                              onError: { _ in Issue.record("Unexpected failure") }) { _ in }
        let controller = makeController(action)
        controller.executeAction(IndexPath(row: 0, section: 0))
        await controller.actionTask?.value
        #expect(controller.hasEndedPresentation)
    }

    @Test func dismissalCancelsAndIgnoresLateActionCompletion() async {
        var continuation: CheckedContinuation<Void, Never>?
        let (started, signal) = AsyncStream<Void>.makeStream()
        let action = ChidoriAction.asynchronous(title: "Save", onError: { _ in Issue.record("Cancellation must not be shown as an error") }) { _ in
            await withCheckedContinuation {
                continuation = $0
                signal.yield(())
            }
        }
        let controller = makeController(action)
        controller.executeAction(IndexPath(row: 0, section: 0))
        let task = controller.actionTask
        var iterator = started.makeAsyncIterator()
        await iterator.next()
        controller.endPresentationTree()
        continuation?.resume()
        await task?.value
        #expect(task?.isCancelled == true)
        #expect(controller.hasEndedPresentation)
        #expect(controller.failedActionID == nil)
        #expect(!controller.isExecutingAction)
    }

    @Test func copiedActionsKeepTheirAsyncMetadata() throws {
        let action = ChidoriAction.asynchronous(title: "Copyable", onError: { _ in }) { _ in }
        let copy = try #require(action.copy() as? UIAction)
        let secondCopy = try #require(copy.copy() as? UIAction)
        #expect(ChidoriAction.operation(for: action) === ChidoriAction.operation(for: copy))
        #expect(ChidoriAction.operation(for: copy) != nil)
        #expect(ChidoriAction.operation(for: action) === ChidoriAction.operation(for: secondCopy))
    }

    private func makeController(_ action: UIAction) -> ChidoriMenu {
        let controller = ChidoriMenu(menu: UIMenu(children: [action]), anchorPoint: .zero)
        controller.loadViewIfNeeded()
        return controller
    }
}
