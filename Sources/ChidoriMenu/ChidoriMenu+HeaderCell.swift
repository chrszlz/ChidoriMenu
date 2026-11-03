//
//  ChidoriMenu+HeaderCell.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 10/28/26.
//

import UIKit

extension ChidoriMenu {
    class HeaderCell: UIView {
        let titleLabel = UILabel()
        var menuHasAnyState = false

        init() {
            super.init(frame: .zero)
            titleLabel.font = .preferredFont(forTextStyle: .footnote)
            titleLabel.adjustsFontForContentSizeCategory = true
            titleLabel.numberOfLines = 0
            titleLabel.textColor = .secondaryLabel
            titleLabel.textAlignment = .natural
            titleLabel.accessibilityTraits.insert(.header)
            addSubview(titleLabel)
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) { fatalError() }

        override func layoutSubviews() {
            super.layoutSubviews()
            let leading = MenuLayout.titleLeading(hasIcon: false, hasStates: menuHasAnyState)
            let rtl = effectiveUserInterfaceLayoutDirection == .rightToLeft
            titleLabel.frame = CGRect(x: rtl ? MenuLayout.horizontalPadding : leading, y: 4,
                                     width: max(1, bounds.width - leading - MenuLayout.horizontalPadding),
                                     height: max(0, bounds.height - 8))
        }
    }
}
