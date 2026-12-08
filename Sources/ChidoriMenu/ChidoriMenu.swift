//
//  ChidoriMenu.swift
//  Chidori
//
//  Created by Christian Selig on 2021-02-15.
//

import UIKit

/// A presented menu that supports rebuilding its content while it remains open.
@MainActor
public final class ChidoriMenu: UIViewController {
    let tableView: UITableView
    var dataSource: DataSourceContents = []
    var menuHasAnyState: Bool {
        dataSource.contains { section in
            section.contents.contains { item in
                item.state != .off
            }
        }
    }
    private var hoverLocation: CGPoint?

    public private(set) var menu: UIMenu
    var menuProvider: (() -> UIMenu)?
    weak var actionSender: UIControl?
    weak var commandResponder: UIResponder?
    var isExecutingAction = false
    var actionTask: Task<Void, Never>?
    var actionLifetime: ChidoriActionLifetime = .menu
    var actionGeneration = UUID()
    var runningActionID: UIAction.Identifier?
    var failedActionID: UIAction.Identifier?
    var hasEndedPresentation = false
    var isUpdatingDataSource = false
    var activeDeferredSources = Set<ObjectIdentifier>()
    var deferredRequests: [ObjectIdentifier: (source: DeferredMenuSource, request: DeferredMenuRequest, subscription: UUID)] = [:]
    var legacyResolvedMenus: [ObjectIdentifier: UIMenu] = [:]
    let anchorPoint: CGPoint

    let backgroundView = UIView()
    let shadowView = UIView()
    private var glassEffectView: UIVisualEffectView?
    private var glassEffect: UIVisualEffect?
    private var swiftUIGlassController: UIViewController?
    private var chromeContentView: UIView { glassEffectView?.contentView ?? backgroundView }
    let panGestureRecognizer: UIPanGestureRecognizer = .init()

    var transitionController: (any MenuTransitionController)?
    var resolvedWidth: CGFloat?
    private var externalGestureObservations: [NSKeyValueObservation] = []
    private var hasScheduledDismissalForExternalGesture = false

    var width: CGFloat {
        if let resolvedWidth { return resolvedWidth }
        let computedWidth = calculateMenuWidth()
        resolvedWidth = computedWidth
        return computedWidth
    }

    var height: CGFloat {
        let measuredHeight = tableView.sizeThatFits(
            CGSize(
                width: width,
                height: CGFloat.greatestFiniteMagnitude
            )
        ).height.rounded(.up)

        guard
            let controller = presentationController as? ChidoriPresentationController,
            let containerView = controller.containerView
        else {
            return measuredHeight
        }

        let safeArea = containerView.safeAreaInsets
        let maximumHeight = max(
            MenuLayout.minRowHeight,
            containerView.bounds.height
                - controller.minimalEdgeInset * 2
                - safeArea.top
                - safeArea.bottom
        )

        return min(measuredHeight, maximumHeight)
    }

    private var anchorViewToFrame: CGRect?

    var presentingParent: UIViewController? {
        var parent: UIViewController? = presentingViewController
        while let superMenu = parent as? ChidoriMenu {
            parent = superMenu.presentingViewController
        }
        return parent
    }

