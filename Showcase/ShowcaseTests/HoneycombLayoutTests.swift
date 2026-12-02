// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct HoneycombLayoutTests {
    private let cellSize: CGFloat = 80
    private let spacing: CGFloat = 10

    private func centers(_ count: Int, width: CGFloat = 370) -> [CGPoint] {
        HoneycombLayoutLogic.centers(count: count, width: width, cellSize: cellSize, spacing: spacing)
    }

    private func isClose(_ a: CGFloat, _ b: CGFloat) -> Bool {
        abs(a - b) < 0.001
    }

    // MARK: - Centers

    @Test func noCellsHaveNoCentersAndNoHeight() {
        #expect(centers(0).isEmpty)
        #expect(HoneycombLayoutLogic.height(count: 0, width: 370, cellSize: cellSize, spacing: spacing) == 0)
    }

    @Test(arguments: [(CGFloat(349), 3), (CGFloat(350), 4), (CGFloat(370), 4), (CGFloat(440), 5)])
    func aLongRowHoldsAsManyCellsAsFitTheWidth(width: CGFloat, columns: Int) {
        #expect(HoneycombLayoutLogic.columns(width: width, cellSize: cellSize, spacing: spacing) == columns)
    }

    @Test func aWidthNarrowerThanOneCellStillHoldsOne() {
        #expect(HoneycombLayoutLogic.columns(width: 30, cellSize: cellSize, spacing: spacing) == 1)
        #expect(HoneycombLayoutLogic.columns(width: .infinity, cellSize: cellSize, spacing: spacing) == 1)
    }

    @Test func rowsAreCenteredAndTheOffsetRowsHoldOneCellFewer() {
        let points = centers(7)

        #expect(points.prefix(4).map(\.x) == [50, 140, 230, 320])
        #expect(points.suffix(3).map(\.x) == [95, 185, 275])
        #expect(Set(points.prefix(4).map(\.y)).count == 1)
        #expect(points[4].y > points[0].y)
    }

    @Test func neighboursInTheNextRowSitOneCellAndASpacingAway() {
        let points = centers(7)
        let distance = hypot(points[4].x - points[0].x, points[4].y - points[0].y)

        #expect(isClose(distance, cellSize + spacing))
        #expect(isClose(points[4].x - points[0].x, (cellSize + spacing) / 2))
    }

    @Test func aPartialLastRowStartsAtTheLeadingEdge() {
        let points = centers(9)

        #expect(points.suffix(2).map(\.x) == [50, 140])
    }

    @Test func theHeightReachesTheBottomOfTheLastRow() throws {
        let cellHeight = HoneycombLayoutLogic.cellHeight(width: cellSize)
        let last = try #require(centers(9).last)
        let height = HoneycombLayoutLogic.height(count: 9, width: 370, cellSize: cellSize, spacing: spacing)

        #expect(isClose(height, last.y + cellHeight / 2))
        #expect(isClose(height, cellHeight + 2 * (cellSize + spacing) * 3.squareRoot() / 2))
    }

    @Test func aSingleColumnStacksTheCellsWithoutOverlapping() {
        let cellHeight = HoneycombLayoutLogic.cellHeight(width: cellSize)
        let points = centers(3, width: 60)

        #expect(points.map(\.x) == [30, 30, 30])
        #expect(isClose(points[1].y - points[0].y, cellHeight + spacing))
    }

    @Test(arguments: [CGFloat(180), 260, 349, 402, 800])
    func noCellCrossesTheEdges(width: CGFloat) {
        for point in centers(30, width: width) {
            #expect(point.x - cellSize / 2 >= 0)
            #expect(point.x + cellSize / 2 <= width)
        }
    }

    @Test func aHexagonIsTallerThanItIsWide() {
        #expect(isClose(HoneycombLayoutLogic.cellHeight(width: 3.squareRoot()), 2))
    }

    // MARK: - Focus

    @Test func theDistanceIsMeasuredAgainstHalfOfEachSide() {
        let container = CGSize(width: 400, height: 800)

        #expect(HoneycombLayoutLogic.distance(of: .zero, in: container) == 0)
        #expect(isClose(HoneycombLayoutLogic.distance(of: CGSize(width: 200, height: 0), in: container), 1))
        #expect(isClose(HoneycombLayoutLogic.distance(of: CGSize(width: 0, height: -400), in: container), 1))
        #expect(HoneycombLayoutLogic.distance(of: CGSize(width: 10, height: 10), in: .zero) == 0)
    }

    @Test func theMiddleKeepsFullSizeAndTheEdgesShrinkToTheMinimum() {
        #expect(HoneycombLayoutLogic.scale(distance: 0, minimumScale: 0.5) == 1)
        #expect(HoneycombLayoutLogic.scale(distance: 1, minimumScale: 0.5) == 0.5)
        #expect(HoneycombLayoutLogic.scale(distance: 3, minimumScale: 0.5) == 0.5)
    }

    @Test func cellsShrinkSteadilyTowardTheEdges() {
        let scales = stride(from: 0.0, through: 1, by: 0.1).map { HoneycombLayoutLogic.scale(distance: $0, minimumScale: 0.4) }

        for (current, next) in zip(scales, scales.dropFirst()) {
            #expect(next < current)
        }
    }

    @Test func theScaleNeverLeavesItsRange() {
        #expect(HoneycombLayoutLogic.scale(distance: .nan, minimumScale: 0.5) == 1)
        #expect(HoneycombLayoutLogic.scale(distance: 1, minimumScale: -2) == 0)
        #expect(HoneycombLayoutLogic.scale(distance: 1, minimumScale: 4) == 1)
    }
}
