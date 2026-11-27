// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct MultiStepLoaderTests {
    @Test func stepsBeforeTheCurrentOneAreDoneAndAfterItUpcoming() {
        #expect(MultiStepLoaderLogic.state(ofStep: 0, current: 2, count: 5) == .done)
        #expect(MultiStepLoaderLogic.state(ofStep: 1, current: 2, count: 5) == .done)
        #expect(MultiStepLoaderLogic.state(ofStep: 2, current: 2, count: 5) == .current)
        #expect(MultiStepLoaderLogic.state(ofStep: 3, current: 2, count: 5) == .upcoming)
        #expect(MultiStepLoaderLogic.state(ofStep: 4, current: 2, count: 5) == .upcoming)
    }

    @Test func aNegativeCurrentStepStartsAtTheFirstStep() {
        #expect(MultiStepLoaderLogic.clamped(-3, count: 5) == 0)
        #expect(MultiStepLoaderLogic.state(ofStep: 0, current: -3, count: 5) == .current)
    }

    @Test func aCurrentStepPastTheEndMeansEveryStepIsDone() {
        #expect(MultiStepLoaderLogic.clamped(9, count: 5) == 5)
        #expect(MultiStepLoaderLogic.state(ofStep: 4, current: 9, count: 5) == .done)
        #expect(MultiStepLoaderLogic.isFinished(9, count: 5))
    }

    @Test func isFinishedOnlyOnceTheLastStepIsDone() {
        #expect(!MultiStepLoaderLogic.isFinished(4, count: 5))
        #expect(MultiStepLoaderLogic.isFinished(5, count: 5))
    }

    @Test func noStepsIsAlreadyFinished() {
        #expect(MultiStepLoaderLogic.clamped(2, count: 0) == 0)
        #expect(MultiStepLoaderLogic.isFinished(0, count: 0))
    }

    @Test func theStepToKeepInViewStaysOnTheLastStepOnceFinished() {
        #expect(MultiStepLoaderLogic.visibleStep(2, count: 5) == 2)
        #expect(MultiStepLoaderLogic.visibleStep(5, count: 5) == 4)
        #expect(MultiStepLoaderLogic.visibleStep(-1, count: 5) == 0)
        #expect(MultiStepLoaderLogic.visibleStep(0, count: 0) == nil)
    }
}
