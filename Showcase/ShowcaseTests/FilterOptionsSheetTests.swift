// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct FilterOptionsSheetTests {
    private struct Item: FilterOptionsSheetItem, Equatable {
        let name: String
        let category: String
        let price: Double
        let rating: Double
        var isInStock = true
        var hasFreeShipping = false
    }

    private let items = [
        Item(name: "a", category: "shoes", price: 80, rating: 4.6, hasFreeShipping: true),
        Item(name: "b", category: "bags", price: 40, rating: 3.9),
        Item(name: "c", category: "shoes", price: 120, rating: 4.1, isInStock: false),
        Item(name: "d", category: "hats", price: 40, rating: 4.8, hasFreeShipping: true),
    ]

    // MARK: - Active filters

    @Test func defaultFilterHasNoActiveFilters() {
        #expect(FilterOptionsSheetFilter().activeCount == 0)
        #expect(FilterOptionsSheetFilter().isDefault)
    }

    @Test func countsEachCategoryRatingAndSwitchButNotTheSortOrder() {
        let filter = FilterOptionsSheetFilter(sort: .topRated, categories: ["shoes", "bags"], minimumRating: 4, inStockOnly: true, freeShippingOnly: true)

        #expect(filter.activeCount == 5)
    }

    @Test func aSortOrderAloneIsNotDefaultThoughItCountsNoFilter() {
        let filter = FilterOptionsSheetFilter(sort: .priceHighToLow)

        #expect(filter.activeCount == 0)
        #expect(!filter.isDefault)
    }

    // MARK: - Applying

    @Test func defaultFilterKeepsEveryItemInItsOrder() {
        #expect(FilterOptionsSheetFilter().apply(to: items) == items)
    }

    @Test func keepsOnlyTheChosenCategories() {
        let filter = FilterOptionsSheetFilter(categories: ["shoes", "hats"])

        #expect(filter.apply(to: items).map(\.name) == ["a", "c", "d"])
    }

    @Test func keepsItemsAtOrAboveTheMinimumRating() {
        let filter = FilterOptionsSheetFilter(minimumRating: 4)

        #expect(filter.apply(to: items).map(\.name) == ["a", "c", "d"])
    }

    @Test func switchesDropItemsOutOfStockOrWithoutFreeShipping() {
        #expect(FilterOptionsSheetFilter(inStockOnly: true).apply(to: items).map(\.name) == ["a", "b", "d"])
        #expect(FilterOptionsSheetFilter(freeShippingOnly: true).apply(to: items).map(\.name) == ["a", "d"])
    }

    @Test func sortsByPriceKeepingTiesInTheirOrder() {
        #expect(FilterOptionsSheetFilter(sort: .priceLowToHigh).apply(to: items).map(\.name) == ["b", "d", "a", "c"])
        #expect(FilterOptionsSheetFilter(sort: .priceHighToLow).apply(to: items).map(\.name) == ["c", "a", "b", "d"])
    }

    @Test func sortsTopRatedFirst() {
        #expect(FilterOptionsSheetFilter(sort: .topRated).apply(to: items).map(\.name) == ["d", "a", "c", "b"])
    }

    @Test func combinedFiltersCanLeaveNothing() {
        let filter = FilterOptionsSheetFilter(categories: ["bags"], freeShippingOnly: true)

        #expect(filter.apply(to: items).isEmpty)
    }

    // MARK: - Draft

    @Test func draftStartsFromWhatIsApplied() {
        let applied = FilterOptionsSheetFilter(categories: ["bags"])

        let draft = FilterOptionsSheetDraft(applied: applied)

        #expect(draft.current == applied)
        #expect(!draft.isEdited)
        #expect(draft.canReset)
    }

    @Test func editingAndUndoingByHandIsNotAnEdit() {
        var draft = FilterOptionsSheetDraft(applied: FilterOptionsSheetFilter())

        draft.current.inStockOnly = true
        #expect(draft.isEdited)

        draft.current.inStockOnly = false
        #expect(!draft.isEdited)
    }

    @Test func resetBringsBackTheDefaultsWithoutTouchingWhatIsApplied() {
        let applied = FilterOptionsSheetFilter(sort: .topRated, minimumRating: 3)
        var draft = FilterOptionsSheetDraft(applied: applied)

        draft.reset()

        #expect(draft.current == FilterOptionsSheetFilter())
        #expect(draft.applied == applied)
        #expect(draft.isEdited)
        #expect(!draft.canReset)
    }

    @Test func cannotResetADraftThatIsAlreadyTheDefault() {
        var draft = FilterOptionsSheetDraft(applied: FilterOptionsSheetFilter())

        #expect(!draft.canReset)

        draft.current.sort = .priceLowToHigh
        #expect(draft.canReset)
    }

    // MARK: - Rating and chips

    @Test(arguments: [(3, 0, 3), (3, 4, 3), (4, 4, 0), (1, 1, 0), (5, 2, 5)])
    func tappingAStarSetsItAndTappingTheSameOneClearsIt(star: Int, current: Int, expected: Int) {
        #expect(FilterOptionsSheetLogic.rating(afterTapping: star, current: current) == expected)
    }

    @Test func announcementAgreesWithTheNumberOfResults() {
        #expect(String(FilterOptionsSheetLogic.announcement(for: 1).characters) == "Show 1 result")
        #expect(String(FilterOptionsSheetLogic.announcement(for: 128).characters) == "Show 128 results")
    }

    @Test func adjustingTheRatingStaysBetweenNoneAndFive() {
        #expect(FilterOptionsSheetLogic.rating(adjusting: 5, by: 1) == 5)
        #expect(FilterOptionsSheetLogic.rating(adjusting: 0, by: -1) == 0)
        #expect(FilterOptionsSheetLogic.rating(adjusting: 2, by: 1) == 3)
    }

    @Test(arguments: [(CGFloat(24), CGFloat(10)), (CGFloat(34), CGFloat(5)), (CGFloat(44), CGFloat(0)), (CGFloat(56), CGFloat(0))])
    func starInsetShrinksAsTheGlyphGrowsAndStopsAtZero(glyphWidth: CGFloat, expected: CGFloat) {
        #expect(FilterOptionsSheetLogic.starInset(glyphWidth: glyphWidth, target: 44) == expected)
    }

    @Test func chipsWrapOntoANewRowWhenTheNextOneDoesNotFit() {
        let sizes = [CGSize(width: 60, height: 30), CGSize(width: 50, height: 30), CGSize(width: 70, height: 34)]

        let frames = FilterOptionsSheetLogic.frames(for: sizes, width: 130, spacing: 8)

        #expect(frames.map(\.origin) == [CGPoint(x: 0, y: 0), CGPoint(x: 68, y: 0), CGPoint(x: 0, y: 38)])
    }

    @Test func aChipWiderThanTheRowStillStartsItsOwnRow() {
        let sizes = [CGSize(width: 40, height: 30), CGSize(width: 200, height: 30)]

        let frames = FilterOptionsSheetLogic.frames(for: sizes, width: 100, spacing: 8)

        #expect(frames.map(\.origin) == [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 38)])
    }
}
