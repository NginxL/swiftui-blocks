// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct StopwatchWithLapsTests {
    private let english = Locale(identifier: "en_US")
    private let origin = Date(timeIntervalSinceReferenceDate: 1_000)

    private func at(_ seconds: TimeInterval) -> Date {
        origin.addingTimeInterval(seconds)
    }

    private func stopwatch(lapsAt splits: [TimeInterval]) -> StopwatchWithLapsState {
        var state = StopwatchWithLapsState()
        state.start(at: at(0))
        for split in splits {
            state.lap(at: at(split))
        }
        return state
    }

    // MARK: - Elapsed time

    @Test func aNewStopwatchIsResetAndStill() {
        let state = StopwatchWithLapsState()

        #expect(state.isReset)
        #expect(!state.isRunning)
        #expect(state.elapsed(at: at(50)) == 0)
    }

    @Test func elapsedGrowsWhileRunning() {
        var state = StopwatchWithLapsState()

        state.start(at: at(0))

        #expect(state.isRunning)
        #expect(state.elapsed(at: at(4.5)) == 4.5)
    }

    @Test func elapsedHoldsStillOnceStopped() {
        var state = StopwatchWithLapsState()
        state.start(at: at(0))

        state.stop(at: at(3))

        #expect(!state.isRunning)
        #expect(state.elapsed(at: at(60)) == 3)
    }

    @Test func elapsedAddsUpAcrossPauses() {
        var state = StopwatchWithLapsState()
        state.start(at: at(0))
        state.stop(at: at(3))

        state.start(at: at(10))

        #expect(state.elapsed(at: at(12)) == 5)
    }

    @Test func elapsedNeverGoesBelowWhatWasAlreadyCounted() {
        var state = StopwatchWithLapsState()
        state.start(at: at(0))
        state.stop(at: at(3))
        state.start(at: at(10))

        #expect(state.elapsed(at: at(9)) == 3)
    }

    @Test func startingTwiceKeepsTheFirstStart() {
        var state = StopwatchWithLapsState()
        state.start(at: at(0))

        state.start(at: at(5))

        #expect(state.elapsed(at: at(6)) == 6)
    }

    @Test func lapDoesNothingWhileStopped() {
        var state = stopwatch(lapsAt: [2])
        state.stop(at: at(3))

        state.lap(at: at(4))

        #expect(state.laps.count == 1)
    }

    @Test func resetClearsTimeAndLaps() {
        var state = stopwatch(lapsAt: [2, 5])
        state.stop(at: at(6))

        state.reset()

        #expect(state.isReset)
        #expect(state.laps.isEmpty)
        #expect(state.elapsed(at: at(10)) == 0)
    }

    @Test func resetDoesNothingWhileRunning() {
        var state = stopwatch(lapsAt: [2])

        state.reset()

        #expect(state.elapsed(at: at(6)) == 6)
        #expect(state.laps.count == 1)
    }

    // MARK: - Laps

    @Test func lapTimesComeFromTheSplitsNewestFirst() {
        let state = stopwatch(lapsAt: [2, 5, 9.5])

        #expect(state.laps == [
            StopwatchWithLapsLap(number: 3, time: 4.5, total: 9.5),
            StopwatchWithLapsLap(number: 2, time: 3, total: 5),
            StopwatchWithLapsLap(number: 1, time: 2, total: 2),
        ])
    }

    @Test func aLapAfterAPauseLeavesThePausedTimeOut() {
        var state = stopwatch(lapsAt: [2])
        state.stop(at: at(3))
        state.start(at: at(20))

        state.lap(at: at(21))

        #expect(state.laps.first == StopwatchWithLapsLap(number: 2, time: 2, total: 4))
    }

    @Test func noLapIsMarkedBeforeThree() {
        let laps = stopwatch(lapsAt: [2, 5]).laps

        #expect(StopwatchWithLapsLogic.extremes(of: laps) == nil)
    }

    @Test func fastestAndSlowestAreMarkedFromThreeLaps() throws {
        let laps = stopwatch(lapsAt: [3, 5, 9]).laps

        let extremes = try #require(StopwatchWithLapsLogic.extremes(of: laps))

        #expect(extremes.fastest == 2)
        #expect(extremes.slowest == 3)
    }

    @Test func theEarliestLapWinsATie() throws {
        let laps = stopwatch(lapsAt: [2, 4, 9, 11]).laps

        let extremes = try #require(StopwatchWithLapsLogic.extremes(of: laps))

        #expect(extremes.fastest == 1)
        #expect(extremes.slowest == 3)
    }

    @Test func theEarliestLapWinsATieForSlowest() throws {
        let laps = stopwatch(lapsAt: [5, 10, 12]).laps

        let extremes = try #require(StopwatchWithLapsLogic.extremes(of: laps))

        #expect(extremes.slowest == 1)
        #expect(extremes.fastest == 3)
    }

    @Test func noLapIsMarkedWhenAllAreEqual() {
        let laps = stopwatch(lapsAt: [2, 4, 6]).laps

        #expect(StopwatchWithLapsLogic.extremes(of: laps) == nil)
    }

    @Test func rankFollowsTheExtremes() {
        let laps = stopwatch(lapsAt: [3, 5, 9]).laps
        let extremes = StopwatchWithLapsLogic.extremes(of: laps)

        #expect(StopwatchWithLapsLogic.rank(of: 2, in: extremes) == .fastest)
        #expect(StopwatchWithLapsLogic.rank(of: 3, in: extremes) == .slowest)
        #expect(StopwatchWithLapsLogic.rank(of: 1, in: extremes) == nil)
    }

    // MARK: - Formatting

    @Test(arguments: [
        (0.0, "00:00.00"),
        (0.29, "00:00.29"),
        (5.999, "00:05.99"),
        (65.29, "01:05.29"),
        (3599.99, "59:59.99"),
        (3600.0, "1:00:00.00"),
        (3725.5, "1:02:05.50"),
        (-4.0, "00:00.00"),
    ])
    func digitsShowHundredthsAndSwitchToHoursPastAnHour(seconds: TimeInterval, expected: String) {
        #expect(StopwatchWithLapsLogic.text(seconds, locale: english) == expected)
    }

    @Test(arguments: [
        (0.0, "0.00 seconds"),
        (0.5, "0.50 seconds"),
        (65.29, "1 minute, 5.29 seconds"),
        (3725.0, "1 hour, 2 minutes, 5.00 seconds"),
    ])
    func spokenTimeUsesWholeWords(seconds: TimeInterval, expected: String) {
        #expect(StopwatchWithLapsLogic.spokenText(seconds, locale: english) == expected)
    }
}
