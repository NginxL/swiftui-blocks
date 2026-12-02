// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct CubePagerTransitionTests {
    @Test func theCenteredPageFacesForward() {
        #expect(CubePagerTransitionLogic.angle(offset: 0) == 0)
    }

    @Test func halfAPageAwayTurnsHalfWay() {
        #expect(CubePagerTransitionLogic.angle(offset: 0.5) == 45)
        #expect(CubePagerTransitionLogic.angle(offset: -0.5) == -45)
    }

    @Test(arguments: [1.0, 1.7, 40])
    func theTurnStopsAtNinetyDegrees(offset: Double) {
        #expect(CubePagerTransitionLogic.angle(offset: offset) == 90)
        #expect(CubePagerTransitionLogic.angle(offset: -offset) == -90)
    }

    @Test(arguments: [Double.nan, .infinity, -.infinity])
    func anOffsetThatIsNotFiniteDoesNotTurn(offset: Double) {
        #expect(CubePagerTransitionLogic.angle(offset: offset) == 0)
        #expect(CubePagerTransitionLogic.shade(offset: offset) == 0)
    }

    @Test func aPageTowardTrailingTurnsOnItsLeadingEdge() {
        #expect(CubePagerTransitionLogic.anchor(offset: 0.3) == .leading)
    }

    @Test func aPageTowardLeadingTurnsOnItsTrailingEdge() {
        #expect(CubePagerTransitionLogic.anchor(offset: -0.3) == .trailing)
    }

    @Test func theOffsetIsMeasuredInPages() {
        #expect(CubePagerTransitionLogic.offset(minX: -201, width: 402) == -0.5)
        #expect(CubePagerTransitionLogic.offset(minX: 402, width: 402) == 1)
    }

    @Test func rightToLeftChangesTheSignOfTheOffset() {
        #expect(CubePagerTransitionLogic.offset(minX: -201, width: 402, rightToLeft: true) == 0.5)
    }

    @Test func aPagerWithoutWidthHasNoOffset() {
        #expect(CubePagerTransitionLogic.offset(minX: 120, width: 0) == 0)
        #expect(CubePagerTransitionLogic.offset(minX: .nan, width: 402) == 0)
    }

    @Test func theShadeGrowsWithTheTurnAndStopsAtItsMaximum() {
        let half = CubePagerTransitionLogic.shade(offset: -0.5)
        let full = CubePagerTransitionLogic.shade(offset: 1)

        #expect(CubePagerTransitionLogic.shade(offset: 0) == 0)
        #expect(half > 0 && half < full)
        #expect(CubePagerTransitionLogic.shade(offset: 3) == full)
    }

    @Test(arguments: [(-4, 0), (2, 2), (9, 3)])
    func theIndexStaysOnAPage(index: Int, expected: Int) {
        #expect(CubePagerTransitionLogic.clampedIndex(index, count: 4) == expected)
    }

    @Test(arguments: [(0.0, 0), (380, 1), (1206, 3), (5000, 3), (-90, 0)])
    func aScrollAtRestShowsTheNearestPage(contentOffset: Double, expected: Int) {
        #expect(CubePagerTransitionLogic.settledPage(contentOffset: contentOffset, width: 402, count: 4) == expected)
    }

    @Test func aScrollWithoutWidthRestsOnTheFirstPage() {
        #expect(CubePagerTransitionLogic.settledPage(contentOffset: 300, width: 0, count: 4) == 0)
    }

    @Test func noPagesKeepTheIndexAtZero() {
        #expect(CubePagerTransitionLogic.clampedIndex(5, count: 0) == 0)
    }
}
