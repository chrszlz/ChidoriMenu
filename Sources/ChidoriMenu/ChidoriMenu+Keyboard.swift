//
//  ChidoriMenu+Keyboard.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 10/28/26.
//

import UIKit

extension ChidoriMenu {
    public override var keyCommands: [UIKeyCommand]? {
        let rtl = view.effectiveUserInterfaceLayoutDirection == .rightToLeft
        var commands = [
            UIKeyCommand(input: UIKeyCommand.inputUpArrow, modifierFlags: [], action: #selector(selectPreviousRow)),
            UIKeyCommand(input: UIKeyCommand.inputDownArrow, modifierFlags: [], action: #selector(selectNextRow)),
            UIKeyCommand(input: "\r", modifierFlags: [], action: #selector(activateSelectedRow)),
            UIKeyCommand(input: " ", modifierFlags: [], action: #selector(activateSelectedRow)),
            UIKeyCommand(input: rtl ? UIKeyCommand.inputLeftArrow : UIKeyCommand.inputRightArrow,
                         modifierFlags: [], action: #selector(openSelectedSubmenu)),
            UIKeyCommand(input: rtl ? UIKeyCommand.inputRightArrow : UIKeyCommand.inputLeftArrow,
                         modifierFlags: [], action: #selector(closeSubmenu)),
            UIKeyCommand(input: UIKeyCommand.inputEscape, modifierFlags: [], action: #selector(escapePressed)),
        ]
        for item in dataSource.flatMap(\.contents) where !item.isDisabled {
            guard case let .command(command) = item.content,
                  let key = command as? UIKeyCommand, let input = key.input else { continue }
            commands.append(UIKeyCommand(input: input, modifierFlags: key.modifierFlags,
                                         action: #selector(performMenuKeyCommand(_:))))
        }
        commands.forEach { $0.wantsPriorityOverSystemBehavior = true }
        return commands
    }

    @objc func selectNextRow() { moveSelection(by: 1) }
    @objc func selectPreviousRow() { moveSelection(by: -1) }

    func moveSelection(by delta: Int) {
        clearHoverSelection()
        let rows = dataSource.indices.flatMap { section in
            dataSource[section].contents.indices.compactMap { row -> IndexPath? in
                dataSource[section].contents[row].isDisabled ? nil : IndexPath(row: row, section: section)
            }
        }
        guard !rows.isEmpty else { return }
        let current = tableView.indexPathForSelectedRow.flatMap { rows.firstIndex(of: $0) }
        let next = current.map { ($0 + delta + rows.count) % rows.count } ?? (delta > 0 ? 0 : rows.count - 1)
        tableView.selectRow(at: rows[next], animated: false, scrollPosition: .none)
        tableView.scrollToRow(at: rows[next], at: .none, animated: false)
    }

    @objc func activateSelectedRow() {
        guard let selected = tableView.indexPathForSelectedRow else { return }
        executeAction(selected)
    }

    @objc private func performMenuKeyCommand(_ sender: UIKeyCommand) {
        for section in dataSource.indices {
            for row in dataSource[section].contents.indices {
                let item = dataSource[section].contents[row]
                guard !item.isDisabled, case let .command(command) = item.content,
                      let key = command as? UIKeyCommand,
                      key.input == sender.input, key.modifierFlags == sender.modifierFlags else { continue }
                let indexPath = IndexPath(row: row, section: section)
                tableView.scrollToRow(at: indexPath, at: .none, animated: false)
                tableView.layoutIfNeeded()
                executeAction(indexPath)
                return
            }
        }
    }

    @objc private func openSelectedSubmenu() {
        guard let selected = tableView.indexPathForSelectedRow, item(at: selected)?.isSubmenu == true else { return }
        executeAction(selected)
    }

    @objc private func closeSubmenu() {
        guard let parent = presentingViewController as? ChidoriMenu else { return }
        dismiss(animated: true) { parent.becomeFirstResponder() }
    }
}
