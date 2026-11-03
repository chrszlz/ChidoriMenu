//
//  GlassPresentationTests.swift
//  ChidoriMenuTests
//
//  Created by Chris Zelazo on 11/3/26.
//

#if !targetEnvironment(macCatalyst)
import Testing
import UIKit
@testable import ChidoriMenu

@Suite(.serialized)
@MainActor
struct GlassPresentationTests {
    @Test func embeddedGlassKeepsSubmenuPresentationOnItsMenu() throws {
        guard #available(iOS 26.0, *) else { return }
        let previous = ChidoriMenuConfiguration.prefersLiquidGlass
        defer { ChidoriMenuConfiguration.prefersLiquidGlass = previous }
        ChidoriMenuConfiguration.prefersLiquidGlass = true
        let menu = ChidoriMenu(menu: UIMenu(children: [UIAction(title: "Row") { _ in }]), anchorPoint: .zero)
        menu.loadViewIfNeeded()
        menu.updateBackgroundMaterial(reduceTransparency: false)
        let host = try #require(menu.swiftUIGlassHost)

        #expect(host.view.parentViewController === host)
        #expect(host.view.menuPresentationController === menu)

        let ordinaryParent = UIViewController()
        let ordinaryChild = UIViewController()
        ordinaryParent.addChild(ordinaryChild)
        ordinaryParent.view.addSubview(ordinaryChild.view)
        ordinaryChild.didMove(toParent: ordinaryParent)
        #expect(ordinaryChild.view.menuPresentationController === ordinaryChild)
    }

    @Test func liveTableSurvivesReloadAndMaterialChanges() throws {
        guard #available(iOS 26.0, *) else { return }
        let previous = ChidoriMenuConfiguration.prefersLiquidGlass
        defer { ChidoriMenuConfiguration.prefersLiquidGlass = previous }
        ChidoriMenuConfiguration.prefersLiquidGlass = true
        let menu = ChidoriMenu(menu: UIMenu(children: [UIAction(title: "Original") { _ in }]), anchorPoint: .zero)
        menu.loadViewIfNeeded()
        menu.updateBackgroundMaterial(reduceTransparency: false)
        menu.view.frame = CGRect(x: 0, y: 0, width: 280, height: 240)
        menu.view.layoutIfNeeded()
        let table = menu.tableView
        let originalHost = try #require(menu.swiftUIGlassHost)

        menu.reload(menu: UIMenu(children: [UIAction(title: "Updated") { _ in }, UIAction(title: "Added") { _ in }]))
        menu.view.layoutIfNeeded()

        #expect(menu.tableView === table)
        #expect(table.delegate === menu)
        #expect(table.superview === originalHost.tableContainer)
        #expect(table.bounds.size == menu.view.bounds.size)
        #expect(menu.dataSource.flatMap(\.contents).count == 2)
        #expect(originalHost.state.size == menu.view.bounds.size)

        menu.updateBackgroundMaterial(reduceTransparency: true)
        #expect(menu.swiftUIGlassHost == nil)
        #expect(table.superview === menu.backgroundView)
        menu.updateBackgroundMaterial(reduceTransparency: false)
        menu.view.layoutIfNeeded()
        let replacementHost = try #require(menu.swiftUIGlassHost)
        #expect(replacementHost !== originalHost)
        #expect(table.superview === replacementHost.tableContainer)
        #expect(menu.dataSource.flatMap(\.contents).count == 2)
    }

    @Test func removingGlassCompletesPendingTransitionOnlyOnce() throws {
        guard #available(iOS 26.0, *) else { return }
        let previous = ChidoriMenuConfiguration.prefersLiquidGlass
        defer { ChidoriMenuConfiguration.prefersLiquidGlass = previous }
        ChidoriMenuConfiguration.prefersLiquidGlass = true
        let menu = ChidoriMenu(menu: UIMenu(children: [UIAction(title: "Row") { _ in }]), anchorPoint: .zero)
        menu.loadViewIfNeeded()
        menu.updateBackgroundMaterial(reduceTransparency: false)
        let host = try #require(menu.swiftUIGlassHost)
        var completionCount = 0
        host.setExpanded(false) { completionCount += 1 }

        menu.updateBackgroundMaterial(reduceTransparency: true)
        host.finishPendingTransition()

        #expect(completionCount == 1)
        #expect(menu.tableView.superview === menu.backgroundView)
    }
}
#endif
