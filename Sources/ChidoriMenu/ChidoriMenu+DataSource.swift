//
//  ChidoriMenu+DataSource.swift
//  ChidoriMenu
//
//  Created by 秋星桥 on 1/19/25.
//

import UIKit

extension ChidoriMenu {
    typealias DataSourceContents = [(section: MenuSection, contents: [MenuContent])]

    func updateDataSource() {
        guard !isUpdatingDataSource, !hasEndedPresentation else { return }
        isUpdatingDataSource = true
        defer { isUpdatingDataSource = false }
        let focusedRow = accessibilityFocusedRow()
        let focusedID = focusedRow.flatMap { item(at: $0)?.identifier }
        let selectedID = tableView.indexPathForSelectedRow.flatMap { item(at: $0)?.identifier }
        activeDeferredSources = []
        dataSource = flattenedContents(from: menu)
        for section in dataSource.indices {
            for row in dataSource[section].contents.indices {
                dataSource[section].contents[row].isInteractionBlocked = isExecutingAction
                if case let .action(action) = dataSource[section].contents[row].content {
                    dataSource[section].contents[row].isRunningAction = action.identifier == runningActionID
                        || ChidoriAction.operation(for: action)?.isRunning == true
                    dataSource[section].contents[row].actionFailed = action.identifier == failedActionID
                }
            }
            dataSource[section].section = MenuSection(title: dataSource[section].section.title,
                                                     hasAnyIcon: dataSource[section].contents.contains { $0.image != nil })
        }
        for key in Array(deferredRequests.keys) where !activeDeferredSources.contains(key) {
            if let entry = deferredRequests.removeValue(forKey: key) {
                entry.request.unsubscribe(entry.subscription)
            }
        }
        let offset = tableView.contentOffset
        resolvedWidth = nil
        tableView.reloadData()
        for selected in tableView.indexPathsForSelectedRows ?? [] {
            tableView.deselectRow(at: selected, animated: false)
        }
        if let selectedID {
            for section in dataSource.indices {
                if let row = dataSource[section].contents.firstIndex(where: { $0.identifier == selectedID && !$0.isDisabled }) {
                    tableView.selectRow(at: IndexPath(row: row, section: section), animated: false, scrollPosition: .none)
                    break
                }
            }
        }
        tableView.layoutIfNeeded()
        updateMenuContainerFrame()
        tableView.contentOffset.y = min(max(0, offset.y), max(0, tableView.contentSize.height - tableView.bounds.height))
        updateHoverAppearance()
        if let focusedRow { restoreAccessibilityFocus(identifier: focusedID, previousRow: focusedRow) }
    }

    func flattenedContents(from menu: UIMenu) -> DataSourceContents {
        var path = Set<ObjectIdentifier>()
        return flattenedContents(from: menu, path: &path)
    }

    private func flattenedContents(from menu: UIMenu, path: inout Set<ObjectIdentifier>) -> DataSourceContents {
        let identity = ObjectIdentifier(menu)
        guard path.insert(identity).inserted else { return [] }
        defer { path.remove(identity) }
        if let deferred = menu as? DeferredMenu {
            let resolved = legacyResolvedMenus[identity] ?? deferred.menuProvider()
            legacyResolvedMenus[identity] = resolved
            return flattenedContents(from: resolved, path: &path)
        }
        var result: DataSourceContents = []
        var title = menu.title
        var contents: [MenuContent] = []
        func commit() {
            guard !contents.isEmpty else { return }
            result.append((MenuSection(title: title, hasAnyIcon: contents.contains { $0.image != nil }), contents))
            title = ""
            contents = []
        }
        func append(_ elements: [UIMenuElement], path: inout Set<ObjectIdentifier>) {
            for element in elements {
                if let action = element as? UIAction {
                    guard !action.attributes.contains(.hidden) else { continue }
                    contents.append(MenuContent(content: .action(action), selectionGroup: menu))
                } else if let command = element as? UICommand {
                    let target = commandResponder?.target(forAction: command.action, withSender: command) as? UIResponder
                    target?.validate(command)
                    guard !command.attributes.contains(.hidden) else { continue }
                    contents.append(MenuContent(content: .command(command), selectionGroup: menu,
                                                commandIsAvailable: target != nil))
                } else if let deferred = element as? UIDeferredMenuElement {
                    guard let source = ChidoriDeferredMenu.source(for: deferred) else {
                        contents.append(MenuContent(content: .unavailable(NSLocalizedString("Deferred Menu Unavailable", comment: "Unregistered deferred menu"))))
                        continue
                    }
                    let identity = ObjectIdentifier(deferred)
                    guard path.insert(identity).inserted else { continue }
                    let request = request(for: source)
                    if case let .loaded(elements) = request.state {
                        append(elements, path: &path)
                    } else {
                        contents.append(MenuContent(content: .deferred(request)))
                    }
                    path.remove(identity)
                } else if let child = element as? UIMenu {
                    var child = child
                    if let deferred = child as? DeferredMenu {
                        let identity = ObjectIdentifier(deferred)
                        child = legacyResolvedMenus[identity] ?? deferred.menuProvider()
                        legacyResolvedMenus[identity] = child
                    }
                    if child.options.contains(.displayInline) {
                        commit()
                        result.append(contentsOf: flattenedContents(from: child, path: &path))
                    } else {
                        contents.append(MenuContent(content: .submenu(child)))
                    }
                }
            }
        }
        append(menu.children, path: &path)
        commit()
        return result
    }

