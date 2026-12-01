// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct LoadingStateContainerTests {
    private struct Offline: LocalizedError {
        var errorDescription: String? { "You are offline." }
    }

    @Test func aValueBecomesContent() {
        #expect(LoadingStateContainerLogic.phase(for: 42) == .content(42))
        #expect(LoadingStateContainerLogic.phase(for: ["Spring"]) == .content(["Spring"]))
    }

    @Test func anEmptyCollectionBecomesEmpty() {
        #expect(LoadingStateContainerLogic.phase(for: [String]()) == .empty)
        #expect(LoadingStateContainerLogic.phase(for: "") == .empty)
        #expect(LoadingStateContainerLogic.phase(for: Set<Int>()) == .empty)
    }

    @Test func aThrownErrorBecomesAFailureWithItsDescription() {
        let phase: LoadingStateContainerPhase<Int> = LoadingStateContainerLogic.phase(for: Offline())

        guard case .failure(let message) = phase else {
            Issue.record("Expected a failure, got \(phase.kind)")
            return
        }
        #expect(String(localized: message) == "You are offline.")
    }

    @Test func aCancellationErrorBecomesAFailure() {
        let phase: LoadingStateContainerPhase<Int> = LoadingStateContainerLogic.phase(for: CancellationError())

        #expect(phase.kind == .failure)
    }

    @Test func aRetryWhileLoadingDoesNotStartASecondRun() {
        var run = LoadingStateContainerRun<[String]>()

        let started = run.retry()

        #expect(!started)
        #expect(run.attempt == 0)
        #expect(run.phase.kind == .loading)
    }

    @Test func aRetryAfterAFailureStartsANewRun() {
        var run = LoadingStateContainerRun<[String]>()
        run.finish(.failure(Offline()), of: 0)

        let started = run.retry()

        #expect(started)
        #expect(run.attempt == 1)
        #expect(run.phase.kind == .loading)
    }

    @Test func aReloadWhileLoadingReplacesTheRun() {
        var run = LoadingStateContainerRun<[String]>()

        run.reload()

        #expect(run.attempt == 1)
        #expect(run.phase.kind == .loading)
    }

    @Test func aResultOfAReplacedRunIsDropped() {
        var run = LoadingStateContainerRun<[String]>()
        run.reload()

        run.finish(.success(["Old"]), of: 0)

        #expect(run.phase.kind == .loading)
    }

    @Test func aFinishedRunShowsItsPhase() {
        var run = LoadingStateContainerRun<[String]>()

        run.finish(.success([]), of: 0)

        #expect(run.phase == .empty)
    }

    @Test func aCancellationErrorFromALiveRunShowsAFailure() {
        var run = LoadingStateContainerRun<[String]>()

        run.finish(.failure(CancellationError()), of: 0)

        #expect(run.phase.kind == .failure)
    }

    @Test func aRetryAfterACancellationErrorStartsANewRun() {
        var run = LoadingStateContainerRun<[String]>()
        run.finish(.failure(CancellationError()), of: 0)

        let started = run.retry()

        #expect(started)
        #expect(run.attempt == 1)
    }
}
