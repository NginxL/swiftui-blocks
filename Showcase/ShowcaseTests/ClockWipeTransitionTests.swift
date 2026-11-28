// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct ClockWipeTransitionTests {
    private let square = CGRect(x: 0, y: 0, width: 100, height: 100)
    private let upperRight = CGPoint(x: 70, y: 20)
    private let upperLeft = CGPoint(x: 30, y: 20)

    // MARK: - End angle

    @Test func clockwiseSweepAddsToTheStart() {
        let end = ClockWipeTransitionLogic.endAngle(progress: 0.25, startAngle: .degrees(90), clockwise: true)

        #expect(end.degrees == 180)
    }

    @Test func counterclockwiseSweepSubtractsFromTheStart() {
        let end = ClockWipeTransitionLogic.endAngle(progress: 0.5, startAngle: .degrees(90), clockwise: false)

        #expect(end.degrees == -90)
    }

    @Test func progressOutsideTheRangeIsClamped() {
        let past = ClockWipeTransitionLogic.endAngle(progress: 1.4, startAngle: .zero, clockwise: true)
        let before = ClockWipeTransitionLogic.endAngle(progress: -0.3, startAngle: .degrees(45), clockwise: true)

        #expect(past.degrees == 360)
        #expect(before.degrees == 45)
    }

    // MARK: - Cover radius

    @Test func coverRadiusIsHalfTheDiagonal() {
        #expect(ClockWipeTransitionLogic.coverRadius(in: CGSize(width: 60, height: 80)) == 50)
    }

    @Test(arguments: [CGSize(width: 402, height: 874), CGSize(width: 900, height: 120), CGSize(width: 50, height: 50)])
    func fullSliceCoversEveryCorner(size: CGSize) {
        let rect = CGRect(origin: .zero, size: size)
        let slice = ClockWipeTransitionLogic.slice(in: rect, leading: 1, trailing: 0, startAngle: .degrees(37), clockwise: true)
        let inset: CGFloat = 0.5

        #expect(slice.contains(CGPoint(x: rect.midX, y: rect.midY)))
        #expect(slice.contains(CGPoint(x: inset, y: inset)))
        #expect(slice.contains(CGPoint(x: size.width - inset, y: inset)))
        #expect(slice.contains(CGPoint(x: inset, y: size.height - inset)))
        #expect(slice.contains(CGPoint(x: size.width - inset, y: size.height - inset)))
    }

    @Test func fullSliceLeavesAShadowOutsideTheViewUnclipped() {
        let slice = ClockWipeTransitionLogic.slice(in: square, leading: 1, trailing: 0, startAngle: .zero, clockwise: true)

        #expect(slice.contains(CGPoint(x: -40, y: -40)))
        #expect(slice.contains(CGPoint(x: 150, y: 130)))
    }

    // MARK: - Hands

    @Test func handsOpenFromTheStartAndCloseAtTheEnd() {
        let appearing = ClockWipeTransitionLogic.hands(for: .willAppear)
        let shown = ClockWipeTransitionLogic.hands(for: .identity)
        let gone = ClockWipeTransitionLogic.hands(for: .didDisappear)

        #expect(appearing.leading == 0 && appearing.trailing == 0)
        #expect(shown.leading == 1 && shown.trailing == 0)
        #expect(gone.leading == 1 && gone.trailing == 1)
    }

    // MARK: - Slice

    @Test func emptySliceHidesEverything() {
        let before = ClockWipeTransitionLogic.slice(in: square, leading: 0, trailing: 0, startAngle: .zero, clockwise: true)
        let after = ClockWipeTransitionLogic.slice(in: square, leading: 1, trailing: 1, startAngle: .zero, clockwise: true)

        #expect(!before.contains(upperRight))
        #expect(!before.contains(upperLeft))
        #expect(!after.contains(upperRight))
        #expect(!after.contains(upperLeft))
    }

    @Test func clockwiseQuarterFromTwelveCoversTheUpperRight() {
        let slice = ClockWipeTransitionLogic.slice(in: square, leading: 0.25, trailing: 0, startAngle: .zero, clockwise: true)

        #expect(slice.contains(upperRight))
        #expect(!slice.contains(upperLeft))
    }

    @Test func counterclockwiseQuarterFromTwelveCoversTheUpperLeft() {
        let slice = ClockWipeTransitionLogic.slice(in: square, leading: 0.25, trailing: 0, startAngle: .zero, clockwise: false)

        #expect(slice.contains(upperLeft))
        #expect(!slice.contains(upperRight))
    }

    @Test func removalKeepsWhatTheHandHasNotPassed() {
        let slice = ClockWipeTransitionLogic.slice(in: square, leading: 1, trailing: 0.25, startAngle: .zero, clockwise: true)

        #expect(!slice.contains(upperRight))
        #expect(slice.contains(upperLeft))
        #expect(slice.contains(CGPoint(x: 70, y: 80)))
    }

    @Test(arguments: [0.1, 0.4, 0.65, 0.9])
    func insertionAndRemovalMeetAlongTheHand(progress: Double) {
        let shown = slice(hands(from: .willAppear, to: .identity, at: progress))
        let hidden = slice(hands(from: .identity, to: .didDisappear, at: progress))

        for point in probes {
            #expect(shown.contains(point) != hidden.contains(point))
        }
    }

    @Test(arguments: [0.2, 0.5, 0.8])
    func reversingAnInsertionStartsFromTheSliceItShows(progress: Double) {
        let interrupted = hands(from: .willAppear, to: .identity, at: progress)
        let reversed = hands(from: interrupted, to: ClockWipeTransitionLogic.hands(for: .didDisappear), at: 0.001)

        expectSameRegion(slice(interrupted), slice(reversed))
    }

    @Test(arguments: [0.2, 0.5, 0.8])
    func reversingARemovalStartsFromTheSliceItShows(progress: Double) {
        let interrupted = hands(from: .identity, to: .didDisappear, at: progress)
        let reversed = hands(from: interrupted, to: ClockWipeTransitionLogic.hands(for: .identity), at: 0.001)

        expectSameRegion(slice(interrupted), slice(reversed))
    }

    // MARK: - Helpers

    private typealias Hands = (leading: Double, trailing: Double)

    private var probes: [CGPoint] {
        [upperRight, upperLeft, CGPoint(x: 20, y: 70), CGPoint(x: 80, y: 75), CGPoint(x: 45, y: 95), CGPoint(x: 90, y: 45)]
    }

    private func hands(from start: TransitionPhase, to end: TransitionPhase, at fraction: Double) -> Hands {
        hands(from: ClockWipeTransitionLogic.hands(for: start), to: ClockWipeTransitionLogic.hands(for: end), at: fraction)
    }

    private func hands(from start: Hands, to end: Hands, at fraction: Double) -> Hands {
        (
            leading: start.leading + (end.leading - start.leading) * fraction,
            trailing: start.trailing + (end.trailing - start.trailing) * fraction
        )
    }

    private func slice(_ hands: Hands) -> Path {
        ClockWipeTransitionLogic.slice(in: square, leading: hands.leading, trailing: hands.trailing, startAngle: .degrees(90), clockwise: true)
    }

    private func expectSameRegion(_ first: Path, _ second: Path) {
        for point in probes {
            #expect(first.contains(point) == second.contains(point))
        }
    }
}