    var menuStackScaleFactor: CGFloat = 1.0 {
        didSet {
            UIView.animate(withDuration: MenuMotion.stackDuration, delay: 0,
                           options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseOut]) {
                let factor = UIAccessibility.isReduceMotionEnabled ? 1 : self.menuStackScaleFactor
                self.view.transform = CGAffineTransform(scaleX: factor, y: factor)
            }
        }
    }

    public init(menu: UIMenu, anchorPoint: CGPoint) {
        self.menu = menu
        self.anchorPoint = anchorPoint

        tableView = UITableView(frame: .zero, style: .plain)

        tableView.register(Cell.self, forCellReuseIdentifier: String(describing: Cell.self))
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 44

        super.init(nibName: nil, bundle: nil)

        tableView.dataSource = self

        modalPresentationStyle = .custom
        transitioningDelegate = self
    }

    @available(*, unavailable)
    public required init?(coder _: NSCoder) { fatalError() }

    public override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .clear
        view.accessibilityViewIsModal = true
        view.layer.masksToBounds = false
        view.translatesAutoresizingMaskIntoConstraints = false

        shadowView.backgroundColor = ChidoriMenuConfiguration.backgroundColor
        shadowView.layer.shadowColor = UIColor { provider in
            switch provider.userInterfaceStyle {
            case .dark: UIColor.black.withAlphaComponent(0.25)
            default: UIColor.black.withAlphaComponent(0.1)
            }
        }.cgColor
        shadowView.layer.shadowOpacity = 1
        shadowView.layer.shadowOffset = CGSize(width: 0, height: 8)
        shadowView.layer.shadowRadius = 20
        shadowView.layer.cornerRadius = MenuLayout.cornerRadius
        view.addSubview(shadowView)

        configureBackgroundChrome()
        NotificationCenter.default.addObserver(self, selector: #selector(reduceTransparencyChanged),
                                               name: UIAccessibility.reduceTransparencyStatusDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(actionOperationChanged(_:)),
                                               name: MenuActionOperation.stateDidChange, object: nil)
        registerForTraitChanges([
            UITraitUserInterfaceStyle.self,
            UITraitAccessibilityContrast.self,
            UITraitPreferredContentSizeCategory.self,
        ]) { (menu: ChidoriMenu, previousTraits: UITraitCollection) in
            menu.backgroundView.layer.borderColor = UIColor.label.withAlphaComponent(0.14)
                .resolvedColor(with: menu.traitCollection).cgColor
            if previousTraits.preferredContentSizeCategory != menu.traitCollection.preferredContentSizeCategory {
                menu.resolvedWidth = nil
                menu.tableView.reloadData()
                menu.updateMenuContainerFrame()
            }
        }

        tableView.separatorInset = .zero
        tableView.contentInset = .zero
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.allowsMultipleSelection = false
        tableView.allowsSelection = true
        tableView.selectionFollowsFocus = true
        tableView.allowsFocus = false
        tableView.sectionHeaderTopPadding = 0
        tableView.verticalScrollIndicatorInsets = UIEdgeInsets(
            top: MenuLayout.cornerRadius,
            left: 0.0,
            bottom: MenuLayout.cornerRadius,
            right: 0.0
        )
        if swiftUIGlassController == nil { chromeContentView.addSubview(tableView) }

        // Padding is part of the measured content so long menus still scroll correctly.
        tableView.tableHeaderView = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: MenuLayout.outerPadding))
        tableView.tableFooterView = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: MenuLayout.outerPadding))
        tableView.addGestureRecognizer(UIHoverGestureRecognizer(target: self, action: #selector(hovered(_:))))

        tableView.estimatedSectionHeaderHeight = 0.0
        tableView.estimatedRowHeight = 0.0
        tableView.estimatedSectionFooterHeight = 0.0

        panGestureRecognizer.addTarget(
            self,
            action: #selector(panned(panGestureRecognizer:))
        )
        panGestureRecognizer.cancelsTouchesInView = true
        tableView.addGestureRecognizer(panGestureRecognizer)

        updateDataSource()
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        if let haptic = ChidoriMenuConfiguration.hapticFeedback {
            UIImpactFeedbackGenerator(style: haptic).impactOccurred()
        }
    }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        transitionController = nil
        becomeFirstResponder()
        UIAccessibility.post(notification: .screenChanged, argument: tableView)
        startMonitoringExternalGestures()
    }

    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isBeingDismissed || presentingParent?.isBeingDismissed == true { endPresentationTree() }
        hoverLocation = nil
        updateHoverAppearance()
        stopMonitoringExternalGestures()
    }

    func anchor(to frame: CGRect) {
        anchorViewToFrame = frame
        view.setNeedsLayout()
    }

    func removeAnchor() {
        anchorViewToFrame = nil
    }

    @objc func escapePressed() {
        dismiss(animated: true)
    }

    public override var canBecomeFirstResponder: Bool { true }

    public override func accessibilityPerformEscape() -> Bool {
        guard !hasEndedPresentation else { return false }
        escapePressed()
        return true
    }

    public override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        for press in presses {
            guard let key = press.key else { continue }
            if key.keyCode == .keyboardEscape {
                escapePressed()
                return
            }
        }
        super.pressesBegan(presses, with: event)
    }

    public override var preferredContentSize: CGSize {
        get {
            CGSize(width: width, height: height)
        }
        set { assertionFailure() }
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        if let anchorViewToFrame {
            // Setting frame during a scale animation changes the underlying bounds
            // and cancels the visual scale. Keep the untransformed geometry stable.
            view.bounds.size = anchorViewToFrame.size
            view.center = CGPoint(x: anchorViewToFrame.midX, y: anchorViewToFrame.midY)
        }

        shadowView.frame = view.bounds
        backgroundView.frame = view.bounds
        tableView.separatorStyle = .none
        if let swiftUIGlassController {
            swiftUIGlassController.view.frame = backgroundView.bounds
            #if !targetEnvironment(macCatalyst)
                if #available(iOS 26.0, *), let host = swiftUIGlassHost {
                    host.updateLayout(size: view.bounds.size, anchor: view.convert(anchorPoint, from: view.window))
                    host.view.layoutIfNeeded()
                }
            #endif
        } else {
            glassEffectView?.frame = backgroundView.bounds
            tableView.frame = chromeContentView.bounds
        }

        shadowView.layer.shadowPath = UIBezierPath(
            roundedRect: .init(
                x: 0,
                y: 0,
                width: width,
                height: tableView.frame.height
            ),
            cornerRadius: MenuLayout.cornerRadius
        ).cgPath

        let isTableViewNotFullyVisible = tableView.contentSize.height > view.bounds.height
        tableView.isScrollEnabled = isTableViewNotFullyVisible
        panGestureRecognizer.isEnabled = !isTableViewNotFullyVisible
    }

    public override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        endPresentationTree()
        if let parent = presentingViewController as? ChidoriMenu {
            for indexPath in parent.tableView.indexPathsForSelectedRows ?? [] {
                parent.tableView.deselectRow(at: indexPath, animated: false)
            }
        }
        var superController: UIViewController? = presentingViewController
        while let menu = superController as? ChidoriMenu {
            menu.menuStackScaleFactor = min(1.0, menu.menuStackScaleFactor + MenuLayout.stackScaleFactor)
            superController = menu.presentingViewController
        }
        super.dismiss(animated: flag, completion: completion)
    }

    /// Rebuilds the visible menu. Uncached deferred providers run again; successful cached
    /// results survive unless explicitly invalidated. Supply a replacement to change the tree.
    /// Open child menus close because their rows may no longer belong to the new tree.
    public func reload(menu replacement: UIMenu? = nil, invalidatingCachedDeferredElements: Bool = false) {
        guard !hasEndedPresentation else { return }
        cancelRunningAction()
        failedActionID = nil
        if let child = presentedViewController as? ChidoriMenu {
            child.dismiss(animated: false)
        }
        cancelDeferredRequests(invalidatingCache: invalidatingCachedDeferredElements)
        legacyResolvedMenus.removeAll()
        if let replacement {
            menu = replacement
            menuProvider = nil
        } else if let menuProvider {
            menu = menuProvider()
        }
        guard isViewLoaded else { return }
        updateDataSource()
        dismissIfEmpty()
    }

    func endPresentationTree() {
        hasEndedPresentation = true
        cancelRunningAction()
        cancelDeferredRequests()
        (presentedViewController as? ChidoriMenu)?.endPresentationTree()
    }

    deinit {
        if actionLifetime == .menu { actionTask?.cancel() }
        let entries = Array(deferredRequests.values)
        Task { @MainActor in
            for entry in entries { entry.request.unsubscribe(entry.subscription) }
        }
    }

    func dismissIfEmpty() {
        let count = dataSource.reduce(0) { $0 + $1.contents.count }
        guard count == 0, !hasEndedPresentation, presentingViewController != nil else { return }
        if isBeingPresented { return } // The presentation completion checks again.
        dismiss(animated: true)
    }

    func forEachMenuInStack(_ execute: @escaping (ChidoriMenu) -> Void) {
        var parent: ChidoriMenu? = self
        while let currentParent = parent {
            execute(currentParent)
            parent = currentParent.presentingViewController as? ChidoriMenu
        }
    }

    private func startMonitoringExternalGestures() {
        assert(Thread.isMainThread)
        stopMonitoringExternalGestures()
        hasScheduledDismissalForExternalGesture = false

        guard let presentingView = presentingParent?.viewIfLoaded ?? presentingParent?.view else {
            return
        }

        var collected: [UIGestureRecognizer] = []
        var visited = Set<ObjectIdentifier>()
        collectGestureRecognizers(from: presentingView, into: &collected, visited: &visited)

        let externalPanRecognizers = collected.compactMap { recognizer -> UIPanGestureRecognizer? in
            guard let pan = recognizer as? UIPanGestureRecognizer else { return nil }
            guard let hostView = pan.view else { return nil }
            return hostView.isDescendant(of: view) ? nil : pan
        }

        guard !externalPanRecognizers.isEmpty else { return }

        externalPanRecognizers.forEach { recognizer in
            let observation = recognizer.observe(\UIPanGestureRecognizer.state, options: [.initial, .new]) { [weak self] recognizer, _ in
                Task { @MainActor [weak self] in
                    self?.handleExternalPanStateChange(recognizer)
                }
            }
            externalGestureObservations.append(observation)
        }
    }

    private func stopMonitoringExternalGestures() {
        externalGestureObservations.removeAll()
    }

    private func collectGestureRecognizers(
        from view: UIView,
        into storage: inout [UIGestureRecognizer],
        visited: inout Set<ObjectIdentifier>
    ) {
        if let recognizers = view.gestureRecognizers {
            for recognizer in recognizers {
                let identifier = ObjectIdentifier(recognizer)
                guard !visited.contains(identifier) else { continue }
                visited.insert(identifier)
                storage.append(recognizer)
            }
        }

        for subview in view.subviews {
            collectGestureRecognizers(from: subview, into: &storage, visited: &visited)
        }
    }

    private func handleExternalPanStateChange(_ recognizer: UIPanGestureRecognizer) {
        guard shouldDismissDueToExternalGesture(recognizer) else { return }
        dismissDueToExternalGesture()
    }

    private func shouldDismissDueToExternalGesture(_ recognizer: UIPanGestureRecognizer) -> Bool {
        guard !hasScheduledDismissalForExternalGesture else { return false }
        guard let hostView = recognizer.view else { return false }
        guard recognizer.isEnabled else { return false }
        guard hostView.window === view.window else { return false }
        guard !hostView.isDescendant(of: view) else { return false }

        switch recognizer.state {
        case .began, .changed:
            break
        default:
            return false
        }

        if recognizer.numberOfTouches == 0 {
            return false
        }

        return true
    }

    private func dismissDueToExternalGesture() {
        guard !hasScheduledDismissalForExternalGesture else { return }
        hasScheduledDismissalForExternalGesture = true

        Task { @MainActor [weak self] in
            guard let self else { return }
            self.stopMonitoringExternalGestures()
            if let presenter = self.presentingParent {
                presenter.dismiss(animated: true)
            } else {
                self.dismiss(animated: true)
            }
        }
    }

    @objc private func hovered(_ gesture: UIHoverGestureRecognizer) {
        switch gesture.state {
        case .began, .changed:
            hoverLocation = gesture.location(in: view)
        default:
            hoverLocation = nil
        }
        updateHoverAppearance()
    }

    func updateHoverAppearance() {
        let indexPath = hoverLocation.flatMap {
            tableView.indexPathForRow(at: tableView.convert($0, from: view))
        }
        if hoverLocation != nil {
            for selected in tableView.indexPathsForSelectedRows ?? [] where selected != indexPath {
                tableView.deselectRow(at: selected, animated: false)
            }
        }
        for case let cell as Cell in tableView.visibleCells {
            cell.isHovered = indexPath != nil && tableView.indexPath(for: cell) == indexPath
        }
    }

    func clearHoverSelection() {
        hoverLocation = nil
        updateHoverAppearance()
    }

    private func calculateMenuWidth() -> CGFloat {
        let container = presentationController?.containerView
        let containerWidth = container?.bounds.width
            ?? presentingViewController?.view.window?.bounds.width
            ?? presentingParent?.view.bounds.width ?? 384
        let safeArea = container?.safeAreaInsets ?? .zero
        let availableWidth = max(1, containerWidth - safeArea.left - safeArea.right - 20)
        if let suggestedWidth = ChidoriMenuConfiguration.suggestedWidth, suggestedWidth.isFinite {
            return min(max(1, suggestedWidth), availableWidth)
        }
        var contentWidth = MenuLayout.minimumWidth
        for section in dataSource {
            for item in section.contents {
                let titleWidth = (item.title as NSString).size(withAttributes: [.font: MenuLayout.titleFont(compatibleWith: traitCollection)]).width
                let subtitleWidth = ((item.subtitle ?? "") as NSString).size(withAttributes: [.font: MenuLayout.subtitleFont(compatibleWith: traitCollection)]).width
                let leading = MenuLayout.titleLeading(hasIcon: section.section.hasAnyIcon, hasStates: menuHasAnyState)
                let trailing = MenuLayout.horizontalPadding + (item.isSubmenu ? MenuLayout.accessorySize + MenuLayout.spacing : 0)
                contentWidth = max(contentWidth, max(titleWidth, subtitleWidth) + leading + trailing)
            }
        }
        return min(contentWidth.rounded(.up), 320, availableWidth)
    }

    private func configureBackgroundChrome() {
        backgroundView.backgroundColor = ChidoriMenuConfiguration.backgroundColor
        backgroundView.layer.masksToBounds = true
        backgroundView.layer.cornerRadius = MenuLayout.cornerRadius
        backgroundView.layer.cornerCurve = .continuous
        backgroundView.layer.borderWidth = 0.5
        backgroundView.layer.borderColor = UIColor.label.withAlphaComponent(0.14).resolvedColor(with: traitCollection).cgColor
        view.addSubview(backgroundView)

        updateBackgroundMaterial(reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
    }

    @objc private func reduceTransparencyChanged() {
        updateBackgroundMaterial(reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
    }

    func updateBackgroundMaterial(reduceTransparency: Bool) {
        backgroundView.layer.masksToBounds = true
        backgroundView.layer.borderWidth = 0.5
        shadowView.layer.shadowOpacity = 1
        if reduceTransparency || !ChidoriMenuConfiguration.prefersLiquidGlass {
            // Reparent before removing the effect, preserving the table and its focus/state.
            backgroundView.addSubview(tableView)
            if let swiftUIGlassController {
                #if !targetEnvironment(macCatalyst)
                    if #available(iOS 26.0, *) { swiftUIGlassHost?.finishPendingTransition() }
                #endif
                swiftUIGlassController.willMove(toParent: nil)
                swiftUIGlassController.view.removeFromSuperview()
                swiftUIGlassController.removeFromParent()
                self.swiftUIGlassController = nil
            }
            glassEffectView?.removeFromSuperview()
            glassEffectView = nil
            glassEffect = nil
            let color: UIColor = reduceTransparency ? .systemBackground : ChidoriMenuConfiguration.backgroundColor
            backgroundView.backgroundColor = color
            shadowView.backgroundColor = color
            view.setNeedsLayout()
            return
        }

        #if !targetEnvironment(macCatalyst)
            if #available(iOS 26.0, *) {
                if swiftUIGlassController == nil {
                    let host = MenuGlassHostingController(tableView: tableView)
                    addChild(host)
                    backgroundView.addSubview(host.view)
                    host.didMove(toParent: self)
                    swiftUIGlassController = host
                }
                backgroundView.backgroundColor = .clear
                backgroundView.layer.masksToBounds = false
                backgroundView.layer.borderWidth = 0
                shadowView.backgroundColor = .clear
                shadowView.layer.shadowOpacity = 0
                view.setNeedsLayout()
                return
            }
        #endif

        if #available(iOS 26.0, macCatalyst 26.0, *), glassEffectView == nil {
            let effectStyle: UIGlassEffect.Style = ChidoriMenuConfiguration.glassStyle == .clear ? .clear : .regular
            let glassEffect = UIGlassEffect(style: effectStyle)
            glassEffect.tintColor = ChidoriMenuConfiguration.glassTintColor
            // Individual rows provide feedback; the whole surface should not glow on press.
            glassEffect.isInteractive = false

            let effectView = UIVisualEffectView(effect: glassEffect)
            effectView.frame = backgroundView.bounds
            effectView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            effectView.layer.cornerRadius = MenuLayout.cornerRadius
            effectView.layer.cornerCurve = .continuous
            effectView.layer.masksToBounds = true
            // Catalyst retains its neutral backing; iOS uses the material's own contrast.
            effectView.contentView.backgroundColor = ChidoriMenuConfiguration.backgroundColor
                .withAlphaComponent(MenuLayout.glassBackingOpacity)
            backgroundView.addSubview(effectView)
            glassEffectView = effectView
            self.glassEffect = glassEffect

            shadowView.backgroundColor = .clear
            backgroundView.backgroundColor = .clear
        }
        chromeContentView.addSubview(tableView)
        view.setNeedsLayout()
    }

    var animatesGlassMaterial: Bool {
        glassEffectView != nil && !UIAccessibility.isReduceMotionEnabled
    }

    /// Animate glass through its effect so UIKit can materialize its edges and backdrop.
    /// Fading the whole ancestor instead flattens the material into a translucent card.
    func setTransitionVisible(_ visible: Bool, animatingGlass: Bool) {
        let alpha: CGFloat = visible ? 1 : 0
        if animatingGlass, let glassEffectView {
            view.alpha = 1
            glassEffectView.effect = visible ? glassEffect : nil
            glassEffectView.contentView.backgroundColor = ChidoriMenuConfiguration.backgroundColor
                .withAlphaComponent(MenuLayout.glassBackingOpacity * alpha)
            backgroundView.layer.borderColor = UIColor.label.withAlphaComponent(0.14 * alpha)
                .resolvedColor(with: traitCollection).cgColor
            tableView.alpha = alpha
            shadowView.alpha = alpha
        } else {
            view.alpha = alpha
        }
    }

    #if !targetEnvironment(macCatalyst)
        @available(iOS 26.0, *)
        var swiftUIGlassHost: MenuGlassHostingController? {
            swiftUIGlassController as? MenuGlassHostingController
        }
    #endif
}

public extension UIViewController {
    var isChidoriMenu: Bool {
        self is ChidoriMenu
    }
}
