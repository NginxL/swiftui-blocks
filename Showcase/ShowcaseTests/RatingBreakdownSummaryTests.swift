// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct RatingBreakdownSummaryTests {
    @Test func theAverageWeighsEachStarByItsCount() throws {
        let average = try #require(RatingBreakdownSummaryLogic.average([5: 2, 4: 1, 1: 1]))

        #expect(average == 3.75)
    }

    @Test func noRatingsGiveNoAverageAndEmptyBars() {
        #expect(RatingBreakdownSummaryLogic.average([:]) == nil)
        #expect(RatingBreakdownSummaryLogic.total([:]) == 0)
        #expect(RatingBreakdownSummaryLogic.fraction(of: 5, in: [:]) == 0)
    }

    @Test func countsOutsideTheStarsAreIgnored() {
        let counts = [6: 40, 0: 12, 3: 4]

        #expect(RatingBreakdownSummaryLogic.total(counts) == 4)
        #expect(RatingBreakdownSummaryLogic.average(counts) == 3)
    }

    @Test func negativeCountsCountAsZero() {
        let counts = [5: -3, 2: 1]

        #expect(RatingBreakdownSummaryLogic.count(of: 5, in: counts) == 0)
        #expect(RatingBreakdownSummaryLogic.average(counts) == 2)
    }

    @Test func eachBarIsItsShareOfAllRatings() {
        let counts = [5: 3, 4: 1]

        #expect(RatingBreakdownSummaryLogic.fraction(of: 5, in: counts) == 0.75)
        #expect(RatingBreakdownSummaryLogic.fraction(of: 4, in: counts) == 0.25)
        #expect(RatingBreakdownSummaryLogic.fraction(of: 1, in: counts) == 0)
    }

    @Test(arguments: [(4.24, 4.0), (4.25, 4.5), (4.74, 4.5), (4.75, 5.0), (-1.0, 0.0), (7.0, 5.0)])
    func roundsToTheNearestHalfStar(rating: Double, expected: Double) {
        #expect(RatingBreakdownSummaryLogic.roundedToHalf(rating) == expected)
    }

    @Test func aRatingOfThreeAndAHalfFillsThreeStarsAndHalfOfTheFourth() {
        let fills = (1...5).map { RatingBreakdownSummaryLogic.fill(ofStar: $0, rating: 3.6) }

        #expect(fills == [.full, .full, .full, .half, .empty])
    }

    @Test func tappingAnotherBarSelectsIt() {
        #expect(RatingBreakdownSummaryLogic.toggling(4, selection: nil) == 4)
        #expect(RatingBreakdownSummaryLogic.toggling(2, selection: 4) == 2)
    }

    @Test func tappingTheSelectedBarClearsTheFilter() {
        #expect(RatingBreakdownSummaryLogic.toggling(3, selection: 3) == nil)
    }
}
