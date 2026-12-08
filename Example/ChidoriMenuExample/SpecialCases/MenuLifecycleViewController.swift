//
//  MenuLifecycleViewController.swift
//  ChidoriMenuExample
//
//  Created by Chris Zelazo on 10/28/26.
//

import ChidoriMenu
import UIKit

/// Exercises live menu state and asynchronous work without changing a document.
final class MenuLifecycleViewController: UIViewController {
    private let statusLabel = UILabel()
    private var showsHiddenLayers = false
    private var revision = 0
    private var loadAttempts = 0
    private var saveAttempts = 0
    private weak var menuPresentation: ChidoriMenu?
    private var updateTask: Task<Void, Never>?

    private lazy var cachedLayers = ChidoriDeferredMenu.cached { [weak self] in
        try await Self.delay()
        guard let self else { return [] }
        self.revision += 1
        return self.layers(prefix: "Cached revision \(self.revision)")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Live Menus"
        view.backgroundColor = .systemGroupedBackground
        let explanation = UILabel()
        explanation.text = "Load, retry, refresh, or keep a menu open."
        explanation.font = .preferredFont(forTextStyle: .body)
        explanation.numberOfLines = 0
        statusLabel.font = .preferredFont(forTextStyle: .footnote)
        statusLabel.textColor = .secondaryLabel
        statusLabel.numberOfLines = 0
        statusLabel.text = "All actions are simulated."
        let stack = UIStackView(arrangedSubviews: [explanation])
        stack.axis = .vertical
        stack.spacing = UIStackView.spacingUseSystem
        for (title, selector) in [
            ("Live Selection", #selector(showSelection(_:))),
            ("Load Layers", #selector(showLoading(_:))),
            ("Retry a Failed Load", #selector(showRetry(_:))),
            ("Cached Layers", #selector(showCached(_:))),
            ("Update While Open", #selector(showUpdating(_:))),
            ("Empty Result", #selector(showEmpty(_:))),
        ] {
            let button = UIButton(type: .system)
            var configuration = UIButton.Configuration.gray()
            configuration.title = title
            button.configuration = configuration
            button.addTarget(self, action: selector, for: .touchUpInside)
            stack.addArrangedSubview(button)
        }
        stack.addArrangedSubview(statusLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        let width = stack.widthAnchor.constraint(equalToConstant: 480)
        width.priority = .defaultHigh
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.layoutMarginsGuide.trailingAnchor),
            width,
        ])
    }

    deinit { updateTask?.cancel() }

    @objc private func showSelection(_ sender: UIButton) {
        menuPresentation = sender.present(menuProvider: { [weak self] in self?.selectionMenu() ?? UIMenu() })
    }

    @objc private func showLoading(_ sender: UIButton) {
        menuPresentation = sender.present(menu: UIMenu(children: [ChidoriDeferredMenu.uncached { [weak self] in
            try await Self.delay()
            return self?.layers(prefix: "Layer") ?? []
        }]))
    }

    @objc private func showRetry(_ sender: UIButton) {
        loadAttempts = 0
        menuPresentation = sender.present(menu: UIMenu(children: [ChidoriDeferredMenu.uncached { [weak self] in
            try await Self.delay()
            guard let self else { return [] }
            self.loadAttempts += 1
            if self.loadAttempts == 1 { throw CocoaError(.fileReadUnknown) }
            return self.layers(prefix: "Loaded after retry")
        }]))
    }

    @objc private func showCached(_ sender: UIButton) {
        menuPresentation = sender.present(menu: UIMenu(children: [cachedLayers]))
    }

    @objc private func showUpdating(_ sender: UIButton) {
        showSelection(sender)
        updateTask?.cancel()
        updateTask = Task { @MainActor [weak self] in
            do { try await Self.delay() } catch { return }
            guard let self else { return }
            self.showsHiddenLayers.toggle()
            self.revision += 1
            self.menuPresentation?.reload()
            self.statusLabel.text = "Refreshed the visible menu from application state."
        }
    }

    @objc private func showEmpty(_ sender: UIButton) {
        menuPresentation = sender.present(menu: UIMenu(children: [ChidoriDeferredMenu.uncached {
            try await Self.delay()
            return []
        }]))
    }

    private func selectionMenu() -> UIMenu {
        var children: [UIMenuElement] = [
            UIAction(title: "Revision \(revision)", attributes: .disabled) { _ in },
            UICommand(title: "Copy Selection", image: UIImage(systemName: "doc.on.doc"), action: #selector(copy(_:))),
        ]
        if #available(iOS 16.0, macCatalyst 16.0, *) {
            children.append(UIAction(title: "Include Hidden Layers", image: UIImage(systemName: "eye.slash"),
                                     attributes: .keepsMenuPresented, state: showsHiddenLayers ? .on : .off) { [weak self] _ in
                self?.showsHiddenLayers.toggle()
            })
        }
        children.append(UIAction(title: "Hidden Layer", attributes: showsHiddenLayers ? [] : .hidden) { [weak self] _ in
            self?.statusLabel.text = "Selected the revealed layer."
        })
        children.append(ChidoriAction.asynchronous(title: "Save Selection", image: UIImage(systemName: "square.and.arrow.down"),
                                                   onError: { [weak self] _ in
            self?.statusLabel.text = "The first save fails intentionally. Choose Save Selection again to retry."
        }) { [weak self] _ in
            try await Self.delay()
            guard let self else { return }
            self.saveAttempts += 1
            if self.saveAttempts == 1 { throw CocoaError(.fileWriteUnknown) }
            self.revision += 1
            self.statusLabel.text = "Saved revision \(self.revision). The menu stays open."
        })
        children.append(UIMenu(title: "Layers", image: UIImage(systemName: "square.stack"), children: [cachedLayers]))
        return UIMenu(children: children)
    }

    private func layers(prefix: String) -> [UIMenuElement] {
        (1...5).map { index in
            UIAction(title: "\(prefix) \(index)", image: UIImage(systemName: "square")) { [weak self] action in
                self?.statusLabel.text = "Selected: \(action.title)"
            }
        }
    }

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        action == #selector(copy(_:)) || super.canPerformAction(action, withSender: sender)
    }

    override func copy(_ sender: Any?) {
        statusLabel.text = "Copy Selection reached the presenting controller."
    }

    private static func delay() async throws {
        try await Task.sleep(for: .seconds(1.2))
        try Task.checkCancellation()
    }
}
