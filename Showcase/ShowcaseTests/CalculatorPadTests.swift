// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct CalculatorPadTests {
    private static let unitedStates = Locale(identifier: "en_US")

    private func key(_ character: Character) throws -> CalculatorPadKey {
        switch character {
        case "+": .operation(.add)
        case "-": .operation(.subtract)
        case "*": .operation(.multiply)
        case "/": .operation(.divide)
        case "=": .equals
        case ".": .decimal
        case "C": .clear
        case "s": .sign
        case "%": .percent
        default: .digit(try #require(character.wholeNumberValue))
        }
    }

    private func calculator(after keys: String) throws -> CalculatorPadEngine {
        var calculator = CalculatorPadEngine()
        for character in keys {
            calculator.press(try key(character))
        }
        return calculator
    }

    private func display(_ keys: String, locale: Locale = unitedStates) throws -> String {
        let calculator = try calculator(after: keys)
        return calculator.isError ? "Error" : calculator.display(locale: locale)
    }

    // MARK: - Entry

    @Test func startsAtZero() throws {
        #expect(try display("") == "0")
    }

    @Test func digitsReplaceTheLeadingZero() throws {
        #expect(try display("007") == "7")
        #expect(try display("0.07") == "0.07")
    }

    @Test func theEntryKeepsWhatWasTyped() throws {
        #expect(try display("12.") == "12.")
        #expect(try display("1.50") == "1.50")
        #expect(try display(".") == "0.")
        #expect(try display("1..5") == "1.5")
    }

    @Test func theEntryIsGroupedWithTheLocale() throws {
        #expect(try display("1234567.5") == "1,234,567.5")
        #expect(try display("1234567.5", locale: Locale(identifier: "de_DE")) == "1.234.567,5")
    }

    @Test func anEntryHoldsNineDigitsAtMost() throws {
        #expect(try display("1234567890") == "123,456,789")
        #expect(try display("12345678.95") == "12,345,678.9")
        #expect(try display("123456789.") == "123,456,789")
    }

    @Test func aRefusedDigitIsReported() throws {
        var calculator = try calculator(after: "123456789")

        #expect(calculator.press(.digit(1)) == .refused)
        #expect(calculator.press(.operation(.add)) == .accepted)
    }

    // MARK: - Operations

    @Test func equalsShowsTheResult() throws {
        #expect(try display("12+3=") == "15")
        #expect(try display("12-30=") == "-18")
        #expect(try display("6*7=") == "42")
        #expect(try display("1/4=") == "0.25")
    }

    @Test func decimalsAddWithoutBinaryErrors() throws {
        #expect(try display(".1+.2=") == "0.3")
    }

    @Test func operationsChainAsTheyAreEntered() throws {
        #expect(try display("2+3*4=") == "20")
        #expect(try display("2+3*") == "5")
    }

    @Test func aSecondOperationReplacesThePendingOne() throws {
        #expect(try display("8+*2=") == "16")
    }

    @Test func thePendingOperationIsHighlightedUntilTheNextDigit() throws {
        #expect(try calculator(after: "8*").highlighted == .multiply)
        #expect(try calculator(after: "8*2").highlighted == nil)
        #expect(try calculator(after: "8*2=").highlighted == nil)
    }

    @Test func equalsAgainRepeatsTheLastOperation() throws {
        #expect(try display("2+3==") == "8")
        #expect(try display("10-1===") == "7")
    }

    @Test func equalsRightAfterAnOperationUsesTheDisplay() throws {
        #expect(try display("5*=") == "25")
        #expect(try display("5*==") == "125")
    }

    @Test func aNewNumberAfterEqualsStartsANewCalculation() throws {
        #expect(try display("2+3=7") == "7")
        #expect(try display("2+3=7*2=") == "14")
    }

    @Test func anOperationAfterEqualsContinuesFromTheResult() throws {
        #expect(try display("2+3=*2=") == "10")
    }

    @Test func equalsWithoutAnOperationKeepsTheNumber() throws {
        #expect(try display("5=") == "5")
        #expect(try display("12.=") == "12")
    }

    // MARK: - Percent and sign

    @Test func percentDividesTheEntryByAHundred() throws {
        #expect(try display("50%") == "0.5")
        #expect(try display("200*15%=") == "30")
    }

    @Test func percentActsOnAResult() throws {
        #expect(try display("40+10=%") == "0.5")
    }

    @Test func signTogglesTheEntry() throws {
        #expect(try display("12s") == "-12")
        #expect(try display("12ss") == "12")
        #expect(try display("12s3") == "-123")
    }

    @Test func signOnZeroKeepsTheMinusForTheNextDigit() throws {
        #expect(try display("s") == "-0")
        #expect(try display("s5") == "-5")
        #expect(try display("9-s4=") == "13")
    }

    @Test func signActsOnAResult() throws {
        #expect(try display("2+3=s") == "-5")
        #expect(try display("2+3=s+1=") == "-4")
    }

    // MARK: - Results

    @Test func aResultShowsNineSignificantDigits() throws {
        #expect(try display("1/3=") == "0.333333333")
        #expect(try display("2/3=") == "0.666666667")
        #expect(try display("1/3=*3=") == "1")
    }

    @Test func aLargeResultTurnsScientific() throws {
        #expect(try display("999999999*999999999=") == "9.99999998E17")
        #expect(try display("123456789*10=") == "1.23456789E9")
    }

    @Test func aResultIsGroupedWithTheLocale() throws {
        #expect(try display("1500*2=") == "3,000")
        #expect(try display("1500*2=", locale: Locale(identifier: "de_DE")) == "3.000")
    }

    @Test func aResultIsReported() throws {
        var calculator = try calculator(after: "2+3")

        #expect(calculator.press(.operation(.add)) == .result)
        #expect(calculator.press(.digit(1)) == .accepted)
        #expect(calculator.press(.equals) == .result)
    }

    // MARK: - Errors and clearing

    @Test func dividingByZeroIsAnError() throws {
        #expect(try display("8/0=") == "Error")
        #expect(try display("8/0+") == "Error")
    }

    @Test func aResultTooLargeForDecimalIsAnError() throws {
        #expect(try display("999999999*" + String(repeating: "=", count: 17)) != "Error")
        #expect(try display("999999999*" + String(repeating: "=", count: 18)) == "Error")
    }

    @Test func aProductTooSmallForDecimalIsZero() throws {
        #expect(try display(".00000001*" + String(repeating: "=", count: 15)) == "1E-128")
        #expect(try display(".00000001*" + String(repeating: "=", count: 16)) == "0")
        #expect(try display(".00000001*" + String(repeating: "=", count: 18)) == "0")
    }

    @Test func aLongProductTooSmallForItsDigitsIsZeroFromAbout1EMinus90() throws {
        #expect(try display("1/3=*.00000001" + String(repeating: "=", count: 11)) == "3.33333333E-89")
        #expect(try display("1/3=*.00000001" + String(repeating: "=", count: 12)) == "0")
    }

    @Test func aQuotientTooSmallForDecimalIsZero() throws {
        #expect(try display("1/999999999" + String(repeating: "=", count: 11)) == "0")
        #expect(try display("1/999999999" + String(repeating: "=", count: 13)) == "0")
    }

    @Test func aPercentTooSmallForDecimalIsZero() throws {
        #expect(try display("1" + String(repeating: "%", count: 70)) == "0")
    }

    @Test func negativeNumbersMultiplyAndDivide() throws {
        #expect(try display("6s*7s=") == "42")
        #expect(try display("6s*7=") == "-42")
        #expect(try display("1s/4=") == "-0.25")
    }

    @Test func anErrorIgnoresEveryKeyButClear() throws {
        var calculator = try calculator(after: "8/0=")

        #expect(calculator.press(.digit(4)) == .refused)
        #expect(calculator.press(.equals) == .refused)
        #expect(calculator.isError)
        #expect(calculator.press(.clear) == .accepted)
        #expect(calculator.display(locale: Self.unitedStates) == "0")
    }

    @Test func clearForgetsTheWholeCalculation() throws {
        #expect(try display("2+3C=") == "0")
        #expect(try display("2+3=C=") == "0")
    }

    @Test func startingFromANumberShowsIt() {
        let calculator = CalculatorPadEngine(number: 84.5)

        #expect(calculator.number == 84.5)
        #expect(calculator.display(locale: Self.unitedStates) == "84.5")
    }
}
