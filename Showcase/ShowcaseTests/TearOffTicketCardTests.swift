// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct TearOffTicketCardTests {
    @Test func pullFollowsADragTowardTheTrailingEdge() {
        #expect(TearOffTicketCardLogic.pull(for: 64, layoutDirection: .leftToRight) == 64)
    }

    @Test func aDragTowardTheBodyDoesNotPull() {
        #expect(TearOffTicketCardLogic.pull(for: -40, layoutDirection: .leftToRight) == 0)
    }

    @Test func rightToLeftPullsWithADragToTheLeft() {
        #expect(TearOffTicketCardLogic.pull(for: -64, layoutDirection: .rightToLeft) == 64)
        #expect(TearOffTicketCardLogic.pull(for: 40, layoutDirection: .rightToLeft) == 0)
    }

    @Test(arguments: [CGSize(width: 12, height: 3), CGSize(width: -12, height: -3)])
    func aMostlyHorizontalDragClaimsTheStub(translation: CGSize) {
        #expect(TearOffTicketCardLogic.claimsDrag(translation: translation))
    }

    @Test(arguments: [CGSize(width: 3, height: 12), CGSize(width: -3, height: -12), CGSize(width: 8, height: -8)])
    func aMostlyVerticalDragIsLeftToTheScrollView(translation: CGSize) {
        #expect(!TearOffTicketCardLogic.claimsDrag(translation: translation))
    }

    @Test func progressIsTheShareOfTheTearDistance() {
        #expect(TearOffTicketCardLogic.progress(pull: 45, distance: 90) == 0.5)
        #expect(TearOffTicketCardLogic.progress(pull: 0, distance: 90) == 0)
    }

    @Test func progressStopsAtOne() {
        #expect(TearOffTicketCardLogic.progress(pull: 300, distance: 90) == 1)
    }

    @Test(arguments: [0, -20] as [CGFloat])
    func aDistanceWithoutLengthNeverTears(distance: CGFloat) {
        #expect(TearOffTicketCardLogic.progress(pull: 50, distance: distance) == 0)
        #expect(!TearOffTicketCardLogic.tears(pull: 50, distance: distance))
    }

    @Test func aPullShortOfTheDistanceSpringsBack() {
        #expect(!TearOffTicketCardLogic.tears(pull: 89, distance: 90))
    }

    @Test func reachingTheDistanceTearsTheStub() {
        #expect(TearOffTicketCardLogic.tears(pull: 90, distance: 90))
        #expect(TearOffTicketCardLogic.tears(pull: 140, distance: 90))
    }

    @Test func aBarcodeStartsAndEndsWithItsGuardBars() throws {
        let bars = TearOffTicketCardLogic.bars(for: "A")

        #expect(Array(bars.prefix(4)) == [1, 1, 1, 1])
        #expect(Array(bars.suffix(3)) == [1, 1, 1])
        #expect(bars.count == 11)
    }

    @Test func anEmptyCodeDrawsOnlyTheGuardBars() {
        #expect(TearOffTicketCardLogic.bars(for: "") == [1, 1, 1, 1, 1, 1, 1])
    }

    @Test func aCodeDrawsBarsFromItsBytesOnEveryLaunch() {
        #expect(TearOffTicketCardLogic.bars(for: "A") == [1, 1, 1, 1, 3, 2, 1, 2, 1, 1, 1])
    }

    @Test func differentCodesDrawDifferentBars() {
        #expect(TearOffTicketCardLogic.bars(for: "NG-0427") != TearOffTicketCardLogic.bars(for: "NG-0428"))
    }
}
