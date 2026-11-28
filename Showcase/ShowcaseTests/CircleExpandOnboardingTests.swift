// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct CircleExpandOnboardingTests {

    // MARK: - Covering radius

    @Test func theRadiusReachesTheFarthestCorner() {
        let radius = CircleExpandOnboardingLogic.coveringRadius(from: CGPoint(x: 300, y: 400), in: CGSize(width: 400, height: 500))

        #expect(radius == 500)
    }

    @Test func fromTheBottomCenterTheRadiusReachesATopCorner() {
        let radius = CircleExpandOnboardingLogic.coveringRadius(from: CGPoint(x: 300, y: 400), in: CGSize(width: 600, height: 450))

        #expect(radius == 500)
    }

    @Test func anOriginOutsideTheRectStillCoversIt() {
        let radius = CircleExpandOnboardingLogic.coveringRadius(from: CGPoint(x: -300, y: 0), in: CGSize(width: 300, height: 800))

        #expect(radius == 1000)
    }

    @Test func anEmptyRectNeedsNoRadius() {
        #expect(CircleExpandOnboardingLogic.coveringRadius(from: .zero, in: .zero) == 0)
    }

    // MARK: - Index

    @Test func theNextIndexFollowsTheCurrentOne() {
        #expect(CircleExpandOnboardingLogic.nextIndex(after: 1, count: 4) == 2)
    }

    @Test func theLastPageHasNoNextPage() {
        #expect(CircleExpandOnboardingLogic.nextIndex(after: 3, count: 4) == nil)
    }

    @Test func noPagesHaveNoNextPage() {
        #expect(CircleExpandOnboardingLogic.nextIndex(after: 0, count: 0) == nil)
    }

    @Test func anIndexBelowZeroIsTheFirstPage() {
        #expect(CircleExpandOnboardingLogic.clampedIndex(-2, count: 4) == 0)
    }

    @Test func anIndexPastTheEndIsTheLastPage() {
        #expect(CircleExpandOnboardingLogic.clampedIndex(9, count: 4) == 3)
    }

    @Test func withNoPagesTheIndexIsZero() {
        #expect(CircleExpandOnboardingLogic.clampedIndex(3, count: 0) == 0)
    }

    // MARK: - Move

    @Test func theNextPageExpands() {
        #expect(CircleExpandOnboardingLogic.move(from: 1, to: 2, count: 4, reduceMotion: false) == .expand)
    }

    @Test func skippingToTheEndExpands() {
        #expect(CircleExpandOnboardingLogic.move(from: 0, to: 3, count: 4, reduceMotion: false) == .expand)
    }

    @Test func goingBackCrossfades() {
        #expect(CircleExpandOnboardingLogic.move(from: 3, to: 0, count: 4, reduceMotion: false) == .crossfade)
    }

    @Test func withReduceMotionTheNextPageCrossfades() {
        #expect(CircleExpandOnboardingLogic.move(from: 1, to: 2, count: 4, reduceMotion: true) == .crossfade)
    }

    @Test func theSamePageDoesNotMove() {
        #expect(CircleExpandOnboardingLogic.move(from: 2, to: 2, count: 4, reduceMotion: false) == CircleExpandOnboardingMove.none)
    }

    @Test func anIndexPastTheEndOfTheLastPageDoesNotMove() {
        #expect(CircleExpandOnboardingLogic.move(from: 3, to: 7, count: 4, reduceMotion: false) == CircleExpandOnboardingMove.none)
    }

    @Test func anIndexPastTheEndMovesToTheLastPage() {
        #expect(CircleExpandOnboardingLogic.move(from: 1, to: 7, count: 4, reduceMotion: false) == .expand)
    }

    @Test func noPagesDoNotMove() {
        #expect(CircleExpandOnboardingLogic.move(from: 0, to: 1, count: 0, reduceMotion: false) == CircleExpandOnboardingMove.none)
    }
}
