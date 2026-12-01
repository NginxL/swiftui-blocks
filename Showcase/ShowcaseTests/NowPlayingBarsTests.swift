// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct NowPlayingBarsTests {
    private typealias Logic = NowPlayingBarsLogic

    @Test(arguments: 0..<5)
    func aBarStaysBetweenItsShortestAndTallest(bar: Int) throws {
        let heights = stride(from: 1.0, through: 30, by: 0.01).map { Logic.height(of: bar, at: $0) }
        let tallest = try #require(heights.max())
        let shortest = try #require(heights.min())

        #expect(heights.allSatisfy { $0 >= Logic.minimum && $0 <= Logic.maximum })
        #expect(tallest > 0.85)
        #expect(shortest < Logic.minimum + 0.1)
    }

    @Test func barsMoveOutOfStepWithEachOther() {
        let heights = (0..<5).map { Logic.height(of: $0, at: 1.7) }

        #expect(Set(heights).count == 5)
    }

    @Test func barsRiseFromTheirPausedHeightWhenPlaybackStarts() {
        #expect(Logic.height(of: 2, at: 0) == Logic.minimum)
        #expect(Logic.height(of: 2, at: -4) == Logic.minimum)
        #expect(abs(Logic.height(of: 2, at: 0.01) - Logic.minimum) < 0.05)
    }

    @Test func pausedBarsAreShortAndStill() {
        #expect(Logic.pausedHeights(count: 4) == Array(repeating: Logic.minimum, count: 4))
    }

    @Test func stillBarsForReduceMotionDifferInHeight() {
        let heights = Logic.stillHeights(count: 5)

        #expect(Set(heights).count == 5)
        #expect(heights.allSatisfy { $0 > Logic.minimum && $0 <= Logic.maximum })
    }

    @Test(arguments: [(-2, 3), (3, 3), (4, 4), (5, 5), (12, 5)])
    func theCountOfBarsStaysBetweenThreeAndFive(requested: Int, expected: Int) {
        #expect(Logic.barCount(requested) == expected)
        #expect(Logic.pausedHeights(count: requested).count == expected)
        #expect(Logic.stillHeights(count: requested).count == expected)
    }
}
