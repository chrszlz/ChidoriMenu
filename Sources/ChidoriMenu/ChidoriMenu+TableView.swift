//
//  ChidoriMenu+TableView.swift
//  ChidoriMenu
//
//  Created by 秋星桥 on 1/19/25.
//

import UIKit

extension ChidoriMenu: UITableViewDelegate, UITableViewDataSource {
    public func scrollViewDidScroll(_: UIScrollView) {
        updateHoverAppearance()
    }

    func section(at indexPath: IndexPath) -> MenuSection? {
        section(at: indexPath.section)
    }

    func section(at index: Int) -> MenuSection? {
        guard dataSource.indices.contains(index) else { return nil }
        return dataSource[index].section
    }

    func item(at indexPath: IndexPath) -> MenuContent? {
        guard dataSource.indices.contains(indexPath.section),
              dataSource[indexPath.section].contents.indices.contains(indexPath.row) else { return nil }
        return dataSource[indexPath.section].contents[indexPath.row]
    }

    public func numberOfSections(in _: UITableView) -> Int {
        dataSource.count
    }

    public func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        dataSource[section].contents.count
    }

    public func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        cell(forRowAtIndex: indexPath, dataSource: dataSource) ?? UITableViewCell()
    }

    func cell(forRowAtIndex indexPath: IndexPath, dataSource _: DataSourceContents) -> UITableViewCell? {
        guard let section = section(at: indexPath),
              let item = item(at: indexPath)
        else { return nil }
        let cell = tableView.dequeueReusableCell(
            withIdentifier: String(describing: Cell.self),
            for: indexPath
        ) as! Cell
        cell.sectionHasAnyIcon = section.hasAnyIcon
        cell.menuHasAnyState = menuHasAnyState
        cell.title = item.title
        cell.subtitle = item.subtitle
        cell.showsSubmenu = item.isSubmenu
        cell.icon = item.image
        cell.isDestructive = item.attributes.contains(.destructive)
        cell.isDisabled = item.isDisabled
        cell.state = item.state
        cell.isLoading = item.isLoading
        return cell
    }

    public func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        if section == tableView.numberOfSections - 1 { return nil }
        let footerView = UIView(frame: .zero)
        let line = UIView()
        line.backgroundColor = .label.withAlphaComponent(0.14)
        line.translatesAutoresizingMaskIntoConstraints = false
        footerView.addSubview(line)
        NSLayoutConstraint.activate([
            line.leadingAnchor.constraint(equalTo: footerView.leadingAnchor, constant: MenuLayout.horizontalPadding - 4),
            line.trailingAnchor.constraint(equalTo: footerView.trailingAnchor, constant: -MenuLayout.horizontalPadding + 4),
            line.centerYAnchor.constraint(equalTo: footerView.centerYAnchor),
            line.heightAnchor.constraint(equalToConstant: 1 / max(1, traitCollection.displayScale)),
        ])
        return footerView
    }

    public func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        if section == tableView.numberOfSections - 1 { return 0 }
        return MenuLayout.sectionSpacing
    }

    public func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard let item = item(at: indexPath), !item.isDisabled else {
            tableView.deselectRow(at: indexPath, animated: false)
            return
        }
        executeAction(indexPath)
    }

    public func tableView(_: UITableView, willSelectRowAt indexPath: IndexPath) -> IndexPath? {
        item(at: indexPath)?.isDisabled == false ? indexPath : nil
    }

    public func tableView(_: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        guard let item = item(at: indexPath),
              let section = section(at: indexPath)
        else {
            return UITableView.automaticDimension
        }

        let availableTextWidth = MenuLayout.textWidth(
            menuWidth: width, hasIcon: section.hasAnyIcon,
            hasStates: menuHasAnyState, hasSubmenu: item.isSubmenu
        )
        func height(_ text: String, font: UIFont) -> CGFloat {
            (text as NSString).boundingRect(
                with: CGSize(width: availableTextWidth, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: font], context: nil
            ).height.rounded(.up)
        }
        let titleHeight = height(item.title, font: MenuLayout.titleFont(compatibleWith: traitCollection))
        let subtitleHeight = item.subtitle.flatMap { $0.isEmpty ? nil : height($0, font: MenuLayout.subtitleFont(compatibleWith: traitCollection)) } ?? 0
        return max(titleHeight + subtitleHeight + MenuLayout.verticalPadding * 2, MenuLayout.minRowHeight)
    }

    func updateMenuContainerFrame() {
        tableView.layoutIfNeeded()

        let measuredHeight = tableView.contentSize.height.rounded(.up)
        let menuWidth = width

        let applySize: (CGSize) -> Void = { size in
            self.view.bounds.size = size
            self.view.setNeedsLayout()
            self.view.layoutIfNeeded()
        }

        guard let controller = presentationController as? ChidoriPresentationController else {
            applySize(.init(width: menuWidth, height: measuredHeight))
            return
        }

        guard let containerView = controller.containerView else {
            applySize(.init(width: menuWidth, height: measuredHeight))
            return
        }

        let safeArea = containerView.safeAreaInsets
        let maximumHeight = max(
            MenuLayout.minRowHeight,
            containerView.bounds.height
                - controller.minimalEdgeInset * 2
                - safeArea.top
                - safeArea.bottom
        )
        let clampedHeight = min(measuredHeight, maximumHeight)

        applySize(.init(width: menuWidth, height: clampedHeight))

        let newFrame = controller.frameOfPresentedViewInContainerView
        view.bounds.size = newFrame.size
        view.center = CGPoint(x: newFrame.midX, y: newFrame.midY)
        anchor(to: newFrame)

        containerView.setNeedsLayout()
        containerView.layoutIfNeeded()
    }

    public func tableView(_: UITableView, heightForHeaderInSection sectionIndex: Int) -> CGFloat {
        guard let section = section(at: sectionIndex) else {
            return 0
        }
        if section.title.isEmpty { return 0 }
        let textWidth = MenuLayout.textWidth(menuWidth: width, hasIcon: false,
                                             hasStates: menuHasAnyState, hasSubmenu: false)
        let height = (section.title as NSString).boundingRect(
            with: CGSize(width: textWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: UIFont.preferredFont(forTextStyle: .footnote)], context: nil
        ).height.rounded(.up)
        return height + 8
    }

    public func tableView(_: UITableView, viewForHeaderInSection sectionIndex: Int) -> UIView? {
        guard let section = section(at: sectionIndex) else {
            return nil
        }
        if section.title.isEmpty { return nil }
        let cell = HeaderCell()
        cell.titleLabel.text = section.title
        cell.menuHasAnyState = menuHasAnyState
        return cell
    }
}
