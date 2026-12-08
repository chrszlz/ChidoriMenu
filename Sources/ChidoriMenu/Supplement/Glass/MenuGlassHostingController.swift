//
//  MenuGlassHostingController.swift
//  ChidoriMenu
//
//  Created by Chris Zelazo on 11/3/26.
//

#if !targetEnvironment(macCatalyst)
import SwiftUI

@available(iOS 26.0, *)
final class MenuGlassHostingController: UIHostingController<MenuGlassView> {
    static let presentationDuration: TimeInterval = 0.25
    static let dismissalDuration: TimeInterval = 0.12

    let state = MenuGlassState()
    let tableContainer: MenuGlassTableContainer
    private var transitionGeneration = 0
    private var transitionCompletion: (@MainActor () -> Void)?

    init(tableView: UITableView) {
        tableContainer = MenuGlassTableContainer(tableView: tableView)
        var glass: Glass = ChidoriMenuConfiguration.glassStyle == .clear ? .clear : .regular
        if let tint = ChidoriMenuConfiguration.glassTintColor {
            glass = glass.tint(Color(uiColor: tint))
        }
        super.init(rootView: MenuGlassView(state: state, tableContainer: tableContainer, glass: glass))
        safeAreaRegions = []
        view.backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func updateLayout(size: CGSize, anchor: CGPoint) {
        // Keep UIKit sizing synchronous, including before SwiftUI mounts the
        // representable. Keyboard activation and async reloads need real cells.
        tableContainer.bounds.size = size
        tableContainer.setNeedsLayout()
        tableContainer.layoutIfNeeded()
        tableContainer.tableView.layoutIfNeeded()
        if state.size != size { state.size = size }
        if state.anchor != anchor { state.anchor = anchor }
    }

    func preparePresentation() {
        state.isExpanded = false
        view.setNeedsLayout()
        view.layoutIfNeeded()
    }

    func setExpanded(_ expanded: Bool, completion: @escaping @MainActor () -> Void) {
        transitionGeneration += 1
        let generation = transitionGeneration
        transitionCompletion = completion
        // Keep the initial expansion quick, with a gently damped rebound.
        // Wait for the settling tail before handing the transition back to UIKit.
        let animation: Animation = expanded
            ? .spring(duration: Self.presentationDuration, bounce: 0.20)
            : .easeOut(duration: Self.dismissalDuration)
        withAnimation(animation, completionCriteria: .removed) {
            state.isExpanded = expanded
        } completion: { [weak self] in
            guard self?.transitionGeneration == generation else { return }
            self?.finishPendingTransition()
        }
    }

    func finishPendingTransition() {
        transitionGeneration += 1
        let completion = transitionCompletion
        transitionCompletion = nil
        completion?()
    }
}
#endif
