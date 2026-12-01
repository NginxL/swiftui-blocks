// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct PhoneNumberFieldTests {
    private func country(_ id: String) throws -> PhoneNumberFieldCountry {
        try #require(PhoneNumberFieldCountry.all.first { $0.id == id })
    }

    // MARK: - Formatting

    @Test func formatsDigitByDigitWithThePatternOfTheCountry() throws {
        let unitedStates = try country("US")

        let typed = (1...10).map { PhoneNumberFieldLogic.format(String("2025550143".prefix($0)), for: unitedStates) }

        #expect(typed[1] == "(20")
        #expect(typed[2] == "(202")
        #expect(typed[3] == "(202) 5")
        #expect(typed[6] == "(202) 555-0")
        #expect(typed[9] == "(202) 555-0143")
    }

    @Test func aSingleDigitIsWrittenAloneSoTheFirstKeystrokeDoesNotRewriteTheField() throws {
        let unitedStates = try country("US")

        #expect(PhoneNumberFieldLogic.format("2", for: unitedStates) == "2")
        #expect(PhoneNumberFieldLogic.format("20", for: unitedStates) == "(20")
    }

    @Test func deletingTheSeparatorAfterAGroupLeavesTheGroup() throws {
        let unitedStates = try country("US")

        let digits = PhoneNumberFieldLogic.edit("(202) ", country: unitedStates, countries: PhoneNumberFieldCountry.all).digits

        #expect(digits == "202")
        #expect(PhoneNumberFieldLogic.format(digits, for: unitedStates) == "(202")
    }

    @Test func groupsByThreesWhenTheCountryHasNoPattern() throws {
        let sweden = try country("SE")

        #expect(PhoneNumberFieldLogic.format("70123456", for: sweden) == "701 234 56")
    }

    // MARK: - Digits

    @Test func keepsOnlyDigitsAndStopsAtTheLongestNumber() throws {
        let spain = try country("ES")

        let edit = PhoneNumberFieldLogic.edit("61a2-34 56 78 99 00", country: spain, countries: PhoneNumberFieldCountry.all)

        #expect(edit.digits == "612345678")
        #expect(edit.country == spain)
    }

    @Test func readsDigitsFromOtherScriptsAsASCII() throws {
        let spain = try country("ES")

        #expect(PhoneNumberFieldLogic.digits(of: "٦١٢ ٣٤", for: spain) == "61234")
    }

    @Test func dropsTheLeadingTrunkZeroExceptWhereItIsPartOfTheNumber() throws {
        #expect(PhoneNumberFieldLogic.digits(of: "07700 900123", for: try country("GB")) == "7700900123")
        #expect(PhoneNumberFieldLogic.digits(of: "06 1234 5678", for: try country("IT")) == "0612345678")
    }

    @Test func aGenericCountryAllowsFifteenDigitsWithItsCode() throws {
        let ireland = try country("IE")

        #expect(PhoneNumberFieldLogic.digits(of: "1234567890123456", for: ireland).count == 12)
    }

    @Test func changingCountryCutsDigitsToTheNewLongest() throws {
        let edit = PhoneNumberFieldLogic.edit("(202) 555-0143", country: try country("ES"), countries: PhoneNumberFieldCountry.all)

        #expect(edit.digits == "202555014")
    }

    // MARK: - Editing in the middle

    private func change(_ text: String, cursorAt offset: Int, from previous: String, in id: String = "US") throws -> (country: PhoneNumberFieldCountry, digits: String, cursor: Int?) {
        let cursor = text.index(text.startIndex, offsetBy: offset)
        return PhoneNumberFieldLogic.change(text, cursor: cursor, previous: previous, country: try country(id), countries: PhoneNumberFieldCountry.all)
    }

    @Test func deletingADigitInTheMiddleKeepsTheCursorThere() throws {
        let deleted = try change("(202) 55-0143", cursorAt: 8, from: "(202) 555-0143")
        let retyped = try change("(202) 5560-143", cursorAt: 9, from: "(202) 550-143")

        #expect(deleted.digits == "202550143")
        #expect(deleted.cursor == 5)
        #expect(retyped.digits == "2025560143")
        #expect(retyped.cursor == 6)
    }

    @Test func typingIntoAFullNumberIsRefused() throws {
        let edit = try change("(202) 5559-0143", cursorAt: 10, from: "(202) 555-0143")

        #expect(edit.digits == "2025550143")
        #expect(edit.cursor == 6)
    }

    @Test func deletingOnlyASeparatorAlsoDeletesTheDigitBeforeIt() throws {
        let edit = try change("(202) 5550143", cursorAt: 9, from: "(202) 555-0143")

        #expect(edit.digits == "202550143")
        #expect(edit.cursor == 5)
    }

    @Test func replacingTheTextWithTheSameDigitsKeepsThemAll() throws {
        let edit = try change("202-555-0143", cursorAt: 12, from: "(202) 555-0143")

        #expect(edit.digits == "2025550143")
        #expect(edit.cursor == 10)
    }

    @Test func deletingTheFirstDigitDropsTheTrunkZeroBeforeTheCursor() throws {
        let edit = try change("(02) 555-0143", cursorAt: 1, from: "(202) 555-0143")

        #expect(edit.digits == "25550143")
        #expect(edit.cursor == 0)
    }

    @Test func pastingWithAPlusPutsTheCursorAtTheEnd() throws {
        let edit = try change("+34 612 34 56 78", cursorAt: 16, from: "")

        #expect(edit.country == (try country("ES")))
        #expect(edit.digits == "612345678")
        #expect(edit.cursor == nil)
    }

    @Test func placesTheCursorRightAfterACountOfDigits() {
        let text = "\u{200E}(202) 555-0143"

        #expect(text[..<PhoneNumberFieldLogic.cursor(after: 0, in: text)] == "\u{200E}(")
        #expect(text[..<PhoneNumberFieldLogic.cursor(after: 3, in: text)] == "\u{200E}(202")
        #expect(text[..<PhoneNumberFieldLogic.cursor(after: 6, in: text)] == "\u{200E}(202) 555")
        #expect(PhoneNumberFieldLogic.cursor(after: 10, in: text) == text.endIndex)
    }

    // MARK: - International form

    @Test func writesTheInternationalFormWithAPlusTheCodeAndTheDigits() throws {
        #expect(PhoneNumberFieldLogic.international("612345678", for: try country("ES")) == "+34612345678")
        #expect(PhoneNumberFieldLogic.international("2025550143", for: try country("US")) == "+12025550143")
    }

    @Test func theInternationalFormIsEmptyWithoutDigits() throws {
        #expect(PhoneNumberFieldLogic.international("", for: try country("ES")) == "")
    }

    // MARK: - Pasting

    @Test func pastingANumberWithAPlusSelectsItsCountry() throws {
        let edit = PhoneNumberFieldLogic.edit("+34 612 34 56 78", country: try country("US"), countries: PhoneNumberFieldCountry.all)

        #expect(edit.country == (try country("ES")))
        #expect(edit.digits == "612345678")
    }

    @Test func pastingReadsAThreeDigitCodeAndDropsTheTrunkZero() throws {
        let edit = PhoneNumberFieldLogic.edit("+351 912 345 678", country: try country("US"), countries: PhoneNumberFieldCountry.all)
        let british = PhoneNumberFieldLogic.edit("+44 (0)7700 900123", country: try country("US"), countries: PhoneNumberFieldCountry.all)

        #expect(edit.country == (try country("PT")))
        #expect(edit.digits == "912345678")
        #expect(british.country == (try country("GB")))
        #expect(british.digits == "7700900123")
    }

    @Test func pastingASharedCodeKeepsTheCurrentCountryOrTakesTheFirst() throws {
        let canada = PhoneNumberFieldLogic.edit("+1 416 555 0199", country: try country("CA"), countries: PhoneNumberFieldCountry.all)
        let fromSpain = PhoneNumberFieldLogic.edit("+1 416 555 0199", country: try country("ES"), countries: PhoneNumberFieldCountry.all)

        #expect(canada.country == (try country("CA")))
        #expect(fromSpain.country == (try country("US")))
        #expect(fromSpain.digits == "4165550199")
    }

    @Test func pastingInTheMiddleReadsFromThePlus() throws {
        let edit = PhoneNumberFieldLogic.edit("612+33 6 12 34 56 78", country: try country("ES"), countries: PhoneNumberFieldCountry.all)

        #expect(edit.country == (try country("FR")))
        #expect(edit.digits == "612345678")
    }

    @Test func aPlusWithoutAKnownCodeIsDroppedAndTheCountryStays() throws {
        let spain = try country("ES")

        let plus = PhoneNumberFieldLogic.edit("+", country: spain, countries: PhoneNumberFieldCountry.all)
        let unknown = PhoneNumberFieldLogic.edit("+999 1234", country: spain, countries: PhoneNumberFieldCountry.all)

        #expect(plus.country == spain)
        #expect(plus.digits == "")
        #expect(unknown.country == spain)
        #expect(unknown.digits == "9991234")
    }

    // MARK: - Validity

    @Test func isValidOnlyWithinTheLengthsOfTheCountry() throws {
        let spain = try country("ES")
        let germany = try country("DE")

        #expect(!PhoneNumberFieldLogic.isValid("61234567", for: spain))
        #expect(PhoneNumberFieldLogic.isValid("612345678", for: spain))
        #expect(!PhoneNumberFieldLogic.isValid("151234567", for: germany))
        #expect(PhoneNumberFieldLogic.isValid("1512345678", for: germany))
        #expect(PhoneNumberFieldLogic.isValid("15123456789", for: germany))
    }

    // MARK: - Search

    @Test func searchesByNameOrByCodeAndSortsByName() {
        let english = Locale(identifier: "en_US")

        let byName = PhoneNumberFieldLogic.search("spa", in: PhoneNumberFieldCountry.all, locale: english)
        let byCode = PhoneNumberFieldLogic.search("+1", in: PhoneNumberFieldCountry.all, locale: english)
        let everything = PhoneNumberFieldLogic.search(" ", in: PhoneNumberFieldCountry.all, locale: english)

        #expect(byName.map(\.id) == ["ES"])
        #expect(byCode.map(\.id) == ["CA", "US"])
        #expect(everything.count == PhoneNumberFieldCountry.all.count)
        #expect(everything.first?.id == "AR")
    }

    // MARK: - Table

    @Test func everyCountryIsARegionWithAPatternThatFitsItsLengths() {
        let regions = Set(Locale.Region.isoRegions.map(\.identifier))

        for country in PhoneNumberFieldCountry.all {
            #expect(regions.contains(country.id), "\(country.id)")
            #expect(country.pattern.filter { $0 == "#" }.count == country.lengths.upperBound, "\(country.id)")
            #expect(country.dialCode.allSatisfy(\.isASCII) && country.dialCode.allSatisfy(\.isNumber), "\(country.id)")
        }
    }

    @Test func noDialCodeStartsAnotherOne() {
        let codes = Set(PhoneNumberFieldCountry.all.map(\.dialCode))

        for code in codes {
            #expect(!codes.contains { $0 != code && $0.hasPrefix(code) }, "\(code)")
        }
    }

    @Test func buildsTheFlagFromTheRegionCode() throws {
        #expect(try country("ES").flag == "🇪🇸")
    }
}
