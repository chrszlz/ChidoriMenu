//
//  ActionLifetimeTests.swift
//  ChidoriMenuTests
//
//  Created by Chris Zelazo on 11/3/26.
//

import Testing
import UIKit
@testable import ChidoriMenu

@Suite(.serialized, .timeLimit(.minutes(1)))
@MainActor
struct ActionLifetimeTests {
    @Test(arguments: [ChidoriActionLifetime.menu, .independent], [false, true])
    func lifetimeControlsCancellation(lifetime: ChidoriActionLifetime, reload: Bool) async throws {
        var resume: CheckedContinuation<Void, Never>?
        var completed = false
        let (started, signal) = AsyncStream<Void>.makeStream()
        let action = ChidoriAction.asynchronous(title: "Save", lifetime: lifetime, onError: { _ in Issue.record("Unexpected error") }) { _ in
            await withCheckedContinuation { resume = $0; signal.yield(()) }
            try Task.checkCancellation()
            completed = true
        }
        let menu = makeController(action)
        menu.executeAction(IndexPath(row: 0, section: 0))
        let task = try #require(menu.actionTask)
        var iterator = started.makeAsyncIterator()
        await iterator.next()

        if reload { menu.reload() } else { menu.endPresentationTree() }
        #expect(task.isCancelled == (lifetime == .menu))
        if reload && lifetime == .independent {
            #expect(menu.dataSource.flatMap(\.contents).first?.isLoading == true)
            #expect(menu.dataSource.flatMap(\.contents).first?.isDisabled == true)
        }
        resume?.resume()
        await task.value

        #expect(completed == (lifetime == .independent))
        #expect(menu.failedActionID == nil)
        #expect(!menu.isExecutingAction)
        if reload { #expect(menu.dataSource.flatMap(\.contents).first?.isLoading == false) }
    }

    @Test func independentFailureReportsOnceAfterMenuIsReleased() async throws {
        var resume: CheckedContinuation<Void, Never>?
        var errors = 0
        let (started, signal) = AsyncStream<Void>.makeStream()
        let action = ChidoriAction.asynchronous(title: "Export", lifetime: .independent, onError: { _ in errors += 1 }) { _ in
            await withCheckedContinuation { resume = $0; signal.yield(()) }
            throw CocoaError(.fileWriteUnknown)
        }
        var menu: ChidoriMenu? = makeController(action)
        let releasedMenu = { [weak menu] in menu }
        menu?.executeAction(IndexPath(row: 0, section: 0))
        let task = try #require(menu?.actionTask)
        var iterator = started.makeAsyncIterator()
        await iterator.next()

        menu?.endPresentationTree()
        menu = nil
        #expect(releasedMenu() == nil)
        #expect(!task.isCancelled)
        resume?.resume()
        await task.value
        #expect(errors == 1)
    }

    @Test func explicitCancellationIsQuietAndAllowsRetry() async throws {
        let action = ChidoriAction.asynchronous(title: "Export", lifetime: .independent,
                                               onError: { _ in Issue.record("Cancellation is not an error") }) { _ in
            try await Task.sleep(for: .seconds(30))
        }
        let menu = makeController(action)
        menu.executeAction(IndexPath(row: 0, section: 0))
        let task = try #require(menu.actionTask)
        ChidoriAction.cancel(action)
        await task.value
        #expect(task.isCancelled)
        #expect(menu.failedActionID == nil)
        #expect(!menu.isExecutingAction)
        #expect(ChidoriAction.operation(for: action)?.isRunning == false)
        menu.executeAction(IndexPath(row: 0, section: 0))
        let retry = try #require(menu.actionTask)
        ChidoriAction.cancel(action)
        await retry.value
        #expect(retry.isCancelled)
    }

    @Test func ordinaryActionDoesNotAcquireAsyncBehaviorFromMatchingIdentifier() {
        let identifier = UIAction.Identifier("save")
        let managed = ChidoriAction.asynchronous(title: "Managed", identifier: identifier, onError: { _ in }) { _ in }
        var calls = 0
        let ordinary = UIAction(title: "Ordinary", identifier: identifier) { _ in calls += 1 }
        #expect(ChidoriAction.operation(for: managed) != nil)
        #expect(ChidoriAction.operation(for: ordinary) == nil)
        makeController(ordinary).executeAction(IndexPath(row: 0, section: 0))
        #expect(calls == 1)
    }

    @Test func copiesPreservePropertiesAndWorkWithoutOriginal() async throws {
        var calls = 0
        var original: UIAction? = ChidoriAction.asynchronous(title: "Save", identifier: .init("save"),
                                                            state: .mixed, lifetime: .independent, onError: { _ in }) { _ in calls += 1 }
        original?.subtitle = "Current document"
        original?.discoverabilityTitle = "Save the current document"
        original?.accessibilityIdentifier = "save-document"
        original?.selectedImage = UIImage(systemName: "checkmark")
        let copy = try #require(original?.copy() as? UIAction)
        original = nil
        let secondCopy = try #require(copy.copy() as? UIAction)
        #expect(secondCopy.subtitle == "Current document")
        #expect(secondCopy.discoverabilityTitle == "Save the current document")
        #expect(secondCopy.accessibilityIdentifier == "save-document")
        #expect(secondCopy.selectedImage != nil)
        #expect(secondCopy.state == .mixed)
        #expect(secondCopy.attributes.contains(.keepsMenuPresented))
        secondCopy.execute()
        await ChidoriAction.operation(for: secondCopy)?.task?.value
        #expect(calls == 1)
    }

    @Test func keepOpenOptionAndMutableAttributesAgree() async {
        let action = ChidoriAction.asynchronous(title: "Save", attributes: .keepsMenuPresented,
                                               keepsMenuPresented: false, onError: { _ in }) { _ in }
        #expect(!action.attributes.contains(.keepsMenuPresented))
        action.attributes.insert(.keepsMenuPresented)
        let menu = makeController(action)
        menu.executeAction(IndexPath(row: 0, section: 0))
        await menu.actionTask?.value
        #expect(!menu.hasEndedPresentation)
    }

    private func makeController(_ action: UIAction) -> ChidoriMenu {
        let menu = ChidoriMenu(menu: UIMenu(children: [action]), anchorPoint: .zero)
        menu.loadViewIfNeeded()
        return menu
    }
}
