//
//  ChidoriMenu+Cell.swift
//  Chidori
//
//  Created by Christian Selig on 2021-02-16.
//

import UIKit

extension ChidoriMenu {
    class Cell: UITableViewCell {
        var title: String = "" {
            didSet { titleLabel.text = title; updateAccessibility(); setNeedsLayout() }
        }

        var subtitle: String? {
            didSet { subtitleLabel.text = subtitle; updateAccessibility(); setNeedsLayout() }
        }

        var isDestructive = false {
            didSet { updateAppearance() }
        }

        var isDisabled = false {
            didSet { updateAppearance() }
        }

        var isHovered = false {
            didSet { updateAppearance() }
        }

        var isLoading = false {
            didSet {
                isLoading ? activityIndicator.startAnimating() : activityIndicator.stopAnimating()
                iconView.isHidden = isLoading || icon == nil
                updateAccessibility()
            }
        }

        var icon: UIImage? {
            didSet {
                iconView.image = icon
                iconView.isHidden = icon == nil
                setNeedsLayout()
            }
        }

        var state: UIMenuElement.State = .off {
            didSet {
                stateView.image = switch state {
                case .on: UIImage(systemName: "checkmark")
                case .mixed: UIImage(systemName: "minus")
                default: nil
                }
                updateAppearance()
            }
        }

        var showsSubmenu = false {
            didSet { trailingIconView.isHidden = !showsSubmenu; updateAccessibility(); setNeedsLayout() }
        }
        var sectionHasAnyIcon = false
        var menuHasAnyState = false

        let iconView = UIImageView()
        let titleLabel = UILabel()
        let subtitleLabel = UILabel()
        let trailingIconView = UIImageView(image: UIImage(systemName: "chevron.right"))
        private let stateView = UIImageView()
        private let highlightView = UIView()
        private let activityIndicator = UIActivityIndicatorView(style: .medium)

        override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
            super.init(style: style, reuseIdentifier: reuseIdentifier)
            backgroundColor = .clear
            selectionStyle = .none
            isAccessibilityElement = true
            preservesSuperviewLayoutMargins = false
            layoutMargins = .zero

            highlightView.isUserInteractionEnabled = false
            highlightView.layer.cornerRadius = MenuLayout.highlightRadius
            highlightView.layer.cornerCurve = .continuous
            contentView.addSubview(highlightView)
            activityIndicator.hidesWhenStopped = true
            contentView.addSubview(activityIndicator)

            for imageView in [iconView, stateView, trailingIconView] {
                imageView.contentMode = .scaleAspectFit
                contentView.addSubview(imageView)
            }
            stateView.preferredSymbolConfiguration = .init(textStyle: .footnote, scale: .small)
            trailingIconView.preferredSymbolConfiguration = .init(textStyle: .footnote, scale: .small)
            trailingIconView.isHidden = true

