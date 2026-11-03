//
//  MenuComparisonViewController.swift
//  ChidoriMenuExample
//
//  Created by Chris Zelazo on 10/28/26.
//

import ChidoriMenu
import UIKit

/// Presents identical content through the system and Chidori renderers.
final class MenuComparisonViewController: UIViewController {
    private let specimenControl = UISegmentedControl(items: ["Selection", "States", "Long"])
    private let appearanceControl = UISegmentedControl(items: ["System", "Light", "Dark"])
    private let materialControl = UISegmentedControl(items: ["Regular Glass", "Clear Glass", "Solid"])
    private let nativeButton = UIButton(type: .system)
    private let chidoriButton = UIButton(type: .system)
    private let resultLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Native Comparison"
        view.backgroundColor = .systemGroupedBackground

        let explanation = UILabel()
        explanation.text = "Compare the same menu in the system and Chidori styles."
        explanation.font = .preferredFont(forTextStyle: .body)
        explanation.adjustsFontForContentSizeCategory = true
        explanation.numberOfLines = 0

        materialControl.selectedSegmentIndex = 0
        specimenControl.selectedSegmentIndex = 0
        specimenControl.addTarget(self, action: #selector(updateMenu), for: .valueChanged)
        appearanceControl.selectedSegmentIndex = 0
        appearanceControl.addTarget(self, action: #selector(updateAppearance), for: .valueChanged)

        var nativeConfiguration = UIButton.Configuration.gray()
        nativeConfiguration.title = "Native Menu"
        nativeConfiguration.image = UIImage(systemName: "menubar.rectangle")
        nativeConfiguration.imagePadding = 8
        nativeButton.configuration = nativeConfiguration
        nativeButton.showsMenuAsPrimaryAction = true

        var chidoriConfiguration = nativeConfiguration
        chidoriConfiguration.title = "Chidori Menu"
        chidoriButton.configuration = chidoriConfiguration
        chidoriButton.addTarget(self, action: #selector(showChidori), for: .touchUpInside)

        let buttons = UIStackView(arrangedSubviews: [nativeButton, chidoriButton])
        buttons.distribution = .fillEqually
        buttons.spacing = UIStackView.spacingUseSystem

        resultLabel.text = "Actions are simulated. Hover or press a row to compare highlights."
        resultLabel.font = .preferredFont(forTextStyle: .footnote)
        resultLabel.textColor = .secondaryLabel
        resultLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [explanation, specimenControl, appearanceControl, materialControl, buttons, resultLabel])
        stack.axis = .vertical
        stack.spacing = UIStackView.spacingUseSystem
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        let preferredWidth = stack.widthAnchor.constraint(equalToConstant: 480)
        preferredWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.layoutMarginsGuide.trailingAnchor),
            preferredWidth,
        ])
        updateMenu()
    }

    @objc private func updateMenu() {
        nativeButton.menu = makeMenu()
    }

    @objc private func updateAppearance() {
        let styles: [UIUserInterfaceStyle] = [.unspecified, .light, .dark]
        overrideUserInterfaceStyle = styles[appearanceControl.selectedSegmentIndex]
        view.window?.overrideUserInterfaceStyle = overrideUserInterfaceStyle
    }

    @objc private func showChidori() {
        ChidoriMenuConfiguration.suggestedWidth = nil
        ChidoriMenuConfiguration.glassTintColor = nil
        ChidoriMenuConfiguration.prefersLiquidGlass = materialControl.selectedSegmentIndex != 2
        ChidoriMenuConfiguration.glassStyle = materialControl.selectedSegmentIndex == 1 ? .clear : .regular
        chidoriButton.present(menu: makeMenu(), controllerDidLoad: { [weak self] controller in
            controller.overrideUserInterfaceStyle = self?.overrideUserInterfaceStyle ?? .unspecified
        })
    }

    private func makeMenu() -> UIMenu {
        switch specimenControl.selectedSegmentIndex {
        case 1:
            let subtitle = action("Original", "photo", state: .on)
            if #available(iOS 16.0, macCatalyst 16.0, *) {
                subtitle.subtitle = "2048 × 1536"
            }
            return UIMenu(children: [
                UIMenu(title: "Export Size", options: .displayInline, children: [
                    subtitle, action("Canvas", "rectangle"),
                    action("Mixed Selection", "square.on.square", state: .mixed),
                ]),
                UIMenu(options: .displayInline, children: [
                    action("Unavailable", "lock", attributes: .disabled),
                    action("Delete", "trash", attributes: .destructive),
                ]),
                UIMenu(title: "Format", children: [
                    action("PNG", state: .on), action("JPEG"), action("HEIC"),
                ]),
            ])
        case 2:
            return UIMenu(children: [
                action("A longer menu item that wraps when space is limited", "text.alignleft"),
            ] + (1...24).map { action("Layer \($0)", "square.stack") })
        default:
            // OpenStudio's SelectionContextMenuBuilder, with a nested export group.
            return UIMenu(children: [
                UIMenu(options: .displayInline, children: [
                    action("Duplicate", "plus.rectangle.on.rectangle"),
                    action("Copy", "rectangle.on.rectangle"),
                    action("Cut", "scissors"),
                ]),
                UIMenu(options: .displayInline, children: [
                    action("Delete", "trash", attributes: .destructive),
                ]),
                UIMenu(options: .displayInline, children: [
                    action("Save", "square.and.arrow.down"),
                    action("Share", "square.and.arrow.up"),
                    UIMenu(title: "Export As", image: UIImage(systemName: "square.and.arrow.up.on.square"), children: [
                        action("PNG", state: .on), action("JPEG"), action("PDF"),
                    ]),
                ]),
            ])
        }
    }

    private func action(
        _ title: String,
        _ symbol: String? = nil,
        attributes: UIMenuElement.Attributes = [],
        state: UIMenuElement.State = .off
    ) -> UIAction {
        UIAction(title: title, image: symbol.flatMap { UIImage(systemName: $0) }, attributes: attributes, state: state) { [weak self] _ in
            self?.resultLabel.text = "Selected: \(title)"
        }
    }
}
