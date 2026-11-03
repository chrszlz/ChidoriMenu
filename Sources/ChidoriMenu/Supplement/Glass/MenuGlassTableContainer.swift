//
//  MenuGlassTableContainer.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 11/3/26.
//

#if !targetEnvironment(macCatalyst)
import UIKit

/// SwiftUI owns this wrapper; the menu continues to own its live table.
final class MenuGlassTableContainer: UIView {
    let tableView: UITableView

    init(tableView: UITableView) {
        self.tableView = tableView
        super.init(frame: .zero)
        backgroundColor = .clear
        layer.cornerRadius = MenuLayout.cornerRadius
        layer.cornerCurve = .continuous
        clipsToBounds = true
        addSubview(tableView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Reduce Transparency can move the table back to the UIKit background
        // before SwiftUI has finished removing this wrapper.
        if tableView.superview === self { tableView.frame = bounds }
    }
}
#endif
