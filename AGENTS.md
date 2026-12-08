# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

ChidoriMenu renders UIKit menus on iOS 18+ and Mac Catalyst 18+, with nested menus, live updates, asynchronous loading, and untinted Liquid Glass on OS 26+. It uses Swift 6 and requires Xcode 26 or later. It is not an AppKit renderer or a complete implementation of every UIKit menu feature; see README.md for unsupported features and migration notes.

## Build and Development

- Open `Example/ChidoriMenuExample.xcworkspace` for the example app.
- Package sources are in `Sources/ChidoriMenu/`; targeted tests are in `Tests/ChidoriMenuTests/`.
- Use Xcode's build system, not `swift build`, `swift test`, or the removed `generate-xcodeproj` command.
- Always pipe xcodebuild output to `xcbeautify`, with pipefail enabled.
- Select simulators by concrete UDID. Run targeted tests, not unrelated application suites.

```bash
# Targeted package tests and example build, with saved logs and xcresult:
Scripts/validate.sh 'platform=iOS Simulator,id=YOUR_SIMULATOR_ID'
Scripts/validate.sh 'platform=macOS,variant=Mac Catalyst'

# Example-only build:
set -o pipefail
xcodebuild -workspace Example/ChidoriMenuExample.xcworkspace \
  -scheme ChidoriMenuExample \
  -destination 'platform=iOS Simulator,id=YOUR_SIMULATOR_ID' build | xcbeautify
```

The package test scheme is `ChidoriMenu`, selected from the package directory without the example workspace argument. It is tool-hosted and cannot run directly on a physical device. Hardware smoke checks use the signed example app. The CI workflow covers iOS 18.5, iOS 26.2, and Catalyst; a configured workflow is not evidence of a passing run.

## Architecture

- **ChidoriMenu** owns presentation, the menu tree, reloads, and request subscriptions.
- **ChidoriAnimationController / ChidoriPresentationController** handle transitions, dimming, and dismissal.
- **Cell / HeaderCell / MenuLayout** render rows, accessibility, platform metrics, and RTL layout using public UIKit views.
- **ChidoriDeferredMenu** creates registered UIKit deferred elements with explicit cached/uncached async providers. `Loading/` owns shared requests, cancellation, retry, and stale-result protection.
- **ChidoriAction** creates managed async UIActions. Each instance owns its operation; copied actions share that operation. Identifiers must never select handlers through a global registry.
- **ChidoriActionLifetime** distinguishes menu-owned work from independent saves/exports. Cancellation is cooperative. Independent failures still reach `onError` after dismissal.
- **MenuContent** represents actions, submenus, commands, deferred requests, and unavailable content; **MenuSection** holds section metadata.

### Presentation and updates

- `UIView.present(menu:anchorPoint:)`, `present(menuProvider:)`, and `UIButton.presentMenu()` return an optional presentation handle.
- Detached anchors or busy presenters return nil.
- `reload()` rebuilds a factory, refreshes structure, preserves selection by identifier, and closes stale child menus.
- Closing or reloading cancels menu-owned actions and unsubscribes deferred requests. Shared cached requests continue while another consumer needs them.
- `.hidden`, `.disabled`, `.destructive`, `.keepsMenuPresented`, action state, inline groups, and single-selection groups are supported.
- UIAction execution uses public `UIControl.sendAction`; commands use the original responder context.
- Keyboard arrows navigate, Return/Space activate, and Escape/Left dismiss or return from submenus. RTL reverses submenu directions.

### Compatibility boundaries

- Do not reintroduce private provider/handler reads, table-view selector overrides, or UIKit factory swizzling. The former `ChidoriMenuMagic` target has been removed.
- Arbitrary `UIDeferredMenuElement` providers cannot be read publicly. Use `ChidoriDeferredMenu`; unregistered deferred elements show an unavailable row.
- The legacy synchronous `DeferredMenu.uncached` is supported only by Chidori.
- Native UIKit cannot notify this API when a menu closes. Its deferred requests and managed actions therefore continue until completion or explicit cancellation.

### Styling and accessibility

- `ChidoriMenuConfiguration` is main-actor isolated and controls accent, background, glass style/tint, haptics, and optional suggested width.
- Default glass is untinted with a neutral backing. iOS and Catalyst use different row metrics.
- Reduce Transparency uses an opaque background and updates live; Reduce Motion uses fades.
- iOS sizing follows Dynamic Type traits. Catalyst uses system menu font sizing.
- Rows expose state, disabled status, progress, and submenu hints. Reloads preserve VoiceOver focus by identifier when possible.

## Examples and Verification

The example includes native comparisons, regular/clear glass, solid styling, live loading/retry/reload behavior, async actions, commands, nested menus, and long lists. These are simulated actions, not an OpenStudio integration.

Tests cover dispatch, identifiers and action copies, lifetime/cancellation/error delivery, deferred loading/cache/retry, keep-open updates, keyboard behavior, accessibility metadata, RTL geometry, and Dynamic Type. Broader presentation-lifecycle tests, real OpenStudio integration, and human assistive-technology checks remain separate release gates.

## File Organization

```
Sources/ChidoriMenu/
├── ChidoriMenu.swift
├── ChidoriMenu+*.swift
├── ChidoriAction.swift / ChidoriActionLifetime.swift
├── ManagedMenuAction.swift / MenuActionOperation.swift
├── MenuContent.swift / MenuSection.swift
├── Extension/
├── Loading/
├── Supplement/
└── Backport/
Tests/ChidoriMenuTests/
```

Retain the MIT license and existing human file authors. New Swift files should have standard headers crediting Chris Zelazo.

# Swift Code Style Guidelines

## Core Style
- **Indentation**: 4 spaces
- **Braces**: Opening brace on same line
- **Spacing**: Single space around operators and commas
- **Naming**: PascalCase for types, camelCase for properties/methods

## File Organization
- Logical directory grouping
- PascalCase files for types, `+` for extensions
- Modular design with extensions

## Modern Swift Features
- **@Observable macro**: Replace `ObservableObject`/`@Published`
- **Swift concurrency**: `async/await`, `Task`, `actor`, `@MainActor`
- **Result builders**: Declarative APIs
- **Property wrappers**: Use line breaks for long declarations
- **Opaque types**: `some` for protocol returns

## Code Structure
- Early returns to reduce nesting
- Guard statements for optional unwrapping
- Single responsibility per type/extension
- Value types over reference types

## Error Handling
- `Result` enum for typed errors
- `throws`/`try` for propagation
- Optional chaining with `guard let`/`if let`
- Typed error definitions

## Architecture
- Avoid using protocol-oriented design unless necessary
- Dependency injection over singletons
- Composition over inheritance
- Factory/Repository patterns

## Debug Assertions
- Use `assert()` for development-time invariant checking
- Use `assertionFailure()` for unreachable code paths
- Assertions removed in release builds for performance
- Precondition checking with `precondition()` for fatal errors

## Memory Management
- `weak` references for cycles
- `unowned` when guaranteed non-nil
- Capture lists in closures
- `deinit` for cleanup
