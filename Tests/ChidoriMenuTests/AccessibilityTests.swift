//
//  AccessibilityTests.swift
//  ChidoriMenuTests
//
//  Created by Chris Zelazo on 11/3/26.
//

import Testing
import UIKit
@testable import ChidoriMenu

@Suite(.serialized)
@MainActor
struct AccessibilityTests {
    @Test func rowsExposeUpdatedStateWithoutWaitingForLayout() {
        let cell = ChidoriMenu.Cell(style: .default, reuseIdentifier: nil)
        cell.title = "Export"
        cell.subtitle = "Selection"
        cell.state = .mixed
        cell.isDisabled = true
        cell.isLoading = true
        #expect(cell.accessibilityLabel == "Export, Selection")
        #expect(cell.accessibilityValue == "Mixed, In progress")
        #expect(cell.accessibilityTraits.contains(.notEnabled))
        cell.isLoading = false
        cell.isDisabled = false
        cell.state = .on
        cell.showsSubmenu = true
        #expect(cell.accessibilityValue == nil)
        #expect(cell.accessibilityTraits.contains(.selected))
        #expect(!cell.accessibilityTraits.contains(.notEnabled))
        #expect(cell.accessibilityHint == "Opens submenu")
        #expect(ChidoriMenu.HeaderCell().titleLabel.accessibilityTraits.contains(.header))
    }

    @Test func focusFollowsIdentityAndFallsBackWhenAnItemDisappears() {
        let first = UIAction(title: "First") { _ in }
        let second = UIAction(title: "Second") { _ in }
        let menu = ChidoriMenu(menu: UIMenu(children: [first, second]), anchorPoint: .zero)
        menu.loadViewIfNeeded()
        let id = menu.item(at: IndexPath(row: 1, section: 0))?.identifier
        menu.reload(menu: UIMenu(children: [second, first]))
        #expect(menu.accessibilityReplacementRow(identifier: id, previousRow: IndexPath(row: 1, section: 0)) == IndexPath(row: 0, section: 0))
        menu.reload(menu: UIMenu(children: [first]))
        #expect(menu.accessibilityReplacementRow(identifier: id, previousRow: IndexPath(row: 1, section: 0)) == IndexPath(row: 0, section: 0))
        menu.reload(menu: UIMenu(children: []))
        #expect(menu.accessibilityReplacementRow(identifier: id, previousRow: IndexPath(row: 0, section: 0)) == nil)
    }

    #if !targetEnvironment(macCatalyst)
    @Test func accessibilityTextSizesIncreaseMeasuredRowHeight() {
        let menu = ChidoriMenu(menu: UIMenu(children: [UIAction(title: "A long menu item with several words") { _ in }]), anchorPoint: .zero)
        menu.traitOverrides.preferredContentSizeCategory = .large
        menu.loadViewIfNeeded()
        let normal = menu.tableView(menu.tableView, heightForRowAt: IndexPath(row: 0, section: 0))
        menu.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        let large = menu.tableView(menu.tableView, heightForRowAt: IndexPath(row: 0, section: 0))
        #expect(large > normal)
        #expect(large.isFinite)
    }
    #endif

    @Test func rightToLeftLayoutMirrorsIconsAndText() {
        let cell = ChidoriMenu.Cell(style: .default, reuseIdentifier: nil)
        cell.title = "قائمة"
        cell.sectionHasAnyIcon = true
        cell.showsSubmenu = true
        cell.bounds = CGRect(x: 0, y: 0, width: 300, height: 70)
        cell.semanticContentAttribute = .forceLeftToRight
        cell.layoutIfNeeded()
        let leadingFrame = cell.iconView.frame
        cell.semanticContentAttribute = .forceRightToLeft
        cell.setNeedsLayout()
        cell.layoutIfNeeded()
        #expect(abs(cell.iconView.frame.minX - (300 - leadingFrame.maxX)) < 1)
        #expect(cell.trailingIconView.frame.maxX < cell.titleLabel.frame.minX)
        #expect(cell.titleLabel.frame.minX >= 0)
        #expect(cell.titleLabel.frame.maxX <= 300)
    }

    @Test func reducedTransparencyUsesOpaqueBackgroundAndPreservesTable() {
        let previous = ChidoriMenuConfiguration.backgroundColor
        defer { ChidoriMenuConfiguration.backgroundColor = previous }
        ChidoriMenuConfiguration.backgroundColor = .black.withAlphaComponent(0.1)
        let menu = ChidoriMenu(menu: UIMenu(children: [UIAction(title: "Row") { _ in }]), anchorPoint: .zero)
        menu.loadViewIfNeeded()
        menu.updateBackgroundMaterial(reduceTransparency: true)
        #expect(menu.tableView.superview === menu.backgroundView)
        #expect(menu.backgroundView.backgroundColor?.resolvedColor(with: menu.traitCollection).cgColor.alpha == 1)
        #expect(!menu.backgroundView.subviews.contains { $0 is UIVisualEffectView })
        #expect(menu.dataSource.flatMap(\.contents).count == 1)
    }

    @Test func accessibilityEscapeEndsTheMenu() {
        let menu = ChidoriMenu(menu: UIMenu(children: [UIAction(title: "Row") { _ in }]), anchorPoint: .zero)
        menu.loadViewIfNeeded()
        #expect(menu.view.accessibilityViewIsModal)
        #expect(menu.accessibilityPerformEscape())
        #expect(menu.hasEndedPresentation)
    }
}
