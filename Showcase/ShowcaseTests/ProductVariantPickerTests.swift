// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct ProductVariantPickerTests {
    private let ocean = ProductVariantPickerColor(id: "ocean", name: "Ocean", swatch: .blue, stock: ["S": 4, "M": 2, "L": 0])
    private let clay = ProductVariantPickerColor(id: "clay", name: "Clay", swatch: .orange, stock: ["S": 9, "L": 5])

    private var colors: [ProductVariantPickerColor] { [ocean, clay] }

    @Test func sizeIsAvailableOnlyWhenTheColorHasItInStock() {
        #expect(ProductVariantPickerLogic.isAvailable("M", for: ocean, in: colors))
        #expect(!ProductVariantPickerLogic.isAvailable("L", for: ocean, in: colors))
        #expect(!ProductVariantPickerLogic.isAvailable("M", for: clay, in: colors))
        #expect(!ProductVariantPickerLogic.isAvailable("XL", for: clay, in: colors))
    }

    @Test func withoutAColorASizeIsAvailableWhenAnyColorHasIt() {
        #expect(ProductVariantPickerLogic.isAvailable("L", for: nil, in: colors))
        #expect(!ProductVariantPickerLogic.isAvailable("XL", for: nil, in: colors))
    }

    @Test func changingTheColorClearsASizeItDoesNotHave() {
        #expect(ProductVariantPickerLogic.keptSize("M", for: clay, in: colors) == nil)
    }

    @Test func changingTheColorKeepsASizeItHas() {
        #expect(ProductVariantPickerLogic.keptSize("S", for: clay, in: colors) == "S")
    }

    @Test func stockOfTheKeptSizeAsksForASizeInsteadOfSayingSoldOut() {
        let shown = ProductVariantPickerLogic.keptSize("M", for: clay, in: colors)

        #expect(ProductVariantPickerLogic.stock(of: shown, in: clay, lowStockThreshold: 3) == .chooseSize)
    }

    @Test func noSizeStaysNoSize() {
        #expect(ProductVariantPickerLogic.keptSize(nil, for: ocean, in: colors) == nil)
    }

    @Test func stockAsksForWhatIsMissing() {
        #expect(ProductVariantPickerLogic.stock(of: "M", in: nil, lowStockThreshold: 3) == .chooseColor)
        #expect(ProductVariantPickerLogic.stock(of: nil, in: ocean, lowStockThreshold: 3) == .chooseSize)
    }

    @Test func stockIsLowUpToTheThresholdAndInStockAboveIt() {
        #expect(ProductVariantPickerLogic.stock(of: "M", in: ocean, lowStockThreshold: 3) == .low(2))
        #expect(ProductVariantPickerLogic.stock(of: "S", in: ocean, lowStockThreshold: 4) == .low(4))
        #expect(ProductVariantPickerLogic.stock(of: "S", in: ocean, lowStockThreshold: 3) == .inStock)
    }

    @Test func stockIsSoldOutForASizeTheColorDoesNotHave() {
        #expect(ProductVariantPickerLogic.stock(of: "L", in: ocean, lowStockThreshold: 3) == .soldOut)
        #expect(ProductVariantPickerLogic.stock(of: "XL", in: clay, lowStockThreshold: 3) == .soldOut)
    }
}
