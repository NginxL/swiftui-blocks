// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import SwiftUI
import Testing
@testable import Showcase

struct MeteorShowerBackgroundTests {
    private let size = CGSize(width: 402, height: 874)
    private let angle = Angle.degrees(35)
    private let meteor = MeteorShowerBackgroundMeteor(lane: 0.4, speed: 400, length: 120, delay: 1, phase: 0)

    // MARK: - Generation

    @Test func theSameSeedGivesTheSameMeteors() {
        let first = MeteorShowerBackgroundLogic.meteors(count: 24, seed: 9, speeds: 200...600)
        let second = MeteorShowerBackgroundLogic.meteors(count: 24, seed: 9, speeds: 200...600)

        #expect(first == second)
    }

    @Test func anotherSeedGivesOtherMeteors() {
        let first = MeteorShowerBackgroundLogic.meteors(count: 24, seed: 9, speeds: 200...600)
        let second = MeteorShowerBackgroundLogic.meteors(count: 24, seed: 10, speeds: 200...600)

        #expect(first != second)
    }

    @Test func aLargerCountKeepsTheFirstMeteors() {
        let few = MeteorShowerBackgroundLogic.meteors(count: 5, seed: 3, speeds: 200...600)
        let many = MeteorShowerBackgroundLogic.meteors(count: 30, seed: 3, speeds: 200...600)

        #expect(Array(many.prefix(5)) == few)
    }

    @Test(arguments: [(-4, 0), (0, 0), (12, 12), (10_000, MeteorShowerBackgroundLogic.maximumCount)])
    func theCountIsClamped(count: Int, expected: Int) {
        #expect(MeteorShowerBackgroundLogic.meteors(count: count, seed: 1, speeds: 200...600).count == expected)
    }

    @Test func everyMeteorStaysInsideItsRanges() {
        let meteors = MeteorShowerBackgroundLogic.meteors(count: 200, seed: 42, speeds: 250...500)

        #expect(meteors.allSatisfy { (250...500).contains($0.speed) })
        #expect(meteors.allSatisfy { MeteorShowerBackgroundLogic.lengths.contains($0.length) })
        #expect(meteors.allSatisfy { MeteorShowerBackgroundLogic.delays.contains($0.delay) })
        #expect(meteors.allSatisfy { (0..<1).contains($0.lane) && (0..<1).contains($0.phase) })
    }

    @Test(arguments: [0.0...0.0, -50.0...(-10.0), 0.0...Double.infinity])
    func aSpeedRangeThatCannotMoveStillGivesAPositiveFiniteSpeed(speeds: ClosedRange<Double>) {
        let meteors = MeteorShowerBackgroundLogic.meteors(count: 10, seed: 5, speeds: speeds)

        #expect(meteors.allSatisfy { $0.speed.isFinite && $0.speed >= MeteorShowerBackgroundLogic.minimumSpeed })
    }

    // MARK: - Position

    @Test func aMeteorWaitsOutItsDelayBeforeItFlies() throws {
        let waiting = MeteorShowerBackgroundLogic.progress(of: meteor, at: 0.5, in: size, angle: angle)
        let starting = try #require(MeteorShowerBackgroundLogic.progress(of: meteor, at: 1, in: size, angle: angle))

        #expect(waiting == nil)
        #expect(abs(starting) < 1e-9)
    }

    @Test func aMeteorCrossesAtItsSpeed() throws {
        let travel = MeteorShowerBackgroundLogic.travel(of: meteor, in: size, angle: angle)
        let halfway = 1 + travel / meteor.speed / 2

        let progress = try #require(MeteorShowerBackgroundLogic.progress(of: meteor, at: halfway, in: size, angle: angle))

        #expect(abs(progress - 0.5) < 1e-9)
    }

    @Test(arguments: [0.0, 1.3, 2.9, 12.7, -4.2, 800_000_000.25])
    func theFlightStartsAgainAfterOnePeriod(time: Double) {
        let period = MeteorShowerBackgroundLogic.period(of: meteor, in: size, angle: angle)

        let now = MeteorShowerBackgroundLogic.progress(of: meteor, at: time, in: size, angle: angle)
        let later = MeteorShowerBackgroundLogic.progress(of: meteor, at: time + period, in: size, angle: angle)

        #expect((now == nil) == (later == nil))
        #expect(abs((now ?? 0) - (later ?? 0)) < 1e-4)
    }

