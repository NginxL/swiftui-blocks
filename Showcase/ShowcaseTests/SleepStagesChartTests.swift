// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct SleepStagesChartTests {
    private let bedtime = Date(timeIntervalSinceReferenceDate: 815_011_200)

    private func time(_ minutes: Double) -> Date {
        bedtime.addingTimeInterval(minutes * 60)
    }

    private func block(_ stage: SleepStagesChartStage, _ from: Double, _ to: Double) -> SleepStagesChartSegment {
        SleepStagesChartSegment(stage: stage, start: time(from), end: time(to))
    }

    private var night: [SleepStagesChartSegment] {
        [block(.awake, 0, 10), block(.core, 10, 40), block(.deep, 40, 70), block(.rem, 70, 90), block(.core, 90, 120)]
    }

    // MARK: - Totals

    @Test func theTotalsAddTheMinutesOfEachStage() {
        let totals = SleepStagesChartLogic.totals(of: night)

        #expect(totals[.awake] == 600)
        #expect(totals[.core] == 3_600)
        #expect(totals[.deep] == 1_800)
        #expect(totals[.rem] == 1_200)
    }

    @Test func aStageThatNeverHappensTotalsZero() {
        let totals = SleepStagesChartLogic.totals(of: [block(.core, 0, 30)])

        #expect(totals[.deep] == 0)
        #expect(totals.count == SleepStagesChartStage.allCases.count)
    }

    @Test func timeAsleepLeavesOutTheTimeAwake() {
        #expect(SleepStagesChartLogic.timeAsleep(in: night) == 6_600)
    }

    @Test func overlappingBlocksAreNotCountedTwice() {
        let totals = SleepStagesChartLogic.totals(of: [block(.core, 0, 30), block(.deep, 20, 50)])

        #expect(totals[.core] == 1_800)
        #expect(totals[.deep] == 1_200)
    }

    // MARK: - Block at a time

    @Test(arguments: [(5.0, 0), (10.0, 1), (39.0, 1), (40.0, 2), (119.0, 4), (120.0, 4), (-30.0, 0), (300.0, 4)] as [(Double, Int)])
    func aTimePicksTheBlockItFallsIn(minutes: Double, expected: Int) throws {
        let picked = try #require(SleepStagesChartLogic.segment(at: time(minutes), in: night))

        #expect(picked == night[expected])
    }

    @Test(arguments: [(32.0, 0), (38.0, 1)] as [(Double, Int)])
    func aTimeInAGapPicksTheNearestBlock(minutes: Double, expected: Int) throws {
        let blocks = [block(.core, 0, 30), block(.deep, 40, 60)]

        let picked = try #require(SleepStagesChartLogic.segment(at: time(minutes), in: blocks))

        #expect(picked == blocks[expected])
    }

    @Test func noBlockIsPickedFromAnEmptyNight() {
        #expect(SleepStagesChartLogic.segment(at: bedtime, in: []) == nil)
    }

    // MARK: - Validation

    @Test func aNightWhoseBlocksTouchHasNoIssues() {
        #expect(SleepStagesChartLogic.issues(in: night.reversed()).isEmpty)
    }

    @Test func blocksThatOverlapAreReported() {
        let first = block(.core, 0, 30)
        let second = block(.deep, 20, 50)

        #expect(SleepStagesChartLogic.issues(in: [second, first]) == [.overlap(first, second)])
    }

    @Test func timeBetweenTwoBlocksIsReportedAsAGap() {
        let issues = SleepStagesChartLogic.issues(in: [block(.core, 0, 30), block(.deep, 45, 60)])

        #expect(issues == [.gap(time(30)..<time(45))])
    }

    @Test func aBlockThatEndsBeforeItStartsIsReportedAsEmpty() {
        let backwards = block(.rem, 30, 20)

        #expect(SleepStagesChartLogic.issues(in: [block(.core, 0, 30), backwards]) == [.empty(backwards)])
    }

    @Test func theChartSortsTrimsAndDropsWhatItCannotDraw() {
        let blocks = [block(.deep, 20, 50), block(.rem, 60, 60), block(.core, 0, 30), block(.awake, 25, 45)]

        let drawn = SleepStagesChartLogic.normalized(blocks)

        #expect(drawn == [block(.core, 0, 30), block(.deep, 30, 50)])
    }

    // MARK: - Axis

    @Test(arguments: [(3.0, 1), (5.0, 1), (7.92, 2), (10.0, 2), (12.0, 3)] as [(Double, Int)])
    func theAxisLabelsFewerHoursOnALongerNight(hours: Double, expected: Int) {
        #expect(SleepStagesChartLogic.hourStride(for: hours * 3_600) == expected)
    }
}
