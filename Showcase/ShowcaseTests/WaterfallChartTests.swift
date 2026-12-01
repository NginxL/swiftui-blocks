// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct WaterfallChartTests {
    private let quarter: [WaterfallChartStep] = [
        .start("Revenue", 820),
        .change("Cost of sales", -310),
        .total("Gross profit"),
        .change("Operating costs", -260),
        .change("Other income", 35),
        .total("Net profit"),
    ]

    private func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)))
    }

    @Test func eachChangeStartsWhereThePreviousBarEnded() {
        let bars = WaterfallChartLogic.bars(for: quarter)

        #expect(bars.map(\.start) == [0, 820, 0, 510, 250, 0])
        #expect(bars.map(\.end) == [820, 510, 510, 250, 285, 285])
    }

    @Test func theEndOfEveryBarIsTheRunningTotal() {
        let bars = WaterfallChartLogic.bars(for: quarter)

        #expect(bars.map(\.runningTotal) == [820, 510, 510, 250, 285, 285])
    }

    @Test func barsAreSortedIntoIncreasesDecreasesAndTotals() {
        let bars = WaterfallChartLogic.bars(for: quarter)

        #expect(bars.map(\.kind) == [.total, .decrease, .total, .decrease, .increase, .total])
        #expect(bars.map(\.id) == Array(0..<6))
    }

    @Test func aTotalBarStandsOnZeroAndChangesByItsWholeHeight() throws {
        let bar = try #require(WaterfallChartLogic.bars(for: quarter).last)

        #expect(bar.start == 0)
        #expect(bar.change == 285)
    }

    @Test func aRunningTotalThatCrossesZeroGoesBelowTheBaseline() {
        let steps: [WaterfallChartStep] = [.start("Revenue", 300), .change("Costs", -420), .change("Grant", 40), .total("Net")]

        let bars = WaterfallChartLogic.bars(for: steps)

        #expect(bars.map(\.start) == [0, 300, -120, 0])
        #expect(bars.map(\.end) == [300, -120, -80, -80])
        #expect(bars.map(\.kind) == [.total, .decrease, .increase, .total])
    }

    @Test func aStartInTheMiddleSetsTheRunningTotal() {
        let steps: [WaterfallChartStep] = [.change("Sales", 50), .start("Restated", 200), .change("Refunds", -20)]

        let bars = WaterfallChartLogic.bars(for: steps)

        #expect(bars.map(\.start) == [0, 0, 200])
        #expect(bars.map(\.end) == [50, 200, 180])
    }

    @Test func valuesThatAreNotFiniteChangeNothing() {
        let steps: [WaterfallChartStep] = [.start("Revenue", 100), .change("Broken", .nan), .total("Net")]

        let bars = WaterfallChartLogic.bars(for: steps)

        #expect(bars.map(\.end) == [100, 100, 100])
    }

    @Test func theDomainAlwaysHoldsZeroWithRoomAboveTheTallestBar() {
        let bars = WaterfallChartLogic.bars(for: quarter)

        #expect(WaterfallChartLogic.domain(for: bars, padding: 0.1) == 0...902)
    }

    @Test func theDomainGetsRoomBelowZeroWhenTheTotalCrossesIt() {
        let bars = WaterfallChartLogic.bars(for: [.start("Revenue", 300), .change("Costs", -400)])

        #expect(WaterfallChartLogic.domain(for: bars, padding: 0.1) == -140...340)
    }

    @Test func aChartBelowZeroTopsOutAtTheBaseline() {
        let bars = WaterfallChartLogic.bars(for: [.change("Loss", -50)])

        #expect(WaterfallChartLogic.domain(for: bars, padding: 0.1) == -55...0)
    }

    @Test func anEmptyOrFlatChartStillGetsAValidDomain() {
        #expect(WaterfallChartLogic.domain(for: []) == 0...1)
        #expect(WaterfallChartLogic.domain(for: WaterfallChartLogic.bars(for: [.total("Net")])) == 0...1)
    }

    @Test func aBarGrowsFromItsStartValue() throws {
        let bar = try #require(WaterfallChartLogic.bars(for: quarter).dropFirst().first)

        #expect(WaterfallChartLogic.span(of: bar, progress: 0) == WaterfallChartLogic.Span(start: 820, end: 820))
        #expect(WaterfallChartLogic.span(of: bar, progress: 0.5) == WaterfallChartLogic.Span(start: 820, end: 665))
        #expect(WaterfallChartLogic.span(of: bar, progress: 1) == WaterfallChartLogic.Span(start: 820, end: 510))
        #expect(WaterfallChartLogic.span(of: bar, progress: 3) == WaterfallChartLogic.Span(start: 820, end: 510))
    }

    @Test func changesAreLabelledWithTheirSignAndTotalsWithout() {
        let labels = WaterfallChartLogic.bars(for: quarter).map { WaterfallChartLogic.label(of: $0, format: format) }

        #expect(labels == ["820", "−310", "510", "−260", "+35", "285"])
    }

    @Test func aTotalBelowZeroUsesTheSameMinusAsAChange() throws {
        let bars = WaterfallChartLogic.bars(for: [.start("Revenue", 300), .change("Costs", -380), .total("Net")])

        #expect(bars.map { WaterfallChartLogic.label(of: $0, format: format) } == ["300", "−380", "−80"])
    }

    @Test func aChangeOfZeroHasNoSign() throws {
        let bar = try #require(WaterfallChartLogic.bars(for: [.start("A", 10), .change("B", 0)]).last)

        #expect(WaterfallChartLogic.label(of: bar, format: format) == "0")
    }

    @Test(arguments: [(-0.5, 0), (0.0, 0), (0.49, 0), (0.51, 1), (2.2, 2), (5.4, 5)] as [(Double, Int)])
    func aTapPicksTheBarItFallsOn(x: Double, expected: Int) {
        #expect(WaterfallChartLogic.index(atX: x, count: 6) == expected)
    }

    @Test(arguments: [-0.6, 5.6, .nan])
    func aTapOutsideTheBarsPicksNothing(x: Double) {
        #expect(WaterfallChartLogic.index(atX: x, count: 6) == nil)
    }

    @Test func theCalloutStaysInsideThePlot() {
        #expect(WaterfallChartLogic.calloutX(at: 10, width: 80, in: 0...300) == 40)
        #expect(WaterfallChartLogic.calloutX(at: 150, width: 80, in: 0...300) == 150)
        #expect(WaterfallChartLogic.calloutX(at: 290, width: 80, in: 0...300) == 260)
        #expect(WaterfallChartLogic.calloutX(at: 290, width: 400, in: 0...300) == 150)
    }
}
