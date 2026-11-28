// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct PatternLockGridTests {
    private let secret = [0, 1, 2, 4, 6, 7, 8]

    private func entry(joining dots: [Int]) -> PatternLockGridEntry {
        var entry = PatternLockGridEntry()
        for dot in dots {
            entry.join(dot)
        }
        return entry
    }

    // MARK: - The dot near a point

    @Test func aPointCloseToADotFindsThatDot() {
        #expect(PatternLockGridLogic.dot(near: CGPoint(x: 0.5, y: 0.5)) == 4)
        #expect(PatternLockGridLogic.dot(near: CGPoint(x: 0.2, y: 0.12)) == 0)
        #expect(PatternLockGridLogic.dot(near: CGPoint(x: 0.9, y: 0.8)) == 8)
    }

    @Test func aPointBetweenDotsFindsNone() {
        #expect(PatternLockGridLogic.dot(near: CGPoint(x: 1.0 / 3, y: 1.0 / 3)) == nil)
        #expect(PatternLockGridLogic.dot(near: CGPoint(x: 0.5, y: 2.0 / 3)) == nil)
    }

    @Test func aPointOutsideTheGridFindsNone() {
        #expect(PatternLockGridLogic.dot(near: CGPoint(x: -0.05, y: 0.5)) == nil)
        #expect(PatternLockGridLogic.dot(near: CGPoint(x: 0.5, y: 1.2)) == nil)
    }

    @Test func theDotsGoRowByRowFromTheTopLeft() {
        #expect(PatternLockGridLogic.center(of: 0) == CGPoint(x: 1.0 / 6, y: 1.0 / 6))
        #expect(PatternLockGridLogic.center(of: 2) == CGPoint(x: 5.0 / 6, y: 1.0 / 6))
        #expect(PatternLockGridLogic.center(of: 6) == CGPoint(x: 1.0 / 6, y: 5.0 / 6))
    }

    // MARK: - The skipped middle dot

    @Test func aStraightJumpHasTheDotItPassesOver() {
        #expect(PatternLockGridLogic.middle(between: 0, and: 2) == 1)
        #expect(PatternLockGridLogic.middle(between: 0, and: 8) == 4)
        #expect(PatternLockGridLogic.middle(between: 6, and: 2) == 4)
        #expect(PatternLockGridLogic.middle(between: 1, and: 7) == 4)
        #expect(PatternLockGridLogic.middle(between: 5, and: 3) == 4)
    }

    @Test func neighboursAndOddAnglesHaveNoMiddleDot() {
        #expect(PatternLockGridLogic.middle(between: 0, and: 1) == nil)
        #expect(PatternLockGridLogic.middle(between: 0, and: 4) == nil)
        #expect(PatternLockGridLogic.middle(between: 0, and: 5) == nil)
        #expect(PatternLockGridLogic.middle(between: 3, and: 3) == nil)
    }

    @Test func jumpingOverADotJoinsItBeforeTheTarget() {
        #expect(entry(joining: [0, 2]).dots == [0, 1, 2])
        #expect(entry(joining: [6, 2]).dots == [6, 4, 2])
    }

    @Test func aMiddleDotAlreadyJoinedIsJumpedOver() {
        #expect(entry(joining: [1, 0, 2]).dots == [1, 0, 2])
    }

    // MARK: - No repeats

    @Test func aDotAlreadyJoinedIsNotJoinedAgain() {
        #expect(entry(joining: [0, 1, 0, 1, 4]).dots == [0, 1, 4])
    }

    @Test func onlyTheNineDotsCanBeJoined() {
        #expect(entry(joining: [-1, 9, 3]).dots == [3])
    }

    @Test func movingTheFingerJoinsTheDotsItComesNear() {
        var entry = PatternLockGridEntry()

        entry.move(to: PatternLockGridLogic.center(of: 4))
        entry.move(to: CGPoint(x: 0.7, y: 0.6))
        entry.move(to: PatternLockGridLogic.center(of: 8))
        entry.move(to: CGPoint(x: 0.9, y: 0.86))

        #expect(entry.dots == [4, 8])
        #expect(entry.finger == CGPoint(x: 0.9, y: 0.86))
    }

    // MARK: - The minimum length

    @Test func aShortPatternIsRejectedWithoutBeingCompared() {
        var entry = entry(joining: [0, 1, 2])
        var wasCompared = false

        entry.finish(minimumLength: 4) { _ in
            wasCompared = true
            return true
        }

        #expect(entry.phase == .rejected)
        #expect(!wasCompared)
    }

    @Test func aPatternOfTheMinimumLengthIsCompared() {
        var entry = entry(joining: [0, 1, 2, 5])

        entry.finish(minimumLength: 4) { $0 == [0, 1, 2, 5] }

        #expect(entry.phase == .accepted)
    }

    @Test func releasingWithoutADotDoesNothing() {
        var entry = PatternLockGridEntry()
        entry.move(to: CGPoint(x: 0.3, y: 0.3))

        entry.finish(minimumLength: 4) { _ in true }

        #expect(entry.phase == .drawing)
        #expect(entry.dots.isEmpty)
        #expect(entry.finger == nil)
    }

    // MARK: - Comparing with the stored pattern

    @Test func theStoredPatternIsAccepted() {
        var entry = entry(joining: secret)

        entry.finish(minimumLength: 4) { $0 == secret }

        #expect(entry.phase == .accepted)
        #expect(entry.finger == nil)
    }

    @Test(arguments: [[0, 3, 6, 7, 8], [8, 7, 6, 4, 2, 1, 0], [0, 1, 2, 4, 6, 7], [0, 1, 2, 4, 6, 7, 8, 5]])
    func anyOtherPatternIsRejected(dots: [Int]) {
        var entry = entry(joining: dots)

        entry.finish(minimumLength: 4) { $0 == secret }

        #expect(entry.phase == .rejected)
        #expect(entry.dots == dots)
    }

    @Test func aPatternIsFinishedOnlyOnce() {
        var entry = entry(joining: secret)
        entry.finish(minimumLength: 4) { $0 == secret }

        entry.finish(minimumLength: 4) { _ in false }

        #expect(entry.phase == .accepted)
    }

    @Test func aNewTouchAfterTheVerdictStartsOver() {
        var entry = entry(joining: [0, 3, 6, 7])
        entry.finish(minimumLength: 4) { _ in false }

        entry.move(to: PatternLockGridLogic.center(of: 2))

        #expect(entry.phase == .drawing)
        #expect(entry.dots == [2])
    }

    @Test func clearingEmptiesThePattern() {
        var entry = entry(joining: [0, 3, 6, 7])
        entry.finish(minimumLength: 4) { _ in false }

        entry.clear()

        #expect(entry == PatternLockGridEntry())
    }
}
