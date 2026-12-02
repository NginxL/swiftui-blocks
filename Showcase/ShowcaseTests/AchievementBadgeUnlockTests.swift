// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct AchievementBadgeUnlockTests {
    // MARK: - State

    @Test func noStepsDoneIsLocked() {
        #expect(AchievementBadgeUnlockState(completed: 0, of: 5) == .locked)
    }

    @Test func someStepsDoneIsInProgress() {
        #expect(AchievementBadgeUnlockState(completed: 3, of: 5) == .inProgress(completed: 3, total: 5))
    }

    @Test func reachingTheGoalUnlocks() {
        #expect(AchievementBadgeUnlockState(completed: 5, of: 5) == .unlocked)
        #expect(AchievementBadgeUnlockState(completed: 7, of: 5) == .unlocked)
    }

    @Test func aGoalOfZeroOrLessIsLocked() {
        #expect(AchievementBadgeUnlockState(completed: 2, of: 0) == .locked)
        #expect(AchievementBadgeUnlockState(completed: 2, of: -3) == .locked)
    }

    @Test func progressIsTheFractionOfTheGoal() {
        #expect(AchievementBadgeUnlockState.inProgress(completed: 3, total: 5).progress == 0.6)
        #expect(AchievementBadgeUnlockState.locked.progress == 0)
        #expect(AchievementBadgeUnlockState.unlocked.progress == 1)
    }

    @Test func progressStaysBetweenZeroAndOne() {
        #expect(AchievementBadgeUnlockState.inProgress(completed: 9, total: 5).progress == 1)
        #expect(AchievementBadgeUnlockState.inProgress(completed: -2, total: 5).progress == 0)
        #expect(AchievementBadgeUnlockState.inProgress(completed: 2, total: 0).progress == 0)
    }

    @Test func onlyTheUnlockedStateIsUnlocked() {
        #expect(AchievementBadgeUnlockState.unlocked.isUnlocked)
        #expect(!AchievementBadgeUnlockState.locked.isUnlocked)
        #expect(!AchievementBadgeUnlockState.inProgress(completed: 4, total: 5).isUnlocked)
    }

    @Test func theStateReadsAsText() {
        #expect(String(localized: AchievementBadgeUnlockState.locked.title) == "Locked")
        #expect(String(localized: AchievementBadgeUnlockState.unlocked.title) == "Unlocked")
        #expect(String(localized: AchievementBadgeUnlockState.inProgress(completed: 3, total: 5).title) == "3 of 5")
    }

    // MARK: - Scallops

    private let rect = CGRect(x: 0, y: 0, width: 200, height: 200)
    private let center = CGPoint(x: 100, y: 100)

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }

    @Test(arguments: [3, 8, 12, 20])
    func everyScallopHasATipAndAValley(count: Int) {
        let points = AchievementBadgeUnlockScallop.points(count: count, depth: 0.1, in: rect)

        #expect(points.count == count * 2)
    }

    @Test func fewerThanThreeScallopsGivesThree() {
        let points = AchievementBadgeUnlockScallop.points(count: 1, depth: 0.1, in: rect)

        #expect(points.count == 6)
    }

    @Test func theFirstTipIsStraightAboveTheCenter() throws {
        let points = AchievementBadgeUnlockScallop.points(count: 12, depth: 0.1, in: rect)
        let tip = try #require(points.first)

        #expect(abs(tip.x - center.x) < 0.001)
        #expect(tip.y < center.y)
    }

    @Test func theValleysSitAtTheDepthBelowTheEdge() {
        let points = AchievementBadgeUnlockScallop.points(count: 12, depth: 0.1, in: rect)
        let valleys = points.enumerated().filter { $0.offset.isMultiple(of: 2) == false }.map(\.element)

        #expect(valleys.count == 12)
        #expect(valleys.allSatisfy { abs(distance($0, center) - 90) < 0.001 })
    }

    @Test func eachScallopPeaksOnTheEdgeOfTheRect() {
        let points = AchievementBadgeUnlockScallop.points(count: 12, depth: 0.1, in: rect)

        for index in stride(from: 0, to: points.count, by: 2) {
            let previous = points[(index + points.count - 1) % points.count]
            let control = points[index]
            let next = points[index + 1]
            let peak = CGPoint(
                x: 0.25 * previous.x + 0.5 * control.x + 0.25 * next.x,
                y: 0.25 * previous.y + 0.5 * control.y + 0.25 * next.y
            )
            #expect(abs(distance(peak, center) - 100) < 0.001)
        }
    }

    @Test func theDepthIsKeptToHalfTheRadius() {
        let points = AchievementBadgeUnlockScallop.points(count: 12, depth: 0.9, in: rect)

        #expect(abs(distance(points[1], center) - 50) < 0.001)
    }
}
