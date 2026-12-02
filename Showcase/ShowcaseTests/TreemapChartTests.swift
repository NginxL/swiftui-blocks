// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct TreemapChartTests {
    private let tolerance: CGFloat = 0.0001
    private let values: [Double] = [2, 6, 1, 4, 6, 3, 2]
    private let wide = CGRect(x: 10, y: 20, width: 600, height: 400)
    private let tall = CGRect(x: 0, y: 0, width: 300, height: 900)

    private func area(_ rect: CGRect) -> CGFloat {
        rect.width * rect.height
    }

    @Test(arguments: [CGRect(x: 10, y: 20, width: 600, height: 400), CGRect(x: 0, y: 0, width: 300, height: 900)])
    func areasAreProportionalToValues(bounds: CGRect) {
        let tiles = TreemapChartLogic.tiles(for: values, in: bounds)
        let total = CGFloat(values.reduce(0, +))

        for tile in tiles {
            let expected = CGFloat(values[tile.index]) / total * area(bounds)
            #expect(abs(area(tile.frame) - expected) < tolerance * area(bounds))
        }
    }

    @Test(arguments: [CGRect(x: 10, y: 20, width: 600, height: 400), CGRect(x: 0, y: 0, width: 300, height: 900)])
    func tilesCoverTheBoundsWithoutOverlapping(bounds: CGRect) {
        let tiles = TreemapChartLogic.tiles(for: values, in: bounds)
        let covered = tiles.reduce(CGFloat(0)) { $0 + area($1.frame) }

        #expect(abs(covered - area(bounds)) < tolerance * area(bounds))
        for tile in tiles {
            #expect(bounds.insetBy(dx: -tolerance, dy: -tolerance).contains(tile.frame))
        }
        for (offset, first) in tiles.enumerated() {
            for second in tiles.dropFirst(offset + 1) {
                let overlap = first.frame.intersection(second.frame)
                #expect(overlap.isNull || area(overlap) < tolerance)
            }
        }
    }

    @Test func tilesComeInDescendingOrderWithTiesKeptInInputOrder() {
        let tiles = TreemapChartLogic.tiles(for: values, in: wide)

        #expect(tiles.map(\.index) == [1, 4, 3, 5, 0, 6, 2])
        #expect(tiles.first?.frame.origin == wide.origin)
    }

    @Test func tilesStayCloseToSquares() {
        let tiles = TreemapChartLogic.tiles(for: values, in: wide)
        let worst = tiles.map { max($0.frame.width / $0.frame.height, $0.frame.height / $0.frame.width) }.max() ?? .infinity

        #expect(tiles.count == values.count)
        #expect(worst < 3)
    }

    @Test func zeroNegativeAndNonFiniteValuesAreLeftOut() throws {
        let tiles = TreemapChartLogic.tiles(for: [0, 5, -3, .nan, .infinity, 5], in: wide)
        let first = try #require(tiles.first)

        #expect(tiles.map(\.index) == [1, 5])
        #expect(abs(area(first.frame) - area(wide) / 2) < tolerance)
    }

    @Test func emptyInputGivesNoTiles() {
        #expect(TreemapChartLogic.tiles(for: [], in: wide).isEmpty)
        #expect(TreemapChartLogic.tiles(for: [0, -1], in: wide).isEmpty)
        #expect(TreemapChartLogic.tiles(for: [4, 2], in: .zero).isEmpty)
    }

    @Test func oneItemFillsTheBounds() throws {
        let tile = try #require(TreemapChartLogic.tiles(for: [42], in: tall).first)

        #expect(tile.index == 0)
        #expect(tile.frame == tall)
    }

    @Test func sharesAreFractionsOfTheShownTotal() {
        #expect(TreemapChartLogic.share(of: 25, in: [25, 75, -10]) == 0.25)
        #expect(TreemapChartLogic.share(of: 5, in: [0]) == 0)
    }
}
