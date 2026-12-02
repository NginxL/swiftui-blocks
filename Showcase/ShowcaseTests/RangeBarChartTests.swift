// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct RangeBarChartTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
    private let monday = Date(timeIntervalSinceReferenceDate: 815_011_200)

    private func entry(_ day: Double, low: Double = 60, high: Double = 120, average: Double = 80) -> RangeBarChartEntry {
        RangeBarChartEntry(date: monday.addingTimeInterval(day * 86_400), low: low, high: high, average: average)
    }

    @Test func theDomainGoesFromTheLowestToTheHighestValueWithRoom() {
        let entries = [entry(0, low: 60, high: 100), entry(1, low: 50, high: 150)]

        #expect(RangeBarChartLogic.domain(for: entries, padding: 0.1) == 40...160)
    }

    @Test func aFlatOrEmptySetStillGetsAValidDomain() {
        #expect(RangeBarChartLogic.domain(for: []) == 0...1)
        #expect(RangeBarChartLogic.domain(for: [entry(0, low: 70, high: 70, average: 70)]) == 69...71)
    }

    @Test func valuesThatAreNotFiniteAreLeftOutOfTheDomain() {
        let entries = [entry(0, low: .nan, high: 100), entry(1, low: 50, high: .infinity)]

        #expect(RangeBarChartLogic.domain(for: entries, padding: 0) == 50...100)
    }

    @Test(arguments: [(0.0, 0), (0.75, 0), (1.2, 1), (1.95, 1), (2.9, 2), (-3.0, 0), (9.0, 2)] as [(Double, Int)])
    func aTouchPicksTheDayItFallsOn(day: Double, expected: Int) throws {
        let entries = [entry(0), entry(1), entry(2)]

        let picked = try #require(RangeBarChartLogic.nearest(to: monday.addingTimeInterval(day * 86_400), in: entries, calendar: calendar))

        #expect(picked == entries[expected])
    }

    @Test func nothingIsPickedFromNoEntries() {
        #expect(RangeBarChartLogic.nearest(to: monday, in: [], calendar: calendar) == nil)
    }

    @Test func theSelectionReadsTheNewestValuesOfItsDay() {
        let selected = entry(1, low: 55, high: 128)
        let entries = [entry(0), entry(1, low: 55, high: 131), entry(2)]

        #expect(RangeBarChartLogic.current(selected, in: entries) == entries[1])
    }

    @Test func aSelectionWhoseDayIsGoneIsKeptAsItIs() {
        let selected = entry(5)

        #expect(RangeBarChartLogic.current(selected, in: [entry(0), entry(1)]) == selected)
    }

    @Test func aBarGrowsFromItsMiddle() {
        let day = entry(0, low: 60, high: 120)

        #expect(RangeBarChartLogic.span(of: day, progress: 0, minimum: 0) == 90...90)
        #expect(RangeBarChartLogic.span(of: day, progress: 0.5, minimum: 0) == 75...105)
        #expect(RangeBarChartLogic.span(of: day, progress: 1, minimum: 0) == 60...120)
    }

    @Test func aBarNeverGetsShorterThanTheMinimum() {
        #expect(RangeBarChartLogic.span(of: entry(0, low: 70, high: 70), progress: 1, minimum: 4) == 68...72)
        #expect(RangeBarChartLogic.span(of: entry(0, low: 120, high: 60), progress: 1, minimum: 0) == 60...120)
    }

    @Test func theAverageMarkerMovesFromTheMiddleToTheAverage() {
        let day = entry(0, low: 60, high: 120, average: 70)

        #expect(RangeBarChartLogic.marker(of: day, progress: 0) == 90)
        #expect(RangeBarChartLogic.marker(of: day, progress: 1) == 70)
    }

    @Test func theCalloutStaysOverTheBarButInsideThePlot() {
        #expect(RangeBarChartLogic.calloutX(at: 150, width: 80, in: 20...320) == 150)
        #expect(RangeBarChartLogic.calloutX(at: 25, width: 80, in: 20...320) == 60)
        #expect(RangeBarChartLogic.calloutX(at: 318, width: 80, in: 20...320) == 280)
        #expect(RangeBarChartLogic.calloutX(at: 30, width: 400, in: 20...320) == 170)
    }
}
