// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct InteractiveDotGridBackgroundTests {
    private let touch = CGPoint(x: 200, y: 300)
    private let radius = 120.0
    private var strength: Double { radius * InteractiveDotGridBackgroundLogic.pushShare }

    private func push(atDistance distance: Double) -> CGSize {
        InteractiveDotGridBackgroundLogic.push(
            of: CGPoint(x: touch.x + distance, y: touch.y),
            from: touch,
            radius: radius,
            strength: strength
        )
    }

    // MARK: - Push

    @Test(arguments: [120.0, 120.5, 500])
    func aDotAtOrBeyondTheRadiusStaysPut(distance: Double) {
        #expect(push(atDistance: distance) == .zero)
    }

    @Test func aDotRightUnderTheFingerStaysPut() {
        #expect(push(atDistance: 0) == .zero)
    }

    @Test func thePushNeverExceedsTheStrength() {
        let distances = [0.0001, 0.5] + stride(from: 1.0, to: radius, by: 1).map { $0 }

        let pushes = distances.map { push(atDistance: $0) }

        #expect(pushes.allSatisfy { $0.width.isFinite && $0.height.isFinite })
        #expect(pushes.allSatisfy { hypot($0.width, $0.height) <= strength + 1e-9 })
    }

    @Test func aDotIsPushedAwayFromTheFinger() {
        let above = InteractiveDotGridBackgroundLogic.push(
            of: CGPoint(x: touch.x, y: touch.y - 40),
            from: touch,
            radius: radius,
            strength: strength
        )

        #expect(push(atDistance: 40).width > 0)
        #expect(push(atDistance: -40).width < 0)
        #expect(above.height < 0)
        #expect(abs(above.width) < 1e-9)
    }

    @Test func thePushIsStrongestHalfwayToTheRadius() {
        let halfway = push(atDistance: radius / 2).width

        #expect(abs(halfway - strength) < 1e-9)
        #expect(push(atDistance: radius / 4).width < halfway)
        #expect(push(atDistance: radius * 0.9).width < halfway)
    }

    @Test func neighbouringDotsNeverSwapPlacesEvenAtThePressOvershoot() throws {
        let press = stride(from: 0.0, through: 1.5, by: 0.01).map { 1 - InteractiveDotGridBackgroundLogic.release(after: $0) }
        let overshoot = try #require(press.max())

        let positions = stride(from: 0.0, through: radius, by: 0.5).map { $0 + push(atDistance: $0).width * overshoot }

        #expect(zip(positions, positions.dropFirst()).allSatisfy { $0 < $1 })
    }

    @Test(arguments: [0, -50, .infinity, .nan] as [Double])
    func aRadiusThatCannotReachPushesNothing(radius: Double) {
        let push = InteractiveDotGridBackgroundLogic.push(
            of: CGPoint(x: touch.x + 10, y: touch.y),
            from: touch,
            radius: radius,
            strength: 30
        )

        #expect(push == .zero)
    }

    // MARK: - Influence

    @Test func theInfluenceFadesFromTheFingerToTheRadius() {
        let near = InteractiveDotGridBackgroundLogic.influence(distance: 30, radius: radius)
        let far = InteractiveDotGridBackgroundLogic.influence(distance: 90, radius: radius)

        #expect(InteractiveDotGridBackgroundLogic.influence(distance: 0, radius: radius) == 1)
        #expect(near > far && far > 0)
        #expect(InteractiveDotGridBackgroundLogic.influence(distance: radius, radius: radius) == 0)
        #expect(InteractiveDotGridBackgroundLogic.influence(distance: 10, radius: 0) == 0)
    }

    // MARK: - Spring

    @Test func theTouchLetsGoWithASpringThatSettles() throws {
        let samples = stride(from: 0.0, through: 1.5, by: 0.01).map(InteractiveDotGridBackgroundLogic.release(after:))
        let deepest = try #require(samples.min())

        #expect(InteractiveDotGridBackgroundLogic.release(after: 0) == 1)
        #expect(InteractiveDotGridBackgroundLogic.release(after: -1) == 1)
        #expect(deepest < -0.05)
        #expect(abs(InteractiveDotGridBackgroundLogic.release(after: 1.5)) < 0.001)
    }

    // MARK: - Hand-off

    @Test func aPointerLetGoSpringsBackWhileANewTouchPresses() throws {
        let pointer = CGPoint(x: 120, y: 500)

        let fingers = InteractiveDotGridBackgroundLogic.fingers(
            touch: (touch, 0.05),
            pointer: nil,
            released: [(pointer, 0.05)],
            reduceMotion: false
        )

        let pressing = try #require(fingers.first)
        let releasing = try #require(fingers.last)
        #expect(fingers.count == 2)
        #expect(pressing.point == touch)
        #expect(releasing.point == pointer)
        #expect(abs(releasing.strength - InteractiveDotGridBackgroundLogic.release(after: 0.05)) < 1e-9)
        #expect(releasing.strength > 0.5)
    }

    @Test func thePointerActsAtFullStrengthOnlyWhileNoFingerIsDown() throws {
        let pointer = CGPoint(x: 120, y: 500)

        let withoutTouch = InteractiveDotGridBackgroundLogic.fingers(touch: nil, pointer: pointer, released: [], reduceMotion: false)
        let withTouch = InteractiveDotGridBackgroundLogic.fingers(touch: (touch, 1), pointer: pointer, released: [], reduceMotion: false)

        let only = try #require(withoutTouch.first)
        #expect(withoutTouch.count == 1)
        #expect(only.point == pointer && only.strength == 1)
        #expect(withTouch.map(\.point) == [touch])
    }

    @Test func aPointLetGoSettlesWithinASecondAndAHalf() throws {
        let fingers = InteractiveDotGridBackgroundLogic.fingers(touch: nil, pointer: nil, released: [(touch, 1.5)], reduceMotion: false)

        let releasing = try #require(fingers.first)
        #expect(abs(releasing.strength) < 0.001)
    }

    @Test func withReduceMotionAPointLetGoStopsActingAtOnce() {
        let fingers = InteractiveDotGridBackgroundLogic.fingers(
            touch: (touch, 0),
            pointer: nil,
            released: [(CGPoint(x: 120, y: 500), 0)],
            reduceMotion: true
        )

        #expect(fingers.map(\.point) == [touch])
        #expect(fingers.map(\.strength) == [1])
    }

    // MARK: - Ring

    @Test func theRingIsStrongestAtItsFront() {
        let age = 0.4
        let front = age * InteractiveDotGridBackgroundLogic.ringSpeed

        let atFront = InteractiveDotGridBackgroundLogic.ring(distance: front, age: age)
        let behind = InteractiveDotGridBackgroundLogic.ring(distance: front - 60, age: age)
        let ahead = InteractiveDotGridBackgroundLogic.ring(distance: front + 60, age: age)

        #expect(atFront > behind && atFront > ahead)
        #expect(atFront <= 1)
    }

    @Test(arguments: [-0.1, InteractiveDotGridBackgroundLogic.ringLifetime, 5])
    func theRingActsOnlyDuringItsLifetime(age: Double) {
        let front = max(age, 0) * InteractiveDotGridBackgroundLogic.ringSpeed

        #expect(InteractiveDotGridBackgroundLogic.ring(distance: front, age: age) == 0)
    }

    // MARK: - Tap

    @Test(arguments: [(CGSize.zero, true), (CGSize(width: 4, height: -3), true), (CGSize(width: 0, height: 30), false)])
    func onlyATouchThatBarelyMovesIsATap(translation: CGSize, isTap: Bool) {
        #expect(InteractiveDotGridBackgroundLogic.isTap(translation: translation) == isTap)
    }

    // MARK: - Layout

    @Test func theGridIsCenteredAndCoversTheSize() throws {
        let grid = try #require(InteractiveDotGridBackgroundLogic.grid(in: CGSize(width: 100, height: 50), spacing: 20))

        #expect(grid.columns == 7)
        #expect(grid.rows == 4)
        #expect(grid.origin.x == CGFloat(-10))
        #expect(grid.origin.y == CGFloat(-5))
    }

    @Test(arguments: [0, -24, .infinity, .nan] as [Double])
    func spacingThatCannotLayOutAGridGivesNoDots(spacing: Double) {
        #expect(InteractiveDotGridBackgroundLogic.grid(in: CGSize(width: 100, height: 50), spacing: spacing) == nil)
    }
}
