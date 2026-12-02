// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct RealtimeLineChartTests {
    private let plot = CGRect(x: 0, y: 0, width: 100, height: 50)

    private func buffer(capacity: Int, _ values: [Double]) -> RealtimeLineChartBuffer {
        var buffer = RealtimeLineChartBuffer(capacity: capacity)
        for value in values {
            buffer.append(value, at: .distantPast)
        }
        return buffer
    }

    // MARK: - Ring buffer

    @Test func theBufferKeepsTheNewestValuesOldestFirst() {
        let buffer = buffer(capacity: 4, [1, 2, 3, 4, 5, 6])

        #expect(buffer.values == [3, 4, 5, 6])
        #expect(buffer.isFull)
        #expect(buffer.latest == 6)
    }

    @Test func aBufferThatIsNotFullKeepsEveryValue() {
        let buffer = buffer(capacity: 5, [7, 8])

        #expect(buffer.values == [7, 8])
        #expect(!buffer.isFull)
    }

    @Test func theCapacityHasAMinimum() {
        #expect(RealtimeLineChartBuffer(capacity: 0).capacity == 3)
    }

    @Test func aSampleThatIsNotFiniteIsIgnored() {
        var buffer = buffer(capacity: 4, [1])
        let arrival = Date(timeIntervalSinceReferenceDate: 10)

        buffer.append(.nan, at: arrival)
        buffer.append(.infinity, at: arrival)

        #expect(buffer.values == [1])
        #expect(buffer.lastAppend == .distantPast)
    }

    // MARK: - Phase

    @Test func thePhaseGrowsOverOneIntervalAndThenWaits() {
        var buffer = RealtimeLineChartBuffer(capacity: 4)
        let arrival = Date(timeIntervalSinceReferenceDate: 100)
        buffer.append(1, at: arrival)

        #expect(buffer.phase(at: arrival, interval: .seconds(0.5)) == 0)
        #expect(buffer.phase(at: arrival.addingTimeInterval(0.25), interval: .seconds(0.5)) == 0.5)
        #expect(buffer.phase(at: arrival.addingTimeInterval(3), interval: .seconds(0.5)) == 1)
        #expect(buffer.phase(at: arrival.addingTimeInterval(-1), interval: .seconds(0.5)) == 0)
    }

    // MARK: - Window and domain

    @Test func theRangeIsTheDataWithoutHeadroom() {
        #expect(buffer(capacity: 4, [5, 9, 2]).range == 2...9)
        #expect(RealtimeLineChartBuffer(capacity: 4).range == nil)
    }

    @Test func theDomainAddsHeadroomAboveAndBelow() {
        #expect(RealtimeLineChartLogic.domain(for: [10, 20], headroom: 0.5) == 5...25)
    }

    @Test func aFlatOrSingleWindowGetsAValidDomain() {
        #expect(RealtimeLineChartLogic.domain(for: [3, 3], headroom: 0.2) == 2...4)
        #expect(RealtimeLineChartLogic.domain(for: [], headroom: 0.2) == nil)
        #expect(buffer(capacity: 4, [8]).domain(phase: 0.5, headroom: 0) == 7...9)
    }

    @Test func theDomainMovesFromTheWindowWithoutTheNewestToTheWindowWithIt() {
        let buffer = buffer(capacity: 4, [0, 10, 10, 30])

        #expect(buffer.domain(phase: 0, headroom: 0) == 0...10)
        #expect(buffer.domain(phase: 1, headroom: 0) == 10...30)
        #expect(buffer.domain(phase: 0.5, headroom: 0) == 5...20)
    }

    @Test func theDomainDoesNotJumpWhenASampleArrives() {
        var buffer = buffer(capacity: 4, [0, 50, 10, 20])
        let before = buffer.domain(phase: 1, headroom: 0.1)

        buffer.append(15, at: .distantPast)

        #expect(buffer.domain(phase: 0, headroom: 0.1) == before)
    }

    // MARK: - Points

    @Test func aHigherValueIsDrawnHigher() {
        let low = RealtimeLineChartLogic.point(age: 1, value: 2, phase: 0, capacity: 6, domain: 0...10, in: plot)
        let high = RealtimeLineChartLogic.point(age: 1, value: 8, phase: 0, capacity: 6, domain: 0...10, in: plot)

        #expect(high.y < low.y)
        #expect(low.y == 40)
    }

    @Test func theNewestSampleReachesTheTrailingEdgeAtTheEndOfItsInterval() {
        let entering = RealtimeLineChartLogic.point(age: 0, value: 5, phase: 0, capacity: 6, domain: 0...10, in: plot)
        let arrived = RealtimeLineChartLogic.point(age: 0, value: 5, phase: 1, capacity: 6, domain: 0...10, in: plot)

        #expect(entering.x == 125)
        #expect(arrived.x == 100)
    }

    @Test func theOldestSampleLeavesTheLeadingEdge() {
        let oldest = RealtimeLineChartLogic.point(age: 5, value: 5, phase: 0, capacity: 6, domain: 0...10, in: plot)

        #expect(oldest.x == 0)
    }

    @Test(arguments: [0, 1, 4])
    func aSampleIsWhereItWasWhenTheNextOneArrives(age: Int) {
        let before = RealtimeLineChartLogic.point(age: age, value: 5, phase: 1, capacity: 6, domain: 0...10, in: plot)
        let after = RealtimeLineChartLogic.point(age: age + 1, value: 5, phase: 0, capacity: 6, domain: 0...10, in: plot)

        #expect(before == after)
    }

    @Test func theHeadFollowsTheLastSegment() throws {
        let buffer = buffer(capacity: 6, [0, 4, 8])

        let head = try #require(buffer.headValue(phase: 0.25))

        #expect(head == 5)
        #expect(RealtimeLineChartBuffer(capacity: 6).headValue(phase: 0.5) == nil)
        #expect(self.buffer(capacity: 6, [3]).headValue(phase: 0.5) == 3)
    }

    @Test func theHeadLeavesThePreviousSampleAndSettlesOnTheNewest() {
        let buffer = buffer(capacity: 6, [70, 71, 94])

        #expect(buffer.headValue(phase: 0) == 71)
        #expect(buffer.headValue(phase: 0.5) == 82.5)
        #expect(buffer.headValue(phase: 1) == 94)
    }
}
