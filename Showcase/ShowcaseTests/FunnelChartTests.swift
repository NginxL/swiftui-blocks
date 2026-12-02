// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Foundation
import Testing
@testable import Showcase

struct FunnelChartTests {
    private let tolerance = 0.0001

    private func expectClose(_ actual: [Double?], _ expected: [Double?]) {
        #expect(actual.count == expected.count)
        for (value, target) in zip(actual, expected) {
            switch (value, target) {
            case (nil, nil): continue
            case let (value?, target?): #expect(abs(value - target) < tolerance, "\(actual) is not \(expected)")
            default: Issue.record("\(actual) is not \(expected)")
            }
        }
    }

    // MARK: - Widths

    @Test func widthsAreProportionalToTheLargestValue() {
        let widths = FunnelChartLogic.widths(for: [200, 100, 50], in: 300, minimumWidth: 20)

        #expect(widths == [300, 150, 75])
    }

    @Test func aStageLargerThanTheOneBeforeIsWiderAndTheLargestFillsTheWidth() {
        let widths = FunnelChartLogic.widths(for: [100, 200, 50], in: 300, minimumWidth: 20)

        #expect(widths == [150, 300, 75])
    }

    @Test func smallZeroNegativeAndNonFiniteStagesKeepTheMinimumWidth() {
        let widths = FunnelChartLogic.widths(for: [1_000, 10, 0, -5, .nan, .infinity], in: 300, minimumWidth: 40)

        #expect(widths == [300, 40, 40, 40, 40, 40])
    }

    @Test func onlyZerosDrawEveryStageAtTheMinimumWidth() {
        let widths = FunnelChartLogic.widths(for: [0, 0, 0], in: 300, minimumWidth: 40)

        #expect(widths == [40, 40, 40])
    }

    @Test func aMinimumWiderThanTheChartIsClampedToTheChart() {
        #expect(FunnelChartLogic.widths(for: [10, 1], in: 30, minimumWidth: 50) == [30, 30])
        #expect(FunnelChartLogic.widths(for: [10, 1], in: -4, minimumWidth: 50) == [0, 0])
        #expect(FunnelChartLogic.widths(for: [], in: 300, minimumWidth: 40).isEmpty)
    }

    // MARK: - Percentages

    @Test func sharesAreMeasuredAgainstTheFirstStage() {
        let shares = FunnelChartLogic.shares(for: [12_400, 7_688, 3_100, 0])

        expectClose(shares, [1, 0.62, 0.25, 0])
    }

    @Test func aZeroOrMissingFirstStageGivesNoShares() {
        expectClose(FunnelChartLogic.shares(for: [0, 5, 3]), [nil, nil, nil])
        expectClose(FunnelChartLogic.shares(for: [.nan, 5]), [nil, nil])
        #expect(FunnelChartLogic.shares(for: []).isEmpty)
    }

    @Test func changesAreDropsFromThePreviousStageAndRisesArePositive() {
        let changes = FunnelChartLogic.changes(for: [1_000, 620, 744, 0])

        expectClose(changes, [nil, -0.38, 0.2, -1])
    }

    @Test func aStageAfterAZeroStageHasNoChange() {
        let changes = FunnelChartLogic.changes(for: [100, 0, 40, -3, 10])

        expectClose(changes, [nil, -1, nil, -1, nil])
    }

    // MARK: - Formatting

    private let english = Locale(identifier: "en_US")

    @Test func percentagesOfTenPercentOrMoreAreWholeAndNotRoundedToTwoDigits() {
        #expect(FunnelChartLogic.percent(2.47, showsSign: true, locale: english) == "+247%")
        #expect(FunnelChartLogic.percent(1.234, locale: english) == "123%")
        #expect(FunnelChartLogic.percent(12.3, showsSign: true, locale: english) == "+1,230%")
        #expect(FunnelChartLogic.percent(0.62, locale: english) == "62%")
    }

    @Test func percentagesBelowTenPercentKeepOneDecimal() {
        #expect(FunnelChartLogic.percent(0.049, locale: english) == "4.9%")
        #expect(FunnelChartLogic.percent(0.0994, locale: english) == "9.9%")
        #expect(FunnelChartLogic.percent(0, locale: english) == "0%")
    }

    @Test func aDropThatLeavesAFewNeverReadsAsAHundredPercent() {
        #expect(FunnelChartLogic.percent(-0.996, showsSign: true, locale: english) == "-99.6%")
        #expect(FunnelChartLogic.percent(-0.9996, showsSign: true, locale: english) == "-99.9%")
        #expect(FunnelChartLogic.percent(0.996, locale: english) == "99.6%")
        #expect(FunnelChartLogic.percent(-1, showsSign: true, locale: english) == "-100%")
        #expect(FunnelChartLogic.percent(1, locale: english) == "100%")
    }

    // MARK: - Labels

    @Test func aLabelThatFitsTheNarrowEdgeGoesInside() {
        let slot = FunnelChartLogic.labelSlot(
            labelSize: CGSize(width: 80, height: 30), top: 300, bottom: 200, rowHeight: 60, chartWidth: 300, spacing: 10
        )

        #expect(slot == FunnelChartLabelSlot(isInside: true, width: 205))
    }

    @Test func insideIsMeasuredWhereTheLabelEndsNotAtTheEdgeOfTheStage() {
        let slot = FunnelChartLogic.labelSlot(
            labelSize: CGSize(width: 100, height: 30), top: 200, bottom: 100, rowHeight: 60, chartWidth: 300, spacing: 10
        )

        #expect(slot.isInside)
        #expect(slot.width == 105)
    }

    @Test func aLabelTooWideForTheStageMovesBesideIt() {
        let slot = FunnelChartLogic.labelSlot(
            labelSize: CGSize(width: 80, height: 30), top: 60, bottom: 40, rowHeight: 60, chartWidth: 300, spacing: 10
        )

        #expect(slot == FunnelChartLabelSlot(isInside: false, width: 112.5))
    }

    @Test func aLabelThatFitsNeitherTakesTheLargerRoom() {
        let wideStage = FunnelChartLogic.labelSlot(
            labelSize: CGSize(width: 150, height: 30), top: 200, bottom: 120, rowHeight: 60, chartWidth: 300, spacing: 10
        )
        let narrowStage = FunnelChartLogic.labelSlot(
            labelSize: CGSize(width: 150, height: 30), top: 100, bottom: 60, rowHeight: 60, chartWidth: 300, spacing: 10
        )

        #expect(wideStage == FunnelChartLabelSlot(isInside: true, width: 120))
        #expect(narrowStage == FunnelChartLabelSlot(isInside: false, width: 95))
    }

    @Test func aWideningStageIsMeasuredTheSameWay() {
        let slot = FunnelChartLogic.labelSlot(
            labelSize: CGSize(width: 100, height: 30), top: 100, bottom: 200, rowHeight: 60, chartWidth: 300, spacing: 10
        )

        #expect(slot == FunnelChartLabelSlot(isInside: true, width: 105))
    }

    @Test func aRowWithoutHeightOrWidthLeavesNoRoom() {
        let slot = FunnelChartLogic.labelSlot(
            labelSize: CGSize(width: 50, height: 20), top: 0, bottom: 0, rowHeight: 0, chartWidth: 0, spacing: 10
        )

        #expect(slot.width == 0)
    }
}
