# ChidoriMenu 🐦⚡️

A custom renderer for UIKit menus on iOS and Mac Catalyst, with nested menus, live updates, asynchronous loading, and Liquid Glass styling.

The inspiration behind this project stems from Apple's lack of a unified interface across iOS and Mac Catalyst apps, as well as the absence of a built-in menu presentation method. To address these gaps—and to enable greater customization—we developed ChidoriMenu.

This project draws heavily on code from [ChidoriMenu](https://github.com/christianselig/ChidoriMenu), and as such, we adhere to the same license.

## Preview

![Screenshot](./Resources/IMG_4262.JPG)

## Features

- [x] Added support for UIMenu & UIAction
- [x] Added support for nested menus in child elements
- [x] Added support for the `.displayInline` menu option
- [x] Added compatibility with dark mode
- [x] Fixed scrolling issues during selection
- [x] Fixed multiple actions triggering simultaneously
- [x] Deferred loading, cancellation, caching, and retry through `ChidoriDeferredMenu`
- [x] Explicit reloads and rebuilding after keep-open actions
- [x] Managed async actions, keyboard navigation, and responder-chain commands
- [x] **NEW in 4.0.0**: Liquid Glass blur effects for modern UI aesthetics
- [x] **NEW in 4.0.0**: Improved disabled state handling with consistent alpha management
- [x] **NEW in 4.0.0**: Refactored menu sizing logic for better layout reliability

## Requirements

- iOS 18.0 or later
- Mac Catalyst 18.0 or later
- Swift 6 / Xcode 26 or later (the Liquid Glass APIs require the iOS 26 SDK)

## Usage

Getting started is straightforward. While the interface differs slightly from Apple's menu implementation, the core principles remain the same. Mac Catalyst is fully supported, though it does not bridge to AppKit menus—it functions identically to iOS.

```swift
UIButton.presentMenu()
UIView.present(menu: menu)
```

For detailed examples, check out the example project included in the repository.

### Native style comparison

The first example, **Native Menu Comparison**, renders the same OpenStudio-style
selection actions through UIKit and Chidori. It also includes checked, mixed,
disabled, destructive, subtitle, submenu, and long-list specimens.

Menus use compact spacing on Catalyst and larger rounded surfaces on iOS. Both
include inset row highlights, leading state marks, thin section dividers, and
untinted glass. iOS uses the material's own adaptive contrast and refractive edge;
Catalyst adds a neutral backing. The example lets you compare Regular
Glass, Clear Glass, and Solid in light and dark appearances. Native AppKit menus
may follow the Mac's system appearance rather than the example's UIKit override.

```swift
ChidoriMenuConfiguration.prefersLiquidGlass = true
ChidoriMenuConfiguration.glassStyle = .regular // or .clear
ChidoriMenuConfiguration.glassTintColor = nil
ChidoriMenuConfiguration.suggestedWidth = nil // automatic sizing (the default)
```

Liquid Glass requires iOS / Mac Catalyst 26; older systems retain the solid
background. Catalyst's active row color can be customized with `accentColor`.
On iOS 26, a SwiftUI `GlassEffectContainer` hosts the existing UIKit table and uses
`glassEffectTransition(.matchedGeometry)` with a short spring (250 ms, with a gently
damped overshoot) to expand the glass and its content together from the presentation anchor.
Closing contracts toward that anchor and dissolves the surface over 120 ms. The table,
actions, deferred loading, reloads, keyboard handling, and scrolling remain owned
by Chidori. UIKit waits for SwiftUI's full settling phase before completing the transition.
Catalyst retains its shorter material transitions (180 ms opening, 120 ms closing).
Reduce Motion uses a stationary fade, and Reduce Transparency restores the opaque
UIKit background. Chidori retains its stacked submenu presentation; it does not
provide AppKit's side-by-side submenus or promise identical native menu motion.

## What's New in 4.0.0

### Liquid Glass Effects
Enable modern blur effects for a premium UI experience:
```swift
ChidoriMenuConfiguration.prefersLiquidGlass = true
```

### Enhanced Disabled State Handling
Improved consistency in disabled menu item appearance with unified alpha management across all UI elements.

### Refactored Menu Sizing
More reliable layout calculations with proper height clamping and width caching for optimal menu presentation.

## Menu Attributes Support

ChidoriMenu provides comprehensive support for UIMenuElement attributes with proper visual feedback and behavior:

### `.disabled` Attribute
- Prevents selection and execution of menu items
- Applies consistent dimmed appearance with alpha reduction
- Applies to `UIAction` and `UICommand`; UIKit does not expose a disabled attribute on `UIMenu`

```swift
UIAction(title: "Disabled Action", attributes: .disabled) { _ in
    // This action won't execute
}
```

### `.destructive` Attribute
- Displays actions in red on iOS; Catalyst uses the neutral text of native Mac menus
- Can be combined with disabled state for destructive-but-unavailable actions

```swift
UIAction(title: "Delete", attributes: .destructive) { _ in
    // Destructive action
}
```

### `.keepsMenuPresented` Attribute
- Action executes without dismissing the menu
- Perfect for toggle switches, counters, and status updates
- Menu automatically refreshes to show updated state

```swift
UIAction(title: "Toggle", attributes: [.keepsMenuPresented]) { action in
    action.state = action.state == .on ? .off : .on
}
```

### Combined Attributes
Attributes can be combined for complex scenarios:

```swift
// Disabled destructive action
UIAction(title: "Delete", attributes: [.disabled, .destructive]) { _ in }

// Keeps menu presented with state changes
UIAction(title: "Counter", attributes: [.keepsMenuPresented]) { action in
    let count = Int(action.subtitle ?? "0") ?? 0
    action.subtitle = "\(count + 1)"
}
```

## Live menus and asynchronous work

All configuration, presentation, providers, and menu element mutations are main-actor isolated.
Await your service or actor, then construct UIKit elements on the main actor. The package uses Swift 6 language mode and is tested with complete concurrency checking.

```swift
let layers = ChidoriDeferredMenu.uncached {
    let records = try await layerService.fetchLayers()
    return records.map { record in
        UIAction(title: record.name) { _ in selectLayer(record.id) }
    }
}
let menu = UIMenu(children: [layers])
let presentation = button.present(menu: menu)
```

A deferred row shows a spinner while loading. Success replaces it in place, preserving
sibling order and section boundaries. Failure shows a retry row. An empty result removes
the placeholder; an entirely empty menu closes. Submenu providers run when that submenu opens.

- `cached` reuses successful results for the lifetime of the element, including across presentations.
- `uncached` loads once per presentation or explicit reload, not on every layout pass.
- `reload(invalidatingCachedDeferredElements: true)` invalidates cached loads observed by that controller.
- Reloading, replacing, or closing a menu unsubscribes its loads. A shared cached load continues
  while another menu needs it. Results arriving after cancellation cannot update the old menu.
- Cancellation is cooperative: check cancellation in your own work. It cannot undo an external mutation.

For content derived from application state, pass a factory. The factory runs at presentation
and again after a keep-open action or explicit reload:

```swift
let presentation = button.present(menuProvider: { makeSelectionMenu() })
presentation?.reload()                       // rebuild from the factory
presentation?.reload(menu: replacementMenu)  // replace the tree and stop using the factory
presentation?.dismiss(animated: true)
```

A reload preserves scroll position and keyboard selection when the selected element's identifier
still exists. Use stable action/menu identifiers when rebuilding. Explicitly reloading a parent
closes its child menus so their old rows cannot execute against a replaced tree. Keep-open actions
refresh their current menu; a child menu remains open. For a dynamic child, put deferred content
inside that child. A parent factory is refreshed on explicit parent reload, not on child actions.
The presentation methods return nil for detached anchors or already-busy presenters.

For a slow action, expose its lifetime rather than launching an untracked task inside a UIAction:

```swift
let save = ChidoriAction.asynchronous(
    title: "Save Selection",
    image: UIImage(systemName: "square.and.arrow.down"),
    keepsMenuPresented: true,
    onError: { error in reportSaveError(error) }
) { action in
    try await documentService.saveSelection()
}
```

Chidori shows progress and prevents further activation until the action completes. Success refreshes
the current menu, or closes the stack when `keepsMenuPresented` is false. Failure keeps the action
available with an error subtitle so it can be retried. The default `lifetime: .menu` requests cancellation
when the menu closes, reloads, or is released. Use `lifetime: .independent` for work such as saving or
exporting that should finish after the menu disappears:

```swift
let export = ChidoriAction.asynchronous(
    title: "Export", lifetime: .independent,
    onError: { error in reportExportError(error) }
) { _ in
    try await documentService.export()
}
// For example, when the document closes:
ChidoriAction.cancel(export)
```

An independent operation retains its action/handler until completion and still reports errors to
`onError` after dismissal. Capture only the context the operation should retain. Cancellation is
cooperative and cannot roll back a committed mutation. Throwing `CancellationError` clears progress
without displaying a failure. Providers used to populate menus always remain tied to their consumers.

Action behavior belongs to each instance: identifiers can be reused across documents. Keep identifiers
unique within a menu for selection restoration. `UIAction.copy()` preserves the managed operation and
public presentation properties supported by this package; copies share running work and cancellation.
Create a fresh action when you want an independent operation. The `keepsMenuPresented` factory parameter
sets the action attribute; subsequent attribute changes are honored by Chidori.

Native menus can also use
these UIActions, but Chidori's progress, automatic refresh, and cancellation UI require Chidori.
`onError` handles errors in either renderer. Native UIKit cannot notify this API when its menu closes,
so both lifetimes continue until completion or explicit cancellation in a native menu. Native Catalyst
ignores UIKit's keep-open attribute; Chidori implements it on both platforms.

### Accessibility

Rows expose checked, mixed, disabled, progress, and submenu information to assistive technology.
VoiceOver focus follows the same identifier after a reload or moves to the nearest replacement when
its row disappears. Accessibility Escape dismisses the current menu. iOS row measurement follows the
menu's Dynamic Type traits; Catalyst uses its system font sizing. Icons, text, and submenu arrows mirror
in right-to-left layouts. Reduce Transparency uses an opaque system background, including when the
setting changes while a menu is open. Reduce Motion uses fade transitions.

The **Live Menus — Loading & Updates** example demonstrates delayed loading, a deliberately failing
load with retry, cached results, an empty result, external refresh, hidden-item toggles, a failing
async save with retry, and a responder-chain Copy command. It does not mutate a document.

## Compatibility and migration

The library no longer swizzles UIKit factories, reads private action/provider storage, or overrides
private table-view selectors. This requires a few intentional changes from the original fork:

| Previous usage | Supported replacement |
| --- | --- |
| `UIDeferredMenuElement { completion in … }` | `ChidoriDeferredMenu.cached { … }` returning elements asynchronously |
| `UIDeferredMenuElement.uncached { completion in … }` | `ChidoriDeferredMenu.uncached { … }` |
| `presentMenu()` reading a context-menu delegate's private provider | Assign `button.menu`, or pass `present(menu:)` / `present(menuProvider:)` |
| Starting an untracked Task in a keep-open action | `ChidoriAction.asynchronous`, or explicitly manage the task and call `reload()` |
| iOS 13 private handler dispatch | iOS 18+ baseline using public `UIControl.sendAction(_:)` |

An arbitrary UIKit deferred element has no public provider getter. Chidori displays an unavailable
row for unregistered elements instead of asserting, guessing private selectors, or silently dropping
them. Elements from `ChidoriDeferredMenu` also work in native UIKit menus. The bridge owns successful-result caching for both renderers. Native UIKit provides
no cancellation callback, so closing a native menu cannot cancel a provider through this bridge.
The legacy synchronous `DeferredMenu.uncached` remains supported by Chidori only.

UIAction attributes `.hidden`, `.disabled`, `.destructive`, and `.keepsMenuPresented`, action states,
inline groups, and `.singleSelection` groups are supported. `UICommand` is validated and dispatched
to the original presenter/responder context. `UIKeyCommand` shortcuts are available while the menu
is open. Arrow keys navigate, Return/Space activate, and Escape/Left return from a submenu (directions
are mirrored in right-to-left layouts). Disabled/loading rows are skipped.

This is an iOS/Mac Catalyst renderer, not an AppKit package or a complete emulation of every new
UIKit menu feature. Palette layouts, large-item layouts, automatic submenu hover opening, command
alternates, responder-based deferred factories, and native AppKit menu-bar integration are not
implemented. Those need separate integration work before claiming complete UIMenu parity.

## Reconstructed functional audit — October 28, 2026

| Finding in the original fork | Resolution |
| --- | --- |
| Async deferred completion asserted; release builds lost results | Main-actor request state with loading, success, retry, cancellation, and stale-result protection |
| Cached and uncached providers had no reliable lifetime | Explicit caching semantics, shared-consumer ownership, and reload invalidation |
| Keep-open only reloaded cells; hidden/structural changes stayed stale | Rebuild the data source or caller's menu factory; recalculate width/height |
| UIAction execution and context-menu extraction used private storage | Public control dispatch and explicit menu/provider input |
| Global Objective-C factory hooks patched UIKit on launch | Removed the runtime-hook target and sources |
| Hidden items, commands, and single-selection groups were incomplete | Filter hidden items, validate/dispatch commands, update sibling state |
| Stale index paths and repeated activation could execute incorrectly | Bounds checks, disabled checks, action lifetime guards, identifier-based selection |
| Async actions had no managed lifetime or feedback | Progress, cancellation, error/retry state, and completion-driven refresh |
| Keyboard support was limited to Escape | Row navigation, activation, submenu return, and command shortcuts |
| Reloading/rotation could distort scaled menus or exceed the container | Preserve bounds/center transforms and clamp dimensions to available safe area |

Focused regression tests are in `Tests/ChidoriMenuTests`. Run them from the package directory,
using a concrete simulator ID. The package scheme (without the example workspace argument)
includes the tests:

```sh
set -o pipefail
xcodebuild -scheme ChidoriMenu \
  -destination 'platform=iOS Simulator,id=YOUR_SIMULATOR_ID' \
  SWIFT_VERSION=6 SWIFT_STRICT_CONCURRENCY=complete \
  -only-testing:ChidoriMenuTests test | xcbeautify
```

The tests cover lifecycle and menu behavior. They do not establish native-menu feature parity,
all assistive-technology behavior, or compatibility with every historical OS release.

### Release preparation (unreleased)

Run `Scripts/validate.sh 'platform=iOS Simulator,id=YOUR_SIMULATOR_ID'` or
`Scripts/validate.sh 'platform=macOS,variant=Mac Catalyst'`. Each run executes the package tests,
builds the example without requiring signing credentials, and saves logs plus an xcresult bundle in
the ignored `ValidationArtifacts/` directory. For installing the example on hardware, build with your
own signing settings. The package's tool-hosted test scheme cannot run directly on a physical device.

GitHub Actions is configured for iOS 18.5, iOS 26.2, and Catalyst using Xcode 26.3 on macOS 15.
These versions follow the [hosted runner inventory](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-Readme.md).
Hosted CI must pass before tagging a release; creating this workflow does not establish a passing run.

Local validation on November 3, 2026 (Xcode 27.1):

- iOS 26.5 simulator: 39 tests passed (42 parameterized executions); example build passed.
- Mac Catalyst on macOS 26.7.2: 38 tests passed (41 parameterized executions); example build passed.
- The signed example built for the physical z4 iPad. Device communication timed out, so installation and hardware smoke checks remain unverified.
- Interactive Catalyst checks passed for keyboard navigation, skipping disabled rows, submenu entry/return, Escape, accessibility metadata, and live Reduce Transparency changes. The original system settings were restored.
- Dynamic Type sizing and RTL geometry passed automated checks. The simulator's UI automation timed out during the large-text visual check; its original text settings were restored. VoiceOver's welcome flow prevented a complete spoken-focus check. These human interaction checks remain open.
- iOS 18 is not installed locally; Apple's download catalog rejected the requested 18.0 and 18.5 runtimes. The configured iOS 18.5 CI lane has not run yet.

The next release is a breaking release: iOS/Catalyst 18 minimum, Swift 6, explicit deferred factories,
public UIKit dispatch, and removal of the runtime-hook target. It remains unreleased pending real
OpenStudio integration and broader presentation-lifecycle validation. Do not treat the example or
unit tests as a production certification.

## License

ChidoriMenu is available under the MIT license. See the LICENSE file for more info.

---

2025.9.29 - Version 4.0.0 - Made with ❤️ by Lakr233
