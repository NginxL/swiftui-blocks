// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct SplitActionButtonTests {
    @Test func runningAnAlternativeKeepsTheMainAction() {
        #expect(SplitActionButtonLogic.mainIndex(afterChoosing: 2, current: 0, behavior: .run) == 0)
    }

    @Test func choosingAnAlternativeCanMakeItTheMainAction() {
        #expect(SplitActionButtonLogic.mainIndex(afterChoosing: 2, current: 0, behavior: .makeMain) == 2)
    }

    @Test func aPromotedActionCanBeReplacedAgain() {
        let first = SplitActionButtonLogic.mainIndex(afterChoosing: 1, current: 0, behavior: .makeMain)

        let second = SplitActionButtonLogic.mainIndex(afterChoosing: 0, current: first, behavior: .makeMain)

        #expect(first == 1)
        #expect(second == 0)
    }

    @Test func theMenuListsEveryOtherOptionInItsOriginalOrder() {
        #expect(SplitActionButtonLogic.alternatives(count: 4, main: 0) == [1, 2, 3])
        #expect(SplitActionButtonLogic.alternatives(count: 4, main: 2) == [0, 1, 3])
    }

    @Test func aSingleOptionLeavesTheMenuEmpty() {
        #expect(SplitActionButtonLogic.alternatives(count: 1, main: 0).isEmpty)
    }

    @Test func aMainIndexPastTheEndFallsBackToTheLastOption() {
        #expect(SplitActionButtonLogic.clamped(5, count: 3) == 2)
        #expect(SplitActionButtonLogic.clamped(-1, count: 3) == 0)
        #expect(SplitActionButtonLogic.alternatives(count: 3, main: 7) == [0, 1])
    }

    @Test func noOptionsGiveNoAlternatives() {
        #expect(SplitActionButtonLogic.clamped(3, count: 0) == 0)
        #expect(SplitActionButtonLogic.alternatives(count: 0, main: 0).isEmpty)
    }
}