            updateFonts()
            registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (cell: Cell, _: UITraitCollection) in
                cell.updateFonts()
                cell.setNeedsLayout()
            }
            for label in [titleLabel, subtitleLabel] {
                label.numberOfLines = 0
                label.adjustsFontForContentSizeCategory = true
                label.textAlignment = .natural
                contentView.addSubview(label)
            }
            updateAppearance()
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) { fatalError() }

        override func prepareForReuse() {
            super.prepareForReuse()
            isHovered = false
            isLoading = false
            subtitle = nil
        }

        override func setSelected(_ selected: Bool, animated: Bool) {
            super.setSelected(selected, animated: animated)
            updateAppearance()
        }

        override func setHighlighted(_ highlighted: Bool, animated: Bool) {
            super.setHighlighted(highlighted, animated: animated)
            updateAppearance()
        }

        override func tintColorDidChange() {
            super.tintColorDidChange()
            updateAppearance()
        }

        private func updateFonts() {
            titleLabel.font = MenuLayout.titleFont(compatibleWith: traitCollection)
            subtitleLabel.font = MenuLayout.subtitleFont(compatibleWith: traitCollection)
        }

        private func updateAccessibility() {
            accessibilityLabel = [title, subtitle].compactMap { $0 }.joined(separator: ", ")
            accessibilityTraits = [.button]
            if isDisabled { accessibilityTraits.insert(.notEnabled) }
            if state == .on { accessibilityTraits.insert(.selected) }
            var values: [String] = []
            if state == .mixed { values.append(NSLocalizedString("Mixed", comment: "Mixed menu item state")) }
            if isLoading { values.append(NSLocalizedString("In progress", comment: "Menu action is running")) }
            accessibilityValue = values.isEmpty ? nil : values.joined(separator: ", ")
            accessibilityHint = showsSubmenu ? NSLocalizedString("Opens submenu", comment: "Submenu accessibility hint") : nil
        }

        private func updateAppearance() {
            let active = !isDisabled && (isHovered || isHighlighted || isSelected)
            let foreground: UIColor
            #if targetEnvironment(macCatalyst)
                // AppKit menus use the selection accent, including destructive rows.
                let isCovered = tintAdjustmentMode == .dimmed
                foreground = active && !isCovered ? .white : .label
                highlightView.backgroundColor = isCovered ? .tertiarySystemFill : ChidoriMenuConfiguration.accentColor
            #else
                foreground = isDestructive ? .systemRed : .label
                highlightView.backgroundColor = .tertiarySystemFill
            #endif
            highlightView.isHidden = !active
            titleLabel.textColor = foreground
            subtitleLabel.textColor = active ? foreground : .secondaryLabel
            for imageView in [iconView, stateView, trailingIconView] {
                imageView.tintColor = foreground
            }
            contentView.alpha = isDisabled ? 0.35 : 1
            updateAccessibility()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            let bounds = contentView.bounds
            let rtl = effectiveUserInterfaceLayoutDirection == .rightToLeft
            func frame(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> CGRect {
                CGRect(x: rtl ? bounds.width - x - width : x, y: y, width: width, height: height)
            }
            highlightView.frame = bounds.insetBy(dx: MenuLayout.highlightInset, dy: 0)
            let stateSpace = menuHasAnyState ? MenuLayout.stateColumnWidth : 0
            iconView.frame = frame(
                x: MenuLayout.horizontalPadding + stateSpace,
                y: (bounds.height - MenuLayout.iconSize) / 2,
                width: MenuLayout.iconSize, height: MenuLayout.iconSize
            )
            activityIndicator.center = iconView.center
            stateView.frame = frame(
                x: MenuLayout.horizontalPadding + stateSpace - MenuLayout.accessorySize - 8,
                y: (bounds.height - MenuLayout.accessorySize) / 2,
                width: MenuLayout.accessorySize, height: MenuLayout.accessorySize
            )
            trailingIconView.frame = frame(
                x: bounds.width - MenuLayout.horizontalPadding - MenuLayout.accessorySize,
                y: (bounds.height - MenuLayout.accessorySize) / 2,
                width: MenuLayout.accessorySize, height: MenuLayout.accessorySize
            )
            trailingIconView.transform = CGAffineTransform(scaleX: rtl ? -1 : 1, y: 1)
            let x = MenuLayout.titleLeading(hasIcon: sectionHasAnyIcon, hasStates: menuHasAnyState)
            let width = MenuLayout.textWidth(menuWidth: bounds.width, hasIcon: sectionHasAnyIcon,
                                            hasStates: menuHasAnyState, hasSubmenu: showsSubmenu)
            let size = CGSize(width: width, height: .greatestFiniteMagnitude)
            let titleHeight = titleLabel.sizeThatFits(size).height
            let subtitleHeight = subtitle?.isEmpty == false ? subtitleLabel.sizeThatFits(size).height : 0
            let y = (bounds.height - titleHeight - subtitleHeight) / 2
            titleLabel.frame = frame(x: x, y: y, width: width, height: titleHeight)
            subtitleLabel.frame = frame(x: x, y: y + titleHeight, width: width, height: subtitleHeight)
        }
    }
}