    private func request(for source: DeferredMenuSource) -> DeferredMenuRequest {
        let id = ObjectIdentifier(source)
        activeDeferredSources.insert(id)
        if let entry = deferredRequests[id] { return entry.request }
        let request = source.makeRequest()
        let subscription = request.subscribe { [weak self] _ in
            guard let self, !self.isUpdatingDataSource, !self.hasEndedPresentation else { return }
            self.updateDataSource()
            self.dismissIfEmpty()
        }
        deferredRequests[id] = (source, request, subscription)
        return request
    }

    func cancelDeferredRequests(invalidatingCache: Bool = false) {
        for entry in deferredRequests.values {
            entry.request.unsubscribe(entry.subscription)
            if invalidatingCache { entry.source.invalidate() }
        }
        deferredRequests.removeAll()
    }

    func executeAction(_ indexPath: IndexPath, touchLocation: CGPoint? = nil) {
        guard !isExecutingAction, !hasEndedPresentation,
              let item = item(at: indexPath), !item.isDisabled,
              let cell = tableView.cellForRow(at: indexPath) else { return }
        if let haptic = ChidoriMenuConfiguration.hapticFeedback {
            UIImpactFeedbackGenerator(style: haptic).impactOccurred()
        }
        switch item.content {
        case let .deferred(request):
            request.retry()
        case .unavailable:
            break
        case let .submenu(menu):
            guard presentedViewController == nil, !isBeingPresented else { return }
            tableView.selectRow(at: indexPath, animated: false, scrollPosition: .none)
            let point = touchLocation.map { cell.convert($0, from: tableView) }
                ?? CGPoint(x: cell.bounds.midX, y: -MenuLayout.offsetY)
            if cell.present(menu: menu, anchorPoint: point) != nil {
                forEachMenuInStack { $0.menuStackScaleFactor -= MenuLayout.stackScaleFactor }
            }
        case let .action(action):
            applySingleSelection(item)
            if let operation = ChidoriAction.operation(for: action) {
                executeAsyncAction(action, operation: operation)
                return
            }
            perform(keepingMenuOpen: action.chidoriKeepsMenuPresented, cell: cell) { [actionSender] in
                action.execute(sender: actionSender)
            }
        case let .command(command):
            guard let target = commandResponder?.target(forAction: command.action, withSender: command) as? UIResponder else { return }
            target.validate(command)
            guard !command.attributes.contains(.disabled), !command.attributes.contains(.hidden) else { return }
            applySingleSelection(item)
            perform(keepingMenuOpen: item.keepsMenuPresented, cell: cell) {
                UIApplication.shared.sendAction(command.action, to: target, from: command, for: nil)
            }
        }
    }

    private func perform(keepingMenuOpen: Bool, cell: UITableViewCell, action: @escaping () -> Void) {
        isExecutingAction = true
        if keepingMenuOpen {
            action()
            isExecutingAction = false
            guard !hasEndedPresentation, !isBeingDismissed else { return }
            reload()
        } else {
            cell.setHighlighted(true, animated: false)
            // Cancelling every menu before dismissal prevents late async results resizing it mid-animation.
            dismissEntireMenu(completion: action)
        }
    }

    private func applySingleSelection(_ item: MenuContent) {
        guard item.selectionGroup?.options.contains(.singleSelection) == true else { return }
        for sibling in dataSource.flatMap(\.contents) where sibling.selectionGroup === item.selectionGroup {
            switch sibling.content {
            case let .action(action): action.state = sibling.element === item.element ? .on : .off
            case let .command(command): command.state = sibling.element === item.element ? .on : .off
            default: break
            }
        }
    }
}
