// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct AmountEntryKeypadTests {
    private let limit: Decimal = 1_000
    private let unitedStates = Locale(identifier: "en_US")

    private func press(_ key: AmountEntryKeypadKey, on text: String, limit: Decimal = 1_000, fractionDigits: Int = 2) -> String? {
        AmountEntryKeypadLogic.text(text, pressing: key, limit: limit, fractionDigits: fractionDigits)
    }

    // MARK: - Editing

    @Test func aDigitIsAddedAtTheEnd() {
        #expect(press(.digit(5), on: "12") == "125")
        #expect(press(.digit(0), on: "") == "0")
    }

    @Test func aLoneZeroIsReplacedByTheNextDigit() {
        #expect(press(.digit(7), on: "0") == "7")
        #expect(press(.digit(0), on: "0") == "0")
    }

    @Test func theSeparatorOnAnEmptyAmountStartsWithZero() {
        #expect(press(.separator, on: "") == "0.")
        #expect(press(.separator, on: "0") == "0.")
        #expect(press(.separator, on: "12") == "12.")
    }

    @Test func aSecondSeparatorIsRefused() {
        #expect(press(.separator, on: "1.2") == nil)
        #expect(press(.separator, on: "1.") == nil)
    }

    @Test func aThirdDecimalIsRefused() {
        #expect(press(.digit(3), on: "1.2") == "1.23")
        #expect(press(.digit(3), on: "1.23") == nil)
    }

    @Test func deleteRemovesTheLastCharacter() {
        #expect(press(.delete, on: "125") == "12")
        #expect(press(.delete, on: "12.") == "12")
        #expect(press(.delete, on: "") == "")
    }

    @Test func deletingBackThroughZeroPointEndsEmpty() {
        #expect(press(.delete, on: "0.5") == "0.")
        #expect(press(.delete, on: "0.") == "")
    }

    // MARK: - Limit

    @Test func anAmountEqualToTheLimitIsAllowed() {
        #expect(press(.digit(0), on: "100") == "1000")
        #expect(press(.digit(9), on: "999.9") == "999.99")
    }

    @Test func aDigitPastTheLimitIsRefused() {
        #expect(press(.digit(0), on: "1000") == nil)
        #expect(press(.digit(1), on: "1000.0") == nil)
    }

    @Test func theLimitTakesTheSeparatorButNotTheNextDigit() {
        #expect(press(.separator, on: "100", limit: 100) == "100.")
        #expect(press(.digit(1), on: "100.", limit: 100) == nil)
        #expect(press(.digit(0), on: "100.", limit: 100) == "100.0")
    }

    @Test func aPresetAddsToTheAmount() throws {
        let ten = try #require(Decimal(string: "10"))

        #expect(AmountEntryKeypadLogic.text("12.5", adding: ten, limit: limit, fractionDigits: 2) == "22.50")
        #expect(AmountEntryKeypadLogic.text("", adding: ten, limit: limit, fractionDigits: 2) == "10")
        #expect(AmountEntryKeypadLogic.text("12.", adding: ten, limit: limit, fractionDigits: 2) == "22")
    }

    @Test func aPresetPastTheLimitIsRefused() {
        #expect(AmountEntryKeypadLogic.text("995", adding: 10, limit: limit, fractionDigits: 2) == nil)
        #expect(AmountEntryKeypadLogic.text("990", adding: 10, limit: limit, fractionDigits: 2) == "1000")
    }

    @Test func anAmountFromAPresetCanStillBeDeletedDigitByDigit() throws {
        let text = try #require(AmountEntryKeypadLogic.text("12.5", adding: 10, limit: limit, fractionDigits: 2))

        #expect(press(.delete, on: text) == "22.5")
    }

    // MARK: - Currencies without decimals

    @Test func theDecimalsFollowTheCurrencyUpToTwo() {
        #expect(AmountEntryKeypadLogic.fractionDigits(currencyCode: "USD") == 2)
        #expect(AmountEntryKeypadLogic.fractionDigits(currencyCode: "EUR") == 2)
        #expect(AmountEntryKeypadLogic.fractionDigits(currencyCode: "JPY") == 0)
        #expect(AmountEntryKeypadLogic.fractionDigits(currencyCode: "KRW") == 0)
        #expect(AmountEntryKeypadLogic.fractionDigits(currencyCode: "KWD") == 2)
    }

    @Test func aCurrencyWithoutDecimalsRefusesTheSeparator() {
        #expect(press(.separator, on: "12", fractionDigits: 0) == nil)
        #expect(press(.separator, on: "", fractionDigits: 0) == nil)
        #expect(press(.digit(5), on: "12", fractionDigits: 0) == "125")
    }

    @Test func aCurrencyWithoutDecimalsRoundsAnAmountToWholeUnits() throws {
        #expect(AmountEntryKeypadLogic.text(for: try #require(Decimal(string: "12.4")), fractionDigits: 0) == "12")
        #expect(AmountEntryKeypadLogic.text(for: try #require(Decimal(string: "12.6")), fractionDigits: 0) == "13")
        #expect(AmountEntryKeypadLogic.text("12", adding: try #require(Decimal(string: "10.6")), limit: limit, fractionDigits: 0) == "23")
    }

    // MARK: - Conversion

    @Test func theTextBecomesADecimal() throws {
        #expect(AmountEntryKeypadLogic.amount(of: "12.05") == (try #require(Decimal(string: "12.05"))))
        #expect(AmountEntryKeypadLogic.amount(of: "12.") == 12)
        #expect(AmountEntryKeypadLogic.amount(of: "") == 0)
    }

    @Test func anAmountBecomesTextWithTwoDecimalsOrNone() throws {
        #expect(AmountEntryKeypadLogic.text(for: try #require(Decimal(string: "12.5")), fractionDigits: 2) == "12.50")
        #expect(AmountEntryKeypadLogic.text(for: try #require(Decimal(string: "3.456")), fractionDigits: 2) == "3.46")
        #expect(AmountEntryKeypadLogic.text(for: 1_250, fractionDigits: 2) == "1250")
        #expect(AmountEntryKeypadLogic.text(for: 0, fractionDigits: 2) == "")
        #expect(AmountEntryKeypadLogic.text(for: -4, fractionDigits: 2) == "")
    }

    // MARK: - Display

    @Test func theDisplayKeepsWhatWasTyped() {
        #expect(AmountEntryKeypadLogic.display("12.5", currencyCode: "USD", locale: unitedStates) == "$12.5")
        #expect(AmountEntryKeypadLogic.display("12.", currencyCode: "USD", locale: unitedStates) == "$12.")
        #expect(AmountEntryKeypadLogic.display("12.50", currencyCode: "USD", locale: unitedStates) == "$12.50")
        #expect(AmountEntryKeypadLogic.display("", currencyCode: "USD", locale: unitedStates) == "$0")
    }

    @Test func theDisplayGroupsThousands() {
        #expect(AmountEntryKeypadLogic.display("1250", currencyCode: "USD", locale: unitedStates) == "$1,250")
    }

    @Test func theDisplayFollowsTheLocaleAndTheCurrency() {
        let text = AmountEntryKeypadLogic.display("12.5", currencyCode: "EUR", locale: Locale(identifier: "es_ES"))

        #expect(text.contains("12,5"))
        #expect(text.contains("€"))
    }

    // MARK: - Font scale

    @Test func aShortAmountKeepsTheFullSize() {
        #expect(AmountEntryKeypadLogic.fontScale(forLength: 1) == CGFloat(1))
        #expect(AmountEntryKeypadLogic.fontScale(forLength: 5) == CGFloat(1))
    }

    @Test func theFontShrinksAsTheAmountGrows() {
        let six = AmountEntryKeypadLogic.fontScale(forLength: 6)
        let nine = AmountEntryKeypadLogic.fontScale(forLength: 9)

        #expect(six < 1)
        #expect(nine < six)
    }

    @Test func theFontNeverShrinksBelowHalf() {
        #expect(AmountEntryKeypadLogic.fontScale(forLength: 10) == CGFloat(0.5))
        #expect(AmountEntryKeypadLogic.fontScale(forLength: 40) == CGFloat(0.5))
    }

    // MARK: - Keys and motion

    @Test func theKeypadHasTwelveKeysWithEveryDigit() {
        let keys = AmountEntryKeypadLogic.rows.flatMap { $0 }

        #expect(keys.count == 12)
        #expect(Set(keys.compactMap { if case .digit(let digit) = $0 { digit } else { nil } }) == Set(0...9))
        #expect(keys.contains(.separator))
        #expect(keys.last == .delete)
    }

    @Test func theShakeAndTheFlashStartAndEndAtRest() {
        #expect(AmountEntryKeypadLogic.shake(at: 0) == 0)
        #expect(AmountEntryKeypadLogic.shake(at: 1) == 0)
        #expect(AmountEntryKeypadLogic.flash(at: 0) == 0)
        #expect(AmountEntryKeypadLogic.flash(at: 1) == 0)
        #expect(AmountEntryKeypadLogic.flash(at: 0.5) == 1)
    }
}
