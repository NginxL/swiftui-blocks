// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct HourglassLoaderTests {
    private let tolerance = 1e-9

    @Test(arguments: [0, 0.3, 0.5, 0.71, 1, -2, 7, .nan])
    func theTwoBulbsAlwaysHoldAllTheSand(progress: Double) {
        let volumes = HourglassLoaderLogic.volumes(progress: progress)

        #expect(abs(volumes.top + volumes.bottom - 1) < tolerance)
    }

    @Test func progressSetsHowMuchSandHasFallen() {
        #expect(HourglassLoaderLogic.volumes(progress: 0).bottom == 0)
        #expect(HourglassLoaderLogic.volumes(progress: 0.25).bottom == 0.25)
        #expect(HourglassLoaderLogic.volumes(progress: 1).top == 0)
    }

    @Test func progressOutsideTheRangeStopsAtItsEnds() {
        #expect(HourglassLoaderLogic.volumes(progress: -1).bottom == 0)
        #expect(HourglassLoaderLogic.volumes(progress: 5).bottom == 1)
        #expect(HourglassLoaderLogic.volumes(progress: .nan).bottom == 0)
    }

    @Test(arguments: [0.05, 0.2, 0.5, 0.8, 0.97])
    func eachSurfaceSitsWhereTheBulbHoldsItsVolume(volume: Double) {
        let top = HourglassLoaderLogic.topLevel(volume: volume)
        let bottom = HourglassLoaderLogic.bottomLevel(volume: volume)

        #expect(abs(HourglassLoaderLogic.area(upTo: top) - volume) < tolerance)
        #expect(abs(1 - HourglassLoaderLogic.area(upTo: 1 - bottom) - volume) < tolerance)
    }

    @Test func anEmptyBulbHasNoSandAndAFullOneReachesTheCap() {
        #expect(HourglassLoaderLogic.topLevel(volume: 0) == 0)
        #expect(abs(HourglassLoaderLogic.topLevel(volume: 1) - 1) < tolerance)
        #expect(HourglassLoaderLogic.bottomLevel(volume: 0) == 0)
        #expect(abs(HourglassLoaderLogic.bottomLevel(volume: 1) - 1) < tolerance)
    }

    @Test func theNarrowNeckMakesSandStandTallerThanAtTheWideBase() {
        #expect(HourglassLoaderLogic.topLevel(volume: 0.1) > 0.1)
        #expect(HourglassLoaderLogic.bottomLevel(volume: 0.1) < 0.1)
    }

    @Test func theMoundGrowsAndFlattensAgainAsTheBulbFills() {
        let empty = HourglassLoaderLogic.bottomSurface(volume: 0)
        let half = HourglassLoaderLogic.bottomSurface(volume: 0.5)
        let full = HourglassLoaderLogic.bottomSurface(volume: 1)

        #expect(empty.edge == 0 && empty.peak == 0)
        #expect(half.peak > half.edge)
        #expect(abs(full.edge - 1) < tolerance && abs(full.peak - 1) < tolerance)
    }

    @Test(arguments: [0.01, 0.1, 0.3, 0.6, 0.9, 0.99])
    func theMoundStaysInsideTheBulbAndHoldsTheSameSand(volume: Double) {
        let surface = HourglassLoaderLogic.bottomSurface(volume: volume)
        let level = HourglassLoaderLogic.bottomLevel(volume: volume)

        #expect(surface.edge >= 0)
        #expect(surface.peak <= 1)
        #expect(abs(surface.edge + (surface.peak - surface.edge) * 2 / 3 - level) < tolerance)
    }

    @Test func aRunDrainsTheTopAndThenFlipsTheGlass() {
        let flip = HourglassLoaderLogic.flipDuration

        #expect(HourglassLoaderLogic.cycle(elapsed: 0, duration: 3) == (0, 0))
        #expect(HourglassLoaderLogic.cycle(elapsed: 1.5, duration: 3) == (0.5, 0))
        #expect(HourglassLoaderLogic.cycle(elapsed: 3 + flip / 2, duration: 3).progress == 1)
        #expect(HourglassLoaderLogic.cycle(elapsed: 3 + flip / 2, duration: 3).turn > 90)
    }

    @Test func theFlipEndsUpsideDownAndTheNextRunStartsFull() {
        let flip = HourglassLoaderLogic.flipDuration
        let end = HourglassLoaderLogic.cycle(elapsed: 3 + flip - 0.001, duration: 3)

        #expect(abs(end.turn - 180) < 1)
        #expect(HourglassLoaderLogic.cycle(elapsed: 3 + flip, duration: 3) == (0, 0))
        #expect(HourglassLoaderLogic.cycle(elapsed: 2 * (3 + flip) + 1.5, duration: 3) == (0.5, 0))
    }

    @Test func aDurationOfZeroStillRuns() {
        let state = HourglassLoaderLogic.cycle(elapsed: 5, duration: 0)

        #expect(state.progress.isFinite)
        #expect(state.turn.isFinite)
    }

    @Test func reduceMotionHoldsTheSandInWholeSteps() {
        #expect(HourglassLoaderLogic.restingProgress(0, steps: 5) == 0)
        #expect(HourglassLoaderLogic.restingProgress(0.5, steps: 5) == 0.4)
        #expect(HourglassLoaderLogic.restingProgress(0.99, steps: 5) == 0.8)
        #expect(HourglassLoaderLogic.restingProgress(1, steps: 5) == 1)
        #expect(HourglassLoaderLogic.restingProgress(-1, steps: 5) == 0)
        #expect(HourglassLoaderLogic.restingProgress(.nan, steps: 5) == 0)
    }

    @Test(arguments: [0, 0.4, 2.2, 6, .infinity])
    func reduceMotionRestsOnEachLevelAfterItsCrossfade(duration: Double) {
        let interval = HourglassLoaderLogic.restingInterval(duration: duration, steps: 4)

        #expect(interval >= HourglassLoaderLogic.restingFade + 0.5)
        #expect(interval.isFinite)
    }

    @Test func reduceMotionStepsThroughALongRunAtItsOwnPace() {
        #expect(HourglassLoaderLogic.restingInterval(duration: 12, steps: 4) == 3)
    }
}
