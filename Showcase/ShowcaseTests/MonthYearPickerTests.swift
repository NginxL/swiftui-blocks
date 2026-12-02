// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct MonthYearPickerTests {
    private static func calendar(_ identifier: Calendar.Identifier) -> Calendar {
        var calendar = Calendar(identifier: identifier)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }

    private let gregorian = Self.calendar(.gregorian)
    private let range = MonthYearPickerValue(year: 2026, month: 11)...MonthYearPickerValue(year: 2028, month: 4)

    // MARK: - Months

    @Test func aGregorianYearHasTwelveMonths() {
        #expect(MonthYearPickerLogic.months(in: 2026, calendar: gregorian) == Array(1...12))
    }

    @Test func aHebrewCommonYearSkipsTheLeapMonth() {
        let hebrew = Self.calendar(.hebrew)

        #expect(MonthYearPickerLogic.months(in: 5786, calendar: hebrew) == [1, 2, 3, 4, 5, 7, 8, 9, 10, 11, 12, 13])
        #expect(MonthYearPickerLogic.months(in: 5787, calendar: hebrew).count == 13)
    }

    // MARK: - Selectable months

    @Test func onlyTheMonthsInsideTheRangeCanBeSelected() {
        let first = MonthYearPickerLogic.months(in: 2026, calendar: gregorian).filter {
            MonthYearPickerLogic.isSelectable(MonthYearPickerValue(year: 2026, month: $0), in: range, calendar: gregorian)
        }
        let last = MonthYearPickerLogic.months(in: 2028, calendar: gregorian).filter {
            MonthYearPickerLogic.isSelectable(MonthYearPickerValue(year: 2028, month: $0), in: range, calendar: gregorian)
        }

        #expect(first == [11, 12])
        #expect(last == [1, 2, 3, 4])
    }

    @Test func everyMonthCanBeSelectedWithoutARange() {
        #expect(MonthYearPickerLogic.isSelectable(MonthYearPickerValue(year: 1900, month: 1), in: nil, calendar: gregorian))
    }

    @Test func aMonthTheYearDoesNotHaveCannotBeSelected() {
        #expect(!MonthYearPickerLogic.isSelectable(MonthYearPickerValue(year: 2026, month: 13), in: nil, calendar: gregorian))
        #expect(!MonthYearPickerLogic.isSelectable(MonthYearPickerValue(year: 5786, month: 6), in: nil, calendar: Self.calendar(.hebrew)))
    }

    // MARK: - Clamping

    @Test func changingYearKeepsTheMonthWhenItIsAllowed() {
        let moved = MonthYearPickerLogic.clamped(MonthYearPickerValue(year: 2027, month: 12), to: range, calendar: gregorian)

        #expect(moved == MonthYearPickerValue(year: 2027, month: 12))
    }

    @Test func changingYearPastTheEndOfTheRangeClampsToItsLastMonth() {
        let moved = MonthYearPickerLogic.clamped(MonthYearPickerValue(year: 2028, month: 9), to: range, calendar: gregorian)

        #expect(moved == MonthYearPickerValue(year: 2028, month: 4))
    }

    @Test func changingYearBeforeTheStartOfTheRangeClampsToItsFirstMonth() {
        let moved = MonthYearPickerLogic.clamped(MonthYearPickerValue(year: 2026, month: 3), to: range, calendar: gregorian)

        #expect(moved == MonthYearPickerValue(year: 2026, month: 11))
    }

    @Test func aLeapMonthMovesToTheNearestMonthOfACommonYear() {
        let moved = MonthYearPickerLogic.clamped(MonthYearPickerValue(year: 5786, month: 6), to: nil, calendar: Self.calendar(.hebrew))

        #expect(moved == MonthYearPickerValue(year: 5786, month: 5))
    }

    // MARK: - Arrows

    @Test func theArrowsStopAtTheYearsOfTheRange() {
        let first = MonthYearPickerValue(year: 2026, month: 12)
        let last = MonthYearPickerValue(year: 2028, month: 2)

        #expect(!MonthYearPickerLogic.canStep(from: first, by: -1, in: range, calendar: gregorian))
        #expect(MonthYearPickerLogic.canStep(from: first, by: 1, in: range, calendar: gregorian))
        #expect(MonthYearPickerLogic.canStep(from: last, by: -1, in: range, calendar: gregorian))
        #expect(!MonthYearPickerLogic.canStep(from: last, by: 1, in: range, calendar: gregorian))
    }

    @Test func aSelectionYearsBeforeTheRangeCanStepIntoIt() {
        let past = MonthYearPickerValue(year: 2024, month: 1)

        #expect(!MonthYearPickerLogic.canStep(from: past, by: -1, in: range, calendar: gregorian))
        #expect(MonthYearPickerLogic.canStep(from: past, by: 1, in: range, calendar: gregorian))
        #expect(MonthYearPickerLogic.clamped(MonthYearPickerValue(year: 2025, month: 1), to: range, calendar: gregorian) == range.lowerBound)
    }

    @Test func aSelectionYearsAfterTheRangeCanStepIntoIt() {
        let future = MonthYearPickerValue(year: 2031, month: 7)

        #expect(MonthYearPickerLogic.canStep(from: future, by: -1, in: range, calendar: gregorian))
        #expect(!MonthYearPickerLogic.canStep(from: future, by: 1, in: range, calendar: gregorian))
        #expect(MonthYearPickerLogic.clamped(MonthYearPickerValue(year: 2030, month: 7), to: range, calendar: gregorian) == range.upperBound)
    }

    @Test func aSelectionBeforeTheRangeInItsFirstYearOnlyStepsForward() {
        let early = MonthYearPickerValue(year: 2026, month: 3)

        #expect(!MonthYearPickerLogic.canStep(from: early, by: -1, in: range, calendar: gregorian))
        #expect(MonthYearPickerLogic.canStep(from: early, by: 1, in: range, calendar: gregorian))
    }

    @Test func anArrowDoesNotStepIntoAYearWithoutMonths() {
        let japanese = Self.calendar(.japanese)

        #expect(MonthYearPickerLogic.canStep(from: MonthYearPickerValue(year: 7, month: 5), by: 1, in: nil, calendar: japanese))
        #expect(!MonthYearPickerLogic.canStep(from: MonthYearPickerValue(year: 1, month: 5), by: -1, in: nil, calendar: japanese))
    }

    // MARK: - Value

    @Test func valuesOrderByYearThenMonth() {
        #expect(MonthYearPickerValue(year: 2026, month: 12) < MonthYearPickerValue(year: 2027, month: 1))
        #expect(MonthYearPickerValue(year: 2027, month: 2) < MonthYearPickerValue(year: 2027, month: 3))
    }

    @Test func aValueRoundTripsThroughADate() throws {
        let value = MonthYearPickerValue(year: 2027, month: 3)

        let date = try #require(value.date(in: gregorian))

        #expect(MonthYearPickerValue(containing: date, calendar: gregorian) == value)
    }
}
