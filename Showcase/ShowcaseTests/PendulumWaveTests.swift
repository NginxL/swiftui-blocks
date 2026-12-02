// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct PendulumWaveTests {
    private let tolerance = 0.000_001

    @Test func eachShorterPendulumFitsOneMoreSwingIntoTheCycle() {
        let base = Double(PendulumWaveLogic.baseSwings)

        #expect(abs(PendulumWaveLogic.period(of: 0, cycle: 30) - 30 / base) < tolerance)
        #expect(abs(PendulumWaveLogic.period(of: 1, cycle: 30) - 30 / (base + 1)) < tolerance)
        #expect(abs(PendulumWaveLogic.period(of: 14, cycle: 30) - 30 / (base + 14)) < tolerance)
    }

    @Test func aStringGrowsWithTheSquareOfItsPeriod() {
        let ratio = PendulumWaveLogic.period(of: 9, cycle: 30) / PendulumWaveLogic.period(of: 0, cycle: 30)

        #expect(PendulumWaveLogic.length(of: 0) == 1)
        #expect(abs(PendulumWaveLogic.length(of: 9) - ratio * ratio) < tolerance)
        #expect(PendulumWaveLogic.length(of: 10) < PendulumWaveLogic.length(of: 9))
    }

    @Test func everyPendulumStartsFromTheSameAngle() {
        let angles = (0..<15).map { PendulumWaveLogic.angle(of: $0, at: 0, cycle: 30) }

        #expect(angles.allSatisfy { abs($0 - PendulumWaveLogic.amplitude) < tolerance })
    }

    @Test(arguments: [30.0, 60.0, 300.0])
    func everyPendulumIsBackAtTheStartAfterEachCycle(time: Double) {
        let angles = (0..<15).map { PendulumWaveLogic.angle(of: $0, at: time, cycle: 30) }

        #expect(angles.allSatisfy { abs($0 - PendulumWaveLogic.amplitude) < tolerance })
    }

    @Test func halfwayThroughTheCycleNeighboursSwingOpposite() {
        let first = PendulumWaveLogic.angle(of: 0, at: 15, cycle: 30)
        let second = PendulumWaveLogic.angle(of: 1, at: 15, cycle: 30)

        #expect(abs(first + second) < tolerance)
        #expect(abs(abs(first) - PendulumWaveLogic.amplitude) < tolerance)
    }

    @Test func midCycleThePendulumsAreOutOfStep() {
        let angles = (0..<15).map { PendulumWaveLogic.angle(of: $0, at: 4, cycle: 30) }

        #expect((angles.max() ?? 0) - (angles.min() ?? 0) > PendulumWaveLogic.amplitude)
        #expect(angles.contains { $0 < 0 })
    }

    @Test func theStillFrameShowsAWaveRatherThanALine() {
        let time = PendulumWaveLogic.stillTime(cycle: 30)
        let angles = (0..<15).map { PendulumWaveLogic.angle(of: $0, at: time, cycle: 30) }

        #expect(time > 0 && time < 30)
        #expect((angles.max() ?? 0) - (angles.min() ?? 0) > PendulumWaveLogic.amplitude)
    }

    @Test(arguments: [0.0, -5.0, Double.nan, Double.infinity])
    func anInvalidCycleRestsAtTheStart(cycle: Double) {
        #expect(PendulumWaveLogic.angle(of: 3, at: 7, cycle: cycle) == PendulumWaveLogic.amplitude)
        #expect(PendulumWaveLogic.period(of: 3, cycle: cycle) == 0)
    }

    @Test func anInvalidTimeRestsAtTheStart() {
        #expect(PendulumWaveLogic.angle(of: 3, at: .nan, cycle: 30) == PendulumWaveLogic.amplitude)
    }

    @Test func aNegativeIndexCountsAsTheLongestPendulum() {
        #expect(PendulumWaveLogic.length(of: -2) == 1)
    }
}
