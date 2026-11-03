//
//  DeferredMenuTests.swift
//  ChidoriMenuTests
//
//  Created by Chris Zelazo on 10/28/26.
//

import Testing
import UIKit
@testable import ChidoriMenu

@Suite(.serialized, .timeLimit(.minutes(1)))
@MainActor
struct DeferredMenuTests {
    @Test func registrationSurvivesBeingInsertedInMenu() throws {
        let element = ChidoriDeferredMenu.uncached { [] }
        let menu = UIMenu(children: [element])
        let stored = try #require(menu.children.first as? UIDeferredMenuElement)
        #expect(ChidoriDeferredMenu.source(for: stored) != nil)
        let copiedElement = try #require(element.copy() as? UIDeferredMenuElement)
        #expect(ChidoriDeferredMenu.source(for: copiedElement) != nil)
        let copy = try #require(menu.copy() as? UIMenu)
        #expect(ChidoriDeferredMenu.source(for: try #require(copy.children.first as? UIDeferredMenuElement)) != nil)
    }

    @Test func loadingResolvesAsynchronouslyInPlace() async throws {
        let element = ChidoriDeferredMenu.uncached { [UIAction(title: "Loaded") { _ in }] }
        let controller = makeController([element])
        #expect(controller.dataSource.flatMap(\.contents).first?.isLoading == true)
        let request = try #require(controller.deferredRequests.values.first?.request)
        await finish(request)
        #expect(controller.dataSource.flatMap(\.contents).map(\.title) == ["Loaded"])
        controller.endPresentationTree()
    }

    @Test func cachedSuccessSurvivesReloadAndReopening() async throws {
        var calls = 0
        let element = ChidoriDeferredMenu.cached {
            calls += 1
            return [UIAction(title: "Result \(calls)") { _ in }]
        }
        let first = makeController([element])
        await finish(try #require(first.deferredRequests.values.first?.request))
        first.reload()
        #expect(first.dataSource.flatMap(\.contents).map(\.title) == ["Result 1"])
        first.endPresentationTree()
        let second = makeController([element])
        #expect(second.dataSource.flatMap(\.contents).map(\.title) == ["Result 1"])
        #expect(calls == 1)
        second.reload(invalidatingCachedDeferredElements: true)
        await finish(try #require(second.deferredRequests.values.first?.request))
        #expect(calls == 2)
        second.endPresentationTree()
    }

    @Test func uncachedProvidersRunOncePerReload() async throws {
        var calls = 0
        let controller = makeController([ChidoriDeferredMenu.uncached {
            calls += 1
            return [UIAction(title: "Result \(calls)") { _ in }]
        }])
        await finish(try #require(controller.deferredRequests.values.first?.request))
        controller.updateDataSource()
        #expect(calls == 1)
        controller.reload()
        await finish(try #require(controller.deferredRequests.values.first?.request))
        #expect(calls == 2)
        #expect(controller.dataSource.flatMap(\.contents).map(\.title) == ["Result 2"])
        controller.endPresentationTree()
    }

    @Test func failedLoadsOfferRetryAndDoNotPoisonCache() async throws {
        var attempts = 0
        let controller = makeController([ChidoriDeferredMenu.cached {
            attempts += 1
            if attempts == 1 { throw CocoaError(.fileReadUnknown) }
            return [UIAction(title: "Recovered") { _ in }]
        }])
        let request = try #require(controller.deferredRequests.values.first?.request)
        await finish(request)
        #expect(controller.dataSource.flatMap(\.contents).first?.isDisabled == false)
        request.retry()
        await finish(request)
        #expect(controller.dataSource.flatMap(\.contents).map(\.title) == ["Recovered"])
        #expect(attempts == 2)
        controller.endPresentationTree()
    }

    @Test func aSharedCachedLoadSurvivesOneConsumerClosing() async throws {
        var calls = 0
        let element = ChidoriDeferredMenu.cached {
            calls += 1
            await Task.yield()
            return [UIAction(title: "Shared") { _ in }]
        }
        let first = makeController([element])
        let second = makeController([element])
        first.endPresentationTree()
        await finish(try #require(second.deferredRequests.values.first?.request))
        #expect(calls == 1)
        #expect(second.dataSource.flatMap(\.contents).map(\.title) == ["Shared"])
        second.endPresentationTree()
    }

    @Test func cancellationIgnoresLateNonCooperativeResults() async throws {
        var continuation: CheckedContinuation<[UIMenuElement], Never>?
        let (started, signal) = AsyncStream<Void>.makeStream()
        let controller = makeController([ChidoriDeferredMenu.uncached {
            await withCheckedContinuation {
                continuation = $0
                signal.yield(())
            }
        }])
        var iterator = started.makeAsyncIterator()
        await iterator.next()
        controller.reload(menu: UIMenu(children: [UIAction(title: "Replacement") { _ in }]))
        continuation?.resume(returning: [UIAction(title: "Stale") { _ in }])
        await Task.yield()
        #expect(controller.dataSource.flatMap(\.contents).map(\.title) == ["Replacement"])
        #expect(controller.deferredRequests.isEmpty)
        controller.endPresentationTree()
    }

    @Test func emptyResultRemovesLoadingRow() async throws {
        let controller = makeController([ChidoriDeferredMenu.uncached { [] }])
        await finish(try #require(controller.deferredRequests.values.first?.request))
        #expect(controller.dataSource.isEmpty)
        controller.endPresentationTree()
    }

    @Test func opaqueUIKitDeferredElementsFailVisiblyInsteadOfCrashing() {
        let controller = makeController([UIDeferredMenuElement { $0([]) }])
        #expect(controller.dataSource.flatMap(\.contents).first?.isDisabled == true)
        #expect(controller.dataSource.flatMap(\.contents).first?.title == "Deferred Menu Unavailable")
        controller.endPresentationTree()
    }

    private func makeController(_ elements: [UIMenuElement]) -> ChidoriMenu {
        let controller = ChidoriMenu(menu: UIMenu(children: elements), anchorPoint: .zero)
        controller.loadViewIfNeeded()
        return controller
    }

    private func finish(_ request: DeferredMenuRequest) async {
        let (events, continuation) = AsyncStream<Void>.makeStream()
        let token = request.subscribe { state in
            switch state {
            case .loaded, .failed: continuation.yield(()); continuation.finish()
            default: break
            }
        }
        defer { request.unsubscribe(token) }
        var iterator = events.makeAsyncIterator()
        await iterator.next()
    }
}
