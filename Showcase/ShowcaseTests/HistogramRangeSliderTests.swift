// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct HistogramRangeSliderTests {
    private let bounds = 0.0...400.0

    @Test func aPositionOnTheTrackBecomesABound() {
        #expect(HistogramRangeSliderLogic.value(at: 0, in: bounds) == 0)
        #expect(HistogramRangeSliderLogic.value(at: 0.25, in: bounds) == 100)
        #expect(HistogramRangeSliderLogic.value(at: 1, in: bounds) == 400)
        #expect(HistogramRangeSliderLogic.value(at: 0.3, in: 100...200) == 130)
    }

    @Test func aPositionPastTheEndsStaysOnTheTrack() {
        #expect(HistogramRangeSliderLogic.value(at: -0.4, in: bounds) == 0)
        #expect(HistogramRangeSliderLogic.value(at: 1.7, in: bounds) == 400)
        #expect(HistogramRangeSliderLogic.value(at: .nan, in: bounds) == 0)
    }

    @Test func aBoundBecomesAPositionOnTheTrack() {
        #expect(HistogramRangeSliderLogic.fraction(of: 100, in: bounds) == 0.25)
        #expect(HistogramRangeSliderLogic.fraction(of: -50, in: bounds) == 0)
        #expect(HistogramRangeSliderLogic.fraction(of: 900, in: bounds) == 1)
        #expect(HistogramRangeSliderLogic.fraction(of: 5, in: 5...5) == 0)
    }

    @Test func stepsCountFromTheStartOfTheBounds() {
        #expect(HistogramRangeSliderLogic.snapped(64, in: bounds, step: 10) == 60)
        #expect(HistogramRangeSliderLogic.snapped(66, in: bounds, step: 10) == 70)
        #expect(HistogramRangeSliderLogic.snapped(66.4, in: bounds, step: 0) == 66.4)
        #expect(HistogramRangeSliderLogic.snapped(12, in: 3...33, step: 10) == 13)
    }

    @Test func theLowerBoundStaysInsideTheBoundsAndOnTheStep() {
        #expect(HistogramRangeSliderLogic.lower(-50, upper: 300, in: bounds) == 0)
        #expect(HistogramRangeSliderLogic.lower(123, upper: 300, in: bounds, step: 10) == 120)
    }

    @Test func theLowerBoundKeepsTheMinimumDistanceBelowTheUpperOne() {
        #expect(HistogramRangeSliderLogic.lower(350, upper: 300, in: bounds) == 300)
        #expect(HistogramRangeSliderLogic.lower(350, upper: 300, in: bounds, minimumDistance: 40) == 260)
        #expect(HistogramRangeSliderLogic.lower(275, upper: 300, in: bounds, step: 10, minimumDistance: 40) == 260)
    }

    @Test func theUpperBoundStaysInsideTheBoundsAndOnTheStep() {
        #expect(HistogramRangeSliderLogic.upper(900, lower: 60, in: bounds) == 400)
        #expect(HistogramRangeSliderLogic.upper(187, lower: 60, in: bounds, step: 10) == 190)
    }

    @Test func theUpperBoundKeepsTheMinimumDistanceAboveTheLowerOne() {
        #expect(HistogramRangeSliderLogic.upper(10, lower: 60, in: bounds) == 60)
        #expect(HistogramRangeSliderLogic.upper(10, lower: 60, in: bounds, minimumDistance: 40) == 100)
        #expect(HistogramRangeSliderLogic.upper(84, lower: 60, in: bounds, step: 10, minimumDistance: 40) == 100)
    }

    @Test func theBoundsNeverCrossEvenWithNoRoomForTheMinimumDistance() {
        #expect(HistogramRangeSliderLogic.lower(200, upper: 20, in: bounds, minimumDistance: 40) == 0)
        #expect(HistogramRangeSliderLogic.upper(200, lower: 390, in: bounds, minimumDistance: 40) == 400)
        #expect(HistogramRangeSliderLogic.lower(.nan, upper: 300, in: bounds) == 0)
        #expect(HistogramRangeSliderLogic.upper(.nan, lower: 60, in: bounds) == 400)
    }

    @Test func aTapMovesTheNearestThumb() {
        #expect(HistogramRangeSliderLogic.thumb(nearest: 0.1, lower: 0.2, upper: 0.8) == .lower)
        #expect(HistogramRangeSliderLogic.thumb(nearest: 0.9, lower: 0.2, upper: 0.8) == .upper)
        #expect(HistogramRangeSliderLogic.thumb(nearest: 0.45, lower: 0.2, upper: 0.8) == .lower)
        #expect(HistogramRangeSliderLogic.thumb(nearest: 0.55, lower: 0.2, upper: 0.8) == .upper)
    }

    @Test func thumbsOnOneSpotGiveTheOneThatCanMoveTowardTheTouch() {
        #expect(HistogramRangeSliderLogic.thumb(nearest: 0.3, lower: 0.5, upper: 0.5) == .lower)
        #expect(HistogramRangeSliderLogic.thumb(nearest: 0.7, lower: 0.5, upper: 0.5) == .upper)
        #expect(HistogramRangeSliderLogic.thumb(nearest: 1, lower: 1, upper: 1) == .lower)
        #expect(HistogramRangeSliderLogic.thumb(nearest: 0, lower: 0, upper: 0) == .upper)
    }

    @Test func aDragFromThumbsOnOneSpotMovesTheOneThatFollowsTheFinger() {
        #expect(HistogramRangeSliderLogic.thumb(dragFrom: 0.49, by: 0.2, lower: 0.5, upper: 0.5) == .upper)
        #expect(HistogramRangeSliderLogic.thumb(dragFrom: 0.51, by: -0.2, lower: 0.5, upper: 0.5) == .lower)
        #expect(HistogramRangeSliderLogic.thumb(dragFrom: 1, by: -0.1, lower: 1, upper: 1) == .lower)
        #expect(HistogramRangeSliderLogic.thumb(dragFrom: 0, by: 0.1, lower: 0, upper: 0) == .upper)
    }

    @Test func aDragFromThumbsOnOneSpotWaitsUntilTheFingerMovesAlongTheTrack() {
        #expect(HistogramRangeSliderLogic.thumb(dragFrom: 0.49, by: 0, lower: 0.5, upper: 0.5) == nil)
    }

    @Test func aDragFromApartThumbsMovesTheNearestWhicheverWayItGoes() {
        #expect(HistogramRangeSliderLogic.thumb(dragFrom: 0.25, by: 0.3, lower: 0.2, upper: 0.8) == .lower)
        #expect(HistogramRangeSliderLogic.thumb(dragFrom: 0.75, by: -0.3, lower: 0.2, upper: 0.8) == .upper)
        #expect(HistogramRangeSliderLogic.thumb(dragFrom: 0.75, by: 0, lower: 0.2, upper: 0.8) == .upper)
    }

    @Test func aTouchIsOnAThumbWithinTheReach() {
        #expect(HistogramRangeSliderLogic.isOnThumb(0.24, thumb: 0.2, reach: 0.05))
        #expect(HistogramRangeSliderLogic.isOnThumb(0.16, thumb: 0.2, reach: 0.05))
        #expect(!HistogramRangeSliderLogic.isOnThumb(0.26, thumb: 0.2, reach: 0.05))
        #expect(!HistogramRangeSliderLogic.isOnThumb(0.14, thumb: 0.2, reach: 0.05))
    }

    @Test func aBucketIsInRangeWhenItsMiddleIs() {
        let inRange = (0..<4).map { HistogramRangeSliderLogic.isInRange(bucket: $0, of: 4, in: bounds, range: 100...300) }

        #expect(inRange == [false, true, true, false])
        #expect(HistogramRangeSliderLogic.isInRange(bucket: 0, of: 4, in: bounds, range: 50...100))
        #expect(!HistogramRangeSliderLogic.isInRange(bucket: 0, of: 4, in: bounds, range: 51...100))
        #expect(!HistogramRangeSliderLogic.isInRange(bucket: 0, of: 0, in: bounds, range: bounds))
    }

    @Test func theResultsAreTheItemsOfTheBucketsInRange() {
        #expect(HistogramRangeSliderLogic.results(in: 100...300, counts: [5, 7, 11, 13], bounds: bounds) == 18)
        #expect(HistogramRangeSliderLogic.results(in: bounds, counts: [5, 7, 11, 13], bounds: bounds) == 36)
        #expect(HistogramRangeSliderLogic.results(in: 160...190, counts: [5, 7, 11, 13], bounds: bounds) == 0)
        #expect(HistogramRangeSliderLogic.results(in: bounds, counts: [], bounds: bounds) == 0)
    }

    @Test func barHeightsFollowTheTallestBucketAndSurviveAnEmptyHistogram() {
        #expect(HistogramRangeSliderLogic.heights(of: [2, 8, 4]) == [0.25, 1, 0.5])
        #expect(HistogramRangeSliderLogic.heights(of: [0, 0]) == [0, 0])
        #expect(HistogramRangeSliderLogic.heights(of: [3, -1]) == [1, 0])
        #expect(HistogramRangeSliderLogic.heights(of: []).isEmpty)
    }

    @MainActor
    @Test func theDefaultThumbNamesAreLocalizableTexts() {
        let slider = HistogramRangeSlider(range: .constant(0...1), bounds: 0...1, counts: [1])

        #expect(slider.lowerLabel.key == "Minimum")
        #expect(slider.upperLabel.key == "Maximum")
    }
}
