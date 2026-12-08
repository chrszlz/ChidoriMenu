//
//  MenuContent.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 10/28/26.
//

import UIKit

extension ChidoriMenu {
    @MainActor
    struct MenuContent {
        enum Content {
            case action(UIAction)
            case command(UICommand)
            case submenu(UIMenu)
            case deferred(DeferredMenuRequest)
            case unavailable(String)
        }

        let content: Content
        var selectionGroup: UIMenu?
        var isInteractionBlocked = false
        var isRunningAction = false
        var actionFailed = false
        var commandIsAvailable = true

        var element: UIMenuElement? {
            switch content {
            case let .action(action): return action
            case let .command(command): return command
            case let .submenu(menu): return menu
            default: return nil
            }
        }

        var identifier: AnyHashable? {
            switch content {
            case let .action(action): return "action:" + action.identifier.rawValue
            case let .submenu(menu): return "menu:" + menu.identifier.rawValue
            case let .command(command): return ObjectIdentifier(command)
            case let .deferred(request): return ObjectIdentifier(request)
            case .unavailable: return nil
            }
        }

        var title: String {
            if let element { return element.title }
            switch content {
            case let .deferred(request):
                if case .failed = request.state {
                    return NSLocalizedString("Unable to Load — Try Again", comment: "Retry menu loading")
                }
                return NSLocalizedString("Loading…", comment: "Menu loading")
            case let .unavailable(message): return message
            default: return ""
            }
        }

        var subtitle: String? {
            if actionFailed { return NSLocalizedString("Couldn't complete. Try again.", comment: "Menu action error") }
            return element?.subtitle
        }

        var image: UIImage? {
            if isRunningAction { return UIImage(systemName: "arrow.clockwise") }
            if case .deferred = content { return UIImage(systemName: "arrow.clockwise") }
            return element?.image
        }

        var isSubmenu: Bool {
            if case .submenu = content { return true }
            return false
        }

        var isLoading: Bool {
            if isRunningAction { return true }
            guard case let .deferred(request) = content else { return false }
            switch request.state {
            case .idle, .loading: return true
            default: return false
            }
        }

        var attributes: UIMenuElement.Attributes {
            switch content {
            case let .action(action): return action.attributes
            case let .command(command): return command.attributes
            case .deferred: return isLoading ? .disabled : []
            case .unavailable: return .disabled
            case let .submenu(menu): return menu.options.contains(.destructive) ? .destructive : []
            }
        }

        var isDisabled: Bool { isInteractionBlocked || isRunningAction || !commandIsAvailable || attributes.contains(.disabled) }

        var keepsMenuPresented: Bool {
            attributes.contains(.keepsMenuPresented)
        }

        var state: UIMenuElement.State {
            switch content {
            case let .action(action): return action.state
            case let .command(command): return command.state
            default: return .off
            }
        }
    }
}

extension UIAction {
    var chidoriKeepsMenuPresented: Bool {
        attributes.contains(.keepsMenuPresented)
    }
}
