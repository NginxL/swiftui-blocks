// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct SortableDataTableTests {
    private struct Item: Equatable {
        let name: String
        let value: SortableDataTableValue?
    }

    private func names(_ items: [Item], ascending: Bool) -> [String] {
        SortableDataTableLogic.sorted(items, ascending: ascending, by: \.value).map(\.name)
    }

    @Test func sortsNumbersAscendingAndDescending() {
        let items = [Item(name: "b", value: .number(2)), Item(name: "c", value: .number(10)), Item(name: "a", value: .number(1))]

        #expect(names(items, ascending: true) == ["a", "b", "c"])
        #expect(names(items, ascending: false) == ["c", "b", "a"])
    }

    @Test func sortsTextTheWayFinderDoes() {
        let items = [Item(name: "1", value: .text("Item 10")), Item(name: "2", value: .text("item 9")), Item(name: "3", value: .text("Apple"))]

        #expect(names(items, ascending: true) == ["3", "2", "1"])
    }

    @Test func keepsTheOriginalOrderOfEqualValuesInBothDirections() {
        let items = [Item(name: "first", value: .number(5)), Item(name: "low", value: .number(1)), Item(name: "second", value: .number(5)), Item(name: "third", value: .number(5))]

        #expect(names(items, ascending: true) == ["low", "first", "second", "third"])
        #expect(names(items, ascending: false) == ["first", "second", "third", "low"])
    }

    @Test func putsMissingValuesLastInBothDirections() {
        let items = [Item(name: "none", value: nil), Item(name: "two", value: .number(2)), Item(name: "also none", value: nil), Item(name: "one", value: .number(1))]

        #expect(names(items, ascending: true) == ["one", "two", "none", "also none"])
        #expect(names(items, ascending: false) == ["two", "one", "none", "also none"])
    }

    @Test func putsNumbersBeforeTextWhenAscending() {
        let items = [Item(name: "text", value: .text("Ten")), Item(name: "number", value: .number(99))]

        #expect(names(items, ascending: true) == ["number", "text"])
        #expect(names(items, ascending: false) == ["text", "number"])
    }

    @Test func tappingANewColumnSortsItAscending() {
        #expect(SortableDataTableLogic.toggled(nil, column: 2) == SortableDataTableSort(column: 2, ascending: true))
        #expect(SortableDataTableLogic.toggled(SortableDataTableSort(column: 1, ascending: false), column: 2) == SortableDataTableSort(column: 2, ascending: true))
    }

    @Test func tappingTheActiveColumnFlipsItsDirection() {
        let ascending = SortableDataTableSort(column: 1, ascending: true)

        let descending = SortableDataTableLogic.toggled(ascending, column: 1)

        #expect(descending == SortableDataTableSort(column: 1, ascending: false))
        #expect(SortableDataTableLogic.toggled(descending, column: 1) == ascending)
    }

    @Test func pinnedColumnFollowsTheScrollOnlyOnceItMoves() {
        #expect(SortableDataTableLogic.pinOffset(minX: 12) == CGFloat(0))
        #expect(SortableDataTableLogic.pinOffset(minX: 0) == CGFloat(0))
        #expect(SortableDataTableLogic.pinOffset(minX: -80) == CGFloat(80))
    }

    @Test func measuresFromTheRightEdgeWhenRightToLeft() {
        let frame = CGRect(x: 300, y: 0, width: 160, height: 44)

        #expect(SortableDataTableLogic.leadingMinX(of: frame, viewport: 400, rightToLeft: false) == CGFloat(300))
        #expect(SortableDataTableLogic.leadingMinX(of: frame, viewport: 400, rightToLeft: true) == CGFloat(-60))
    }

    @Test func edgeShadowFadesInOverTheFirstPoints() {
        #expect(SortableDataTableLogic.shadowOpacity(minX: 0) == 0)
        #expect(SortableDataTableLogic.shadowOpacity(minX: -8) == 0.5)
        #expect(SortableDataTableLogic.shadowOpacity(minX: -200) == 1)
    }

    @Test func pinnedColumnNeverTakesMoreThanAShareOfTheScreen() {
        #expect(SortableDataTableLogic.width(150, scale: 1, pinned: true, viewport: 400) == CGFloat(150))
        #expect(SortableDataTableLogic.width(150, scale: 2, pinned: true, viewport: 400) == CGFloat(180))
        #expect(SortableDataTableLogic.width(150, scale: 2, pinned: false, viewport: 400) == CGFloat(300))
        #expect(SortableDataTableLogic.width(150, scale: 2, pinned: true, viewport: 0) == CGFloat(300))
    }
}
