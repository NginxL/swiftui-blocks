// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct CreditCardFormTests {
    private func date(year: Int, month: Int) throws -> Date {
        let calendar = Calendar(identifier: .gregorian)
        return try #require(calendar.date(from: DateComponents(year: year, month: month, day: 15, hour: 12)))
    }

    // MARK: - Formatting

    @Test func groupsASixteenDigitNumberInFours() {
        #expect(CreditCardFormLogic.formattedNumber("4242424242424242") == "4242 4242 4242 4242")
    }

    @Test func groupsAFifteenDigitNumberAsFourSixFive() {
        #expect(CreditCardFormLogic.formattedNumber("378282246310005") == "3782 822463 10005")
    }

    @Test func groupsAFourteenDigitNumberAsFourSixFour() {
        #expect(CreditCardFormLogic.formattedNumber("36227206271667") == "3622 720627 1667")
    }

    @Test func addsASpaceOnlyWhenADigitFollowsIt() {
        #expect(CreditCardFormLogic.formattedNumber("4242") == "4242")
        #expect(CreditCardFormLogic.formattedNumber("42424") == "4242 4")
    }

    @Test func dropsWhatIsNotADigitAndCutsAtTheLengthOfTheKind() {
        #expect(CreditCardFormLogic.formattedNumber("4242-4242 4242.4242 99") == "4242 4242 4242 4242")
        #expect(CreditCardFormLogic.formattedNumber("3782 8224 6310 0059") == "3782 822463 10005")
    }

    @Test func readsDigitsOfOtherScriptsAsWesternDigits() {
        #expect(CreditCardFormLogic.digits(in: "٤٢٤٢") == "4242")
    }

    @Test func showsTheMissingDigitsOfTheCardAsDots() {
        #expect(CreditCardFormLogic.maskedNumber("424242") == "4242 42•• •••• ••••")
        #expect(CreditCardFormLogic.maskedNumber("37") == "37•• •••••• •••••")
    }

    @Test func formatsTheExpiryWithASlashOnlyWhenTheYearStarts() {
        #expect(CreditCardFormLogic.formattedExpiry("12") == "12")
        #expect(CreditCardFormLogic.formattedExpiry("123") == "12/3")
        #expect(CreditCardFormLogic.formattedExpiry("12/") == "12")
        #expect(CreditCardFormLogic.formattedExpiry("12345") == "12/34")
    }

    @Test func padsAMonthThatCanOnlyHaveOneDigit() {
        #expect(CreditCardFormLogic.formattedExpiry("4") == "04")
        #expect(CreditCardFormLogic.formattedExpiry("1") == "1")
        #expect(CreditCardFormLogic.formattedExpiry("0") == "0")
    }

    @Test func readsAPastedExpiryWithAFourDigitYear() {
        #expect(CreditCardFormLogic.formattedExpiry("12/2028") == "12/28")
    }

    @Test func cutsTheSecurityCodeAtTheLengthOfTheKind() {
        #expect(CreditCardFormLogic.formattedCode("12345", kind: .sixteenDigit) == "123")
        #expect(CreditCardFormLogic.formattedCode("12345", kind: .fifteenDigit) == "1234")
    }

    // MARK: - Kind

    @Test(arguments: [
        ("", CreditCardFormKind.unknown),
        ("4", .sixteenDigit),
        ("5", .unknown),
        ("51", .sixteenDigit),
        ("55", .sixteenDigit),
        ("56", .unknown),
        ("2221", .sixteenDigit),
        ("2720", .sixteenDigit),
        ("2721", .unknown),
        ("6011", .sixteenDigit),
        ("65", .sixteenDigit),
        ("34", .fifteenDigit),
        ("37", .fifteenDigit),
        ("36", .fourteenDigit),
        ("300", .fourteenDigit),
        ("305", .fourteenDigit),
        ("306", .unknown),
    ])
    func detectsTheKindFromTheFirstDigits(prefix: String, kind: CreditCardFormKind) {
        #expect(CreditCardFormLogic.kind(of: prefix) == kind)
    }

    @Test func givesEachKindItsLengthAndCodeLength() {
        #expect(CreditCardFormKind.unknown.length == 16)
        #expect(CreditCardFormKind.fifteenDigit.length == 15)
        #expect(CreditCardFormKind.fourteenDigit.length == 14)
        #expect(CreditCardFormKind.fifteenDigit.codeLength == 4)
        #expect(CreditCardFormKind.fourteenDigit.codeLength == 3)
    }

    // MARK: - Luhn

    @Test func acceptsNumbersThatPassTheLuhnCheck() {
        #expect(CreditCardFormLogic.passesLuhn("4242424242424242"))
        #expect(CreditCardFormLogic.passesLuhn("378282246310005"))
        #expect(CreditCardFormLogic.passesLuhn("5555555555554444"))
    }

    @Test func rejectsNumbersThatFailTheLuhnCheck() {
        #expect(!CreditCardFormLogic.passesLuhn("4242424242424241"))
        #expect(!CreditCardFormLogic.passesLuhn(""))
    }

    @Test func rejectsANumberThatIsShortOrFailsLuhn() throws {
        let now = try date(year: 2026, month: 11)

        #expect(CreditCardFormDetails(number: "").issue(in: .number, now: now) == .incompleteNumber)
        #expect(CreditCardFormDetails(number: "4242 4242 4242").issue(in: .number, now: now) == .incompleteNumber)
        #expect(CreditCardFormDetails(number: "4242 4242 4242 4241").issue(in: .number, now: now) == .invalidNumber)
        #expect(CreditCardFormDetails(number: "4242 4242 4242 4242").issue(in: .number, now: now) == nil)
    }

    // MARK: - Expiry

    @Test func acceptsACardThatExpiresThisMonth() throws {
        #expect(CreditCardFormLogic.expiryIssue("11/26", now: try date(year: 2026, month: 11)) == nil)
    }

    @Test func rejectsACardThatExpiredLastMonth() throws {
        #expect(CreditCardFormLogic.expiryIssue("10/26", now: try date(year: 2026, month: 11)) == .expired)
    }

    @Test func comparesTheYearBeforeTheMonthAcrossNewYear() throws {
        #expect(CreditCardFormLogic.expiryIssue("12/26", now: try date(year: 2027, month: 1)) == .expired)
        #expect(CreditCardFormLogic.expiryIssue("01/27", now: try date(year: 2026, month: 12)) == nil)
    }

    @Test func rejectsAMonthOutsideOneToTwelve() throws {
        let now = try date(year: 2026, month: 11)

        #expect(CreditCardFormLogic.expiryIssue("00/30", now: now) == .invalidMonth)
        #expect(CreditCardFormLogic.expiryIssue("13/30", now: now) == .invalidMonth)
    }

    @Test func rejectsAnIncompleteExpiry() throws {
        let now = try date(year: 2026, month: 11)

        #expect(CreditCardFormLogic.expiryIssue("", now: now) == .incompleteExpiry)
        #expect(CreditCardFormLogic.expiryIssue("12/3", now: now) == .incompleteExpiry)
    }

    // MARK: - Form

    @Test func isValidOnlyWhenEveryFieldIs() throws {
        let now = try date(year: 2026, month: 11)
        var details = CreditCardFormDetails(number: "4242 4242 4242 4242", name: "Alex Morgan", expiry: "12/30", securityCode: "123")

        #expect(details.isValid(now: now))

        details.name = "  "
        #expect(details.issue(in: .name, now: now) == .missingName)
        #expect(!details.isValid(now: now))
    }

    @Test func reportsCompletionOnlyOnTheKeystrokeThatCompletesTheNumber() {
        var details = CreditCardFormDetails()

        let almost = details.enter("424242424242424", in: .number)
        let last = details.enter("4242424242424242", in: .number)
        let extra = details.enter("4242 4242 4242 42429", in: .number)

        #expect(!almost)
        #expect(last)
        #expect(!extra)
        #expect(details.number == "4242 4242 4242 4242")
    }

    @Test func doesNotReportCompletionWhenAnOverlongNumberIsCutBack() {
        var details = CreditCardFormDetails(number: "4242 4242 4242 42429")

        let completed = details.enter("4242 4242 4242 42429", in: .number)

        #expect(!completed)
        #expect(details.number == "4242 4242 4242 4242")
    }

    @Test func reportsCompletionOnceTheExpiryHasItsYear() {
        var details = CreditCardFormDetails()

        let month = details.enter("123", in: .expiry)
        let year = details.enter("12/30", in: .expiry)
        let extra = details.enter("12/305", in: .expiry)

        #expect(!month)
        #expect(year)
        #expect(!extra)
        #expect(details[.expiry] == "12/30")
    }

    @Test func shortensTheCodeWhenTheNumberTurnsIntoAKindWithAShorterOne() {
        var details = CreditCardFormDetails(number: "37", securityCode: "1234")

        _ = details.enter("4", in: .number)

        #expect(details.securityCode == "123")
    }

    @Test func asksForFourCodeDigitsOnAFifteenDigitCard() throws {
        let now = try date(year: 2026, month: 11)
        var details = CreditCardFormDetails(number: "3782 822463 10005", securityCode: "123")

        #expect(details.issue(in: .securityCode, now: now) == .incompleteCode)

        details.securityCode = "1234"
        #expect(details.issue(in: .securityCode, now: now) == nil)
    }
}
