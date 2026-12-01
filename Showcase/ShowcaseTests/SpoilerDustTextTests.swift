// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct SpoilerDustTextTests {
    private let line = CGRect(x: 12, y: 40, width: 220, height: 22)

    @Test func specksStayInsideTheirLineOverTime() {
        for index in 0..<400 {
            let speck = SpoilerDustTextSpeck(line: 3, index: index)
            for time in stride(from: 0.0, through: 120, by: 0.37) {
                let point = speck.position(in: line, at: time)
                #expect((line.minX...line.maxX).contains(point.x))
                #expect((line.minY...line.maxY).contains(point.y))
            }
        }
    }

    @Test func specksMoveAsTimePasses() {
        let speck = SpoilerDustTextSpeck(line: 0, index: 5)

        #expect(speck.position(in: line, at: 0) != speck.position(in: line, at: 1.5))
    }

    @Test func theSameSeedGivesTheSameSpecks() {
        #expect(SpoilerDustTextLogic.random(seed: 0) == 0xE220_A839_7B1D_CDAF)
        #expect(SpoilerDustTextSpeck(line: 2, index: 7) == SpoilerDustTextSpeck(line: 2, index: 7))
        #expect(SpoilerDustTextSpeck(line: 2, index: 7) != SpoilerDustTextSpeck(line: 2, index: 8))
        #expect(SpoilerDustTextSpeck(line: 2, index: 7) != SpoilerDustTextSpeck(line: 3, index: 7))
    }

    @Test func theCountFollowsTheArea() {
        let lines = [CGRect(x: 0, y: 0, width: 100, height: 20), CGRect(x: 0, y: 20, width: 50, height: 20)]

        #expect(SpoilerDustTextLogic.speckCounts(in: lines, density: 0.5) == [1000, 500])
    }

    @Test func aLongTextSharesTheCapAcrossItsLines() {
        let lines = [CGRect(x: 0, y: 0, width: 400, height: 40), CGRect(x: 0, y: 40, width: 200, height: 40)]

        let counts = SpoilerDustTextLogic.speckCounts(in: lines, density: 1)

        #expect(counts.reduce(0, +) <= SpoilerDustTextLogic.maximumSpecks)
        #expect(counts == [2000, 1000])
    }

    @Test func noDensityOrNoAreaDrawsNothing() {
        #expect(SpoilerDustTextLogic.speckCounts(in: [line], density: -3) == [0])
        #expect(SpoilerDustTextLogic.speckCounts(in: [line], density: .nan) == [0])
        #expect(SpoilerDustTextLogic.speckCounts(in: [.zero], density: 1) == [0])
        #expect(SpoilerDustTextLogic.speckCounts(in: [], density: 1) == [])
    }

    @Test func nothingScattersBeforeTheReveal() {
        #expect(SpoilerDustTextLogic.scatterOffset(distance: 0, progress: 0) == 0)
        #expect(SpoilerDustTextLogic.scatterOffset(distance: 300, progress: 0) == 0)
    }

    @Test func specksNearTheTouchFlyFarther() {
        let near = SpoilerDustTextLogic.scatterOffset(distance: 10, progress: 1)
        let far = SpoilerDustTextLogic.scatterOffset(distance: 260, progress: 1)

        #expect(near > far)
        #expect(far > 0)
    }

    @Test func specksNearTheTouchLeaveFirst() {
        let near = SpoilerDustTextLogic.scatterOffset(distance: 10, progress: 0.2)
        let far = SpoilerDustTextLogic.scatterOffset(distance: 260, progress: 0.2)

        #expect(near > 0)
        #expect(far == 0)
    }

    @Test func theScatterGrowsWithTheReveal() {
        let early = SpoilerDustTextLogic.scatterOffset(distance: 80, progress: 0.4)
        let late = SpoilerDustTextLogic.scatterOffset(distance: 80, progress: 0.9)

        #expect(early < late)
        #expect(late <= SpoilerDustTextLogic.scatterOffset(distance: 80, progress: 1))
    }

    @Test func aSpeckUnderTheFingerStillMovesAway() {
        let speck = SpoilerDustTextSpeck(line: 0, index: 1)
        let point = CGPoint(x: 50, y: 50)

        let moved = SpoilerDustTextLogic.scattered(point, from: point, progress: 1, speck: speck)

        #expect(moved.x.isFinite && moved.y.isFinite)
        #expect(moved != point)
    }

    @Test func specksMoveAwayFromTheTouch() {
        let speck = SpoilerDustTextSpeck(line: 0, index: 1)
        let touch = CGPoint(x: 100, y: 50)

        let right = SpoilerDustTextLogic.scattered(CGPoint(x: 140, y: 50), from: touch, progress: 1, speck: speck)
        let left = SpoilerDustTextLogic.scattered(CGPoint(x: 60, y: 50), from: touch, progress: 1, speck: speck)

        #expect(right.x > 140)
        #expect(left.x < 60)
    }

    @Test func specksFadeAsTheyScatter() {
        #expect(SpoilerDustTextLogic.fade(distance: 40, progress: 0) == 1)
        #expect(SpoilerDustTextLogic.fade(distance: 40, progress: 1) == 0)
        #expect(SpoilerDustTextLogic.fade(distance: 40, progress: 0.5) < 1)
    }
}
