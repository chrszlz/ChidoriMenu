//
//  MenuBehaviorTests.swift
//  ChidoriMenuTests
//
//  Created by Chris Zelazo on 10/28/26.
//

import Testing
import UIKit
@testable import ChidoriMenu

@Suite(.serialized)
@MainActor
struct MenuBehaviorTests {
    @Test func publicDispatchPassesOriginalActionAndSender() {
        let sender = UIButton()
        var received: UIAction?
        var receivedSender: AnyObject?
        let action = UIAction(title: "Run") { action in
            received = action
            receivedSender = action.sender as AnyObject?
        }
        action.execute(sender: sender)
        #expect(received === action)
        #expect(receivedSender === sender)
    }

    @Test func inlineGroupsKeepTheirBoundariesAndOmitHiddenItems() {
        let controller = ChidoriMenu(menu: UIMenu(children: [
            UIAction(title: "Before") { _ in },
            UIMenu(options: .displayInline, children: [UIAction(title: "Inside") { _ in }]),
            UIAction(title: "After") { _ in },
            UIAction(title: "Hidden", attributes: .hidden) { _ in },
            UIMenu(title: "Empty", options: .displayInline, children: [
                UIAction(title: "Also hidden", attributes: .hidden) { _ in },
            ]),
        ]), anchorPoint: .zero)
        controller.loadViewIfNeeded()
        #expect(controller.dataSource.map { $0.contents.map(\.title) } == [["Before"], ["Inside"], ["After"]])
    }

    @Test func disabledAndStaleRowsCannotExecute() {
        var calls = 0
        let action = UIAction(title: "Disabled", attributes: .disabled) { _ in calls += 1 }
        let controller = makeController([action])
        controller.executeAction(IndexPath(row: 0, section: 0))
        controller.executeAction(IndexPath(row: 99, section: 0))
        controller.executeAction(IndexPath(row: 0, section: 99))
        #expect(calls == 0)
    }

    @Test func commandsAreRepresentedWithoutAssertions() {
        let command = UICommand(title: "Copy", action: #selector(UIResponderStandardEditActions.copy(_:)))
        let controller = makeController([command])
        #expect(controller.dataSource.flatMap(\.contents).map(\.title) == ["Copy"])
    }

    @Test @available(iOS 16.0, macCatalyst 16.0, *)
    func keepOpenRebuildsProviderAndResizesTheMenu() {
        var changed = false
        let action = UIAction(title: "Change", attributes: .keepsMenuPresented) { _ in changed = true }
        let controller = makeController([action])
        controller.menuProvider = {
            UIMenu(children: [UIAction(title: changed ? "A much longer replacement row title" : "Before") { _ in }])
        }
        let width = controller.width
        controller.executeAction(IndexPath(row: 0, section: 0))
        #expect(!controller.hasEndedPresentation)
        #expect(controller.dataSource.flatMap(\.contents).map(\.title) == ["A much longer replacement row title"])
        #expect(controller.width > width)
    }

    @Test @available(iOS 16.0, macCatalyst 16.0, *)
    func keepOpenReflectsStateAndHiddenChanges() {
        let action = UIAction(title: "Hide Me", attributes: .keepsMenuPresented) { action in
            action.attributes.insert(.hidden)
        }
        let controller = makeController([action, UIAction(title: "Remaining") { _ in }])
        controller.executeAction(IndexPath(row: 0, section: 0))
        #expect(controller.dataSource.flatMap(\.contents).map(\.title) == ["Remaining"])
    }

    @Test @available(iOS 16.0, macCatalyst 16.0, *)
    func singleSelectionUpdatesSiblingStatesBeforeExecuting() {
        let first = UIAction(title: "First", attributes: .keepsMenuPresented, state: .on) { _ in }
        var stateInHandler: UIMenuElement.State?
        let second = UIAction(title: "Second", attributes: .keepsMenuPresented) { stateInHandler = $0.state }
        let controller = ChidoriMenu(menu: UIMenu(options: .singleSelection, children: [first, second]), anchorPoint: .zero)
        controller.loadViewIfNeeded()
        controller.executeAction(IndexPath(row: 1, section: 0))
        #expect(first.state == .off)
        #expect(second.state == .on)
        #expect(stateInHandler == .on)
    }

    @Test func repeatedActivationExecutesDismissedActionOnlyOnce() {
        var calls = 0
        let controller = makeController([UIAction(title: "Once") { _ in calls += 1 }])
        controller.executeAction(IndexPath(row: 0, section: 0))
        controller.executeAction(IndexPath(row: 0, section: 0))
        #expect(calls == 1)
    }

    @Test func keyboardSelectionSkipsDisabledRowsAndWraps() {
        let controller = makeController([
            UIAction(title: "Unavailable", attributes: .disabled) { _ in },
            UIAction(title: "First") { _ in },
            UIAction(title: "Unavailable too", attributes: .disabled) { _ in },
            UIAction(title: "Last") { _ in },
        ])
        controller.selectNextRow()
        #expect(controller.tableView.indexPathForSelectedRow == IndexPath(row: 1, section: 0))
        controller.selectNextRow()
        #expect(controller.tableView.indexPathForSelectedRow == IndexPath(row: 3, section: 0))
        controller.selectNextRow()
        #expect(controller.tableView.indexPathForSelectedRow == IndexPath(row: 1, section: 0))
        controller.selectPreviousRow()
        #expect(controller.tableView.indexPathForSelectedRow == IndexPath(row: 3, section: 0))
    }

    @Test func keyboardActivationRunsTheSelectedAction() {
        var calls = 0
        let controller = makeController([UIAction(title: "Run") { _ in calls += 1 }])
        controller.selectNextRow()
        controller.activateSelectedRow()
        #expect(calls == 1)
    }

    @Test func suggestedWidthIsClampedAndRejectsInvalidValues() {
        let original = ChidoriMenuConfiguration.suggestedWidth
        defer { ChidoriMenuConfiguration.suggestedWidth = original }
        ChidoriMenuConfiguration.suggestedWidth = 10_000
        let controller = makeController([UIAction(title: "Content") { _ in }])
        #expect(controller.width <= 384)
        ChidoriMenuConfiguration.suggestedWidth = .nan
        controller.reload()
        #expect(controller.width.isFinite)
        #expect(controller.width > 0)
    }

    @Test func reloadPreservesSelectionByIdentifierRatherThanRowNumber() {
        let first = UIAction(title: "First") { _ in }
        let second = UIAction(title: "Second") { _ in }
        let controller = makeController([first, second])
        controller.selectPreviousRow()
        controller.reload(menu: UIMenu(children: [second, first]))
        #expect(controller.tableView.indexPathForSelectedRow == IndexPath(row: 0, section: 0))
        controller.reload(menu: UIMenu(children: [first]))
        #expect(controller.tableView.indexPathForSelectedRow == nil)
    }

    private func makeController(_ elements: [UIMenuElement]) -> ChidoriMenu {
        let controller = ChidoriMenu(menu: UIMenu(children: elements), anchorPoint: .zero)
        controller.loadViewIfNeeded()
        return controller
    }
}
