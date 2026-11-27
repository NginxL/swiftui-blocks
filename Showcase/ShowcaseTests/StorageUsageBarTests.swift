// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct StorageUsageBarTests {
    private let tolerance: CGFloat = 0.0001

    private func expectClose(_ actual: [CGFloat], _ expected: [CGFloat]) {
        #expect(actual.count == expected.count)
        for (value, target) in zip(actual, expected) {
            #expect(abs(value - target) < tolerance, "\(actual) is not \(expected)")
        }
    }

    // MARK: - Widths

    @Test func widthsAreProportionalToTheCapacity() {
        let widths = StorageUsageBarLogic.widths(for: [32, 16], capacity: 128, in: 256, minimumWidth: 4)

        expectClose(widths, [64, 32])
    }

    @Test func aTinySegmentKeepsTheMinimumWidthTakenFromTheFreePart() {
        let widths = StorageUsageBarLogic.widths(for: [64, 0.1], capacity: 128, in: 100, minimumWidth: 4)

        expectClose(widths, [50, 4])
    }

    @Test func aTinySegmentInAFullBarShrinksTheLargerOnes() {
        let widths = StorageUsageBarLogic.widths(for: [99.9, 0.1], capacity: 100, in: 100, minimumWidth: 4)

        expectClose(widths, [96, 4])
    }

    @Test func aSegmentPushedUnderTheMinimumByTheShrinkingKeepsItToo() {
        let widths = StorageUsageBarLogic.widths(for: [88, 10.5, 1.5], capacity: 100, in: 100, minimumWidth: 10)

        expectClose(widths, [80, 10, 10])
    }

    @Test func moreSegmentsThanTheMinimumFitsShareTheWidthEqually() {
        let widths = StorageUsageBarLogic.widths(for: [1, 1, 1, 1], capacity: 1_000, in: 10, minimumWidth: 4)

        expectClose(widths, [2.5, 2.5, 2.5, 2.5])
    }

    @Test func valuesThatExceedTheCapacityFillTheBarInProportion() {
        let widths = StorageUsageBarLogic.widths(for: [150, 50], capacity: 100, in: 200, minimumWidth: 4)

        expectClose(widths, [150, 50])
    }

    @Test func zeroNegativeAndNonFiniteValuesGetNoWidth() {
        let widths = StorageUsageBarLogic.widths(for: [0, -5, .nan, .infinity, 50], capacity: 100, in: 100, minimumWidth: 4)

        expectClose(widths, [0, 0, 0, 0, 50])
    }

    @Test func aZeroCapacityMeasuresAgainstTheUsedAmount() {
        let widths = StorageUsageBarLogic.widths(for: [3, 1], capacity: 0, in: 100, minimumWidth: 4)

        expectClose(widths, [75, 25])
        expectClose(StorageUsageBarLogic.widths(for: [0, 0], capacity: 0, in: 100, minimumWidth: 4), [0, 0])
        expectClose(StorageUsageBarLogic.widths(for: [5], capacity: 10, in: 0, minimumWidth: 4), [0])
    }

    @Test(arguments: [
        [0.01, 0.01, 0.01, 99.97],
        [40, 30, 20, 9, 0.5, 0.5],
        [500, 1, 1],
        [0.2, 0.3, 0.1, 0.4, 0.2, 0.1, 0.3, 0.2, 0.1, 0.1],
    ])
    func widthsNeverExceedTheBar(values: [Double]) {
        let width: CGFloat = 120
        let widths = StorageUsageBarLogic.widths(for: values, capacity: 100, in: width, minimumWidth: 6)

        #expect(widths.reduce(0, +) <= width + tolerance)
        #expect(widths.allSatisfy { $0 >= 0 })
    }

    // MARK: - Amounts

    @Test func freeIsWhatTheSegmentsLeaveAndNeverNegative() {
        #expect(StorageUsageBarLogic.free(of: [30, 20], capacity: 128) == 78)
        #expect(StorageUsageBarLogic.free(of: [100, 50], capacity: 128) == 0)
        #expect(StorageUsageBarLogic.free(of: [10, .nan, -4], capacity: 16) == 6)
    }

    @Test func shareIsMeasuredAgainstTheLargerOfCapacityAndUse() {
        #expect(StorageUsageBarLogic.share(of: 32, in: [32, 32], capacity: 128) == 0.25)
        #expect(StorageUsageBarLogic.share(of: 50, in: [50, 150], capacity: 100) == 0.25)
        #expect(StorageUsageBarLogic.share(of: 5, in: [5], capacity: 0) == 1)
        #expect(StorageUsageBarLogic.share(of: -5, in: [-5], capacity: 0) == 0)
    }

    @Test func onlyAPositiveFiniteCapacityIsShownAsTheTotal() {
        #expect(StorageUsageBarLogic.shownCapacity(128) == 128)
        #expect(StorageUsageBarLogic.shownCapacity(0) == nil)
        #expect(StorageUsageBarLogic.shownCapacity(-8) == nil)
        #expect(StorageUsageBarLogic.shownCapacity(.nan) == nil)
        #expect(StorageUsageBarLogic.shownCapacity(.infinity) == nil)
    }

    // MARK: - Hit testing

    @Test func aTapFindsTheSegmentUnderItAndAGapBelongsToTheSegmentBefore() {
        let widths: [CGFloat] = [50, 30]

        #expect(StorageUsageBarLogic.segmentIndex(atX: 10, in: widths, gap: 2) == 0)
        #expect(StorageUsageBarLogic.segmentIndex(atX: 51, in: widths, gap: 2) == 0)
        #expect(StorageUsageBarLogic.segmentIndex(atX: 60, in: widths, gap: 2) == 1)
    }

    @Test func aTapOnTheFreePartOrOutsideFindsNothing() {
        let widths: [CGFloat] = [50, 30]

        #expect(StorageUsageBarLogic.segmentIndex(atX: 90, in: widths, gap: 2) == nil)
        #expect(StorageUsageBarLogic.segmentIndex(atX: -1, in: widths, gap: 2) == nil)
        #expect(StorageUsageBarLogic.segmentIndex(atX: 10, in: [], gap: 2) == nil)
    }
}