    @Test func aPhaseRunsTheMeteorAheadOfItsCycle() throws {
        let ahead = MeteorShowerBackgroundMeteor(lane: 0.4, speed: 400, length: 120, delay: 1, phase: 0.3)
        let period = MeteorShowerBackgroundLogic.period(of: meteor, in: size, angle: angle)

        let shifted = try #require(MeteorShowerBackgroundLogic.progress(of: ahead, at: 1, in: size, angle: angle))
        let later = try #require(MeteorShowerBackgroundLogic.progress(of: meteor, at: 1 + 0.3 * period, in: size, angle: angle))

        #expect(shifted > 0.1)
        #expect(abs(shifted - later) < 1e-9)
    }

    @Test(arguments: [Angle.degrees(0), .degrees(35), .degrees(-60), .degrees(90)])
    func theFirstAndLastLanesLieOnOppositeSidesOfTheCentre(angle: Angle) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let first = MeteorShowerBackgroundMeteor(lane: 0, speed: 400, length: 120, delay: 1, phase: 0)
        let last = MeteorShowerBackgroundMeteor(lane: 1, speed: 400, length: 120, delay: 1, phase: 0)

        let sides = [first, last].map { meteor in
            let streak = MeteorShowerBackgroundLogic.streak(of: meteor, progress: 0.5, in: size, angle: angle)
            let flight = CGVector(dx: streak.head.x - streak.tail.x, dy: streak.head.y - streak.tail.y)
            return flight.dx * (streak.head.y - center.y) - flight.dy * (streak.head.x - center.x)
        }

        #expect(sides[0] * sides[1] < 0)
        #expect(abs(sides[0] + sides[1]) < 1e-6)
    }

    @Test(arguments: [-0.001, -3.7, -1_000.5])
    func aNegativeTimeStillGivesAProgressInsideTheFlight(time: Double) {
        let flying = MeteorShowerBackgroundMeteor(lane: 0.5, speed: 300, length: 100, delay: 0, phase: 0.3)

        let progress = MeteorShowerBackgroundLogic.progress(of: flying, at: time, in: size, angle: angle)

        #expect(progress.map { (0...1).contains($0) } == true)
    }

    @Test(arguments: [Angle.degrees(0), .degrees(35), .degrees(-60), .degrees(90)])
    func aMeteorEntersAndLeavesOutsideTheCanvas(angle: Angle) {
        let canvas = CGRect(origin: .zero, size: size)

        let entry = MeteorShowerBackgroundLogic.streak(of: meteor, progress: 0, in: size, angle: angle)
        let exit = MeteorShowerBackgroundLogic.streak(of: meteor, progress: 1, in: size, angle: angle)

        #expect(!canvas.insetBy(dx: 1, dy: 1).contains(entry.head))
        #expect(!canvas.insetBy(dx: 1, dy: 1).contains(exit.tail))
        #expect(canvas.contains(MeteorShowerBackgroundLogic.streak(of: meteor, progress: 0.5, in: size, angle: angle).head))
    }

    @Test func noAngleFallsStraightDown() {
        let early = MeteorShowerBackgroundLogic.streak(of: meteor, progress: 0.25, in: size, angle: .zero)
        let late = MeteorShowerBackgroundLogic.streak(of: meteor, progress: 0.75, in: size, angle: .zero)

        #expect(abs(early.head.x - late.head.x) < 1e-9)
        #expect(late.head.y > early.head.y)
        #expect(abs(early.head.y - early.tail.y - CGFloat(meteor.length)) < 1e-9)
    }

    @Test func aPositiveAngleDriftsTowardTheLeft() {
        let early = MeteorShowerBackgroundLogic.streak(of: meteor, progress: 0.25, in: size, angle: angle)
        let late = MeteorShowerBackgroundLogic.streak(of: meteor, progress: 0.75, in: size, angle: angle)

        #expect(late.head.x < early.head.x)
        #expect(late.head.y > early.head.y)
    }

    @Test(arguments: [CGSize.zero, CGSize(width: -10, height: 40), CGSize(width: 40, height: 0)])
    func anEmptyCanvasShowsNoMeteor(size: CGSize) {
        let flying = MeteorShowerBackgroundMeteor(lane: 0.5, speed: 300, length: 100, delay: 0, phase: 0.3)

        #expect(MeteorShowerBackgroundLogic.progress(of: flying, at: 2, in: size, angle: angle) == nil)
    }
}
