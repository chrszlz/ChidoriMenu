//
//  ChidoriMenu+Accessibility.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 11/3/26.
//

import UIKit

extension ChidoriMenu {
    func accessibilityFocusedRow() -> IndexPath? {
        guard UIAccessibility.isVoiceOverRunning,
              let cell = UIAccessibility.focusedElement(using: .notificationVoiceOver) as? Cell else { return nil }
        return tableView.indexPath(for: cell)
    }

    /// Keep the same item, or the nearest replacement when a loading/removed row disappears.
    func accessibilityReplacementRow(identifier: AnyHashable?, previousRow: IndexPath) -> IndexPath? {
        let rows = dataSource.indices.flatMap { section in
            dataSource[section].contents.indices.map { IndexPath(row: $0, section: section) }
        }
        if let identifier, let match = rows.first(where: { item(at: $0)?.identifier == identifier }) { return match }
        return rows.first(where: { $0 >= previousRow }) ?? rows.last
    }

    func restoreAccessibilityFocus(identifier: AnyHashable?, previousRow: IndexPath) {
        guard view.window != nil, presentedViewController == nil, !hasEndedPresentation,
              let row = accessibilityReplacementRow(identifier: identifier, previousRow: previousRow) else { return }
        tableView.scrollToRow(at: row, at: .none, animated: false)
        tableView.layoutIfNeeded()
        UIAccessibility.post(notification: .layoutChanged, argument: tableView.cellForRow(at: row))
    }
}
