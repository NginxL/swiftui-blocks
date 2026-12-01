// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct TOTPCodeRowTests {
    private let rfcSecret = Data("12345678901234567890".utf8)

    @Test(arguments: [
        (59.0, "94287082"),
        (1_111_111_109, "07081804"),
        (1_111_111_111, "14050471"),
        (1_234_567_890, "89005924"),
        (2_000_000_000, "69279037"),
        (20_000_000_000, "65353130"),
    ])
    func matchesTheTimeBasedVectorsOfRFC6238(time: Double, expected: String) {
        let date = Date(timeIntervalSince1970: time)

        #expect(TOTPCodeRowLogic.code(secret: rfcSecret, at: date, digits: 8) == expected)
    }

    @Test func matchesTheCounterVectorsOfRFC4226() {
        let codes = (0..<10).map { TOTPCodeRowLogic.code(secret: rfcSecret, counter: UInt64($0)) }

        #expect(codes == ["755224", "287082", "359152", "969429", "338314", "254676", "287922", "162583", "399871", "520489"])
    }

    @Test func keepsTheLeadingZerosOfACode() {
        let date = Date(timeIntervalSince1970: 1_111_111_109)

        #expect(TOTPCodeRowLogic.code(secret: rfcSecret, at: date) == "081804")
    }

    @Test func keepsTheSameCodeForTheWholeStep() {
        let start = TOTPCodeRowLogic.code(secret: rfcSecret, at: Date(timeIntervalSince1970: 30))
        let end = TOTPCodeRowLogic.code(secret: rfcSecret, at: Date(timeIntervalSince1970: 59.9))
        let next = TOTPCodeRowLogic.code(secret: rfcSecret, at: Date(timeIntervalSince1970: 60))

        #expect(start == end)
        #expect(next != end)
    }

    @Test(arguments: [
        (0.0, 30),
        (0.4, 30),
        (1, 29),
        (24.5, 6),
        (29, 1),
        (29.9, 1),
        (30, 30),
        (59, 1),
    ])
    func countsTheSecondsLeftInTheStep(time: Double, expected: Int) {
        #expect(TOTPCodeRowLogic.secondsLeft(at: Date(timeIntervalSince1970: time)) == expected)
    }

    @Test func warnsOnlyInTheLastFiveSeconds() {
        #expect(!TOTPCodeRowLogic.isExpiring(secondsLeft: 6))
        #expect(TOTPCodeRowLogic.isExpiring(secondsLeft: 5))
        #expect(TOTPCodeRowLogic.isExpiring(secondsLeft: 1))
    }

    @Test(arguments: [
        ("", ""),
        ("MY======", "f"),
        ("MZXQ====", "fo"),
        ("MZXW6===", "foo"),
        ("MZXW6YQ=", "foob"),
        ("MZXW6YTB", "fooba"),
        ("MZXW6YTBOI======", "foobar"),
    ])
    func decodesTheBase32VectorsOfRFC4648(text: String, expected: String) throws {
        let data = try #require(TOTPCodeRowLogic.decodeBase32(text))

        #expect(data == Data(expected.utf8))
    }

    @Test func decodesASecretAsAppsShowIt() throws {
        let data = try #require(TOTPCodeRowLogic.decodeBase32("gezd gnbv gy3t qojq gezd gnbv gy3t qojq"))

        #expect(data == rfcSecret)
    }

    @Test(arguments: ["MZXW1", "MZ-XW", "MZXW6YTBOI======X", "MZ=XW"])
    func rejectsASecretThatIsNotBase32(text: String) {
        #expect(TOTPCodeRowLogic.decodeBase32(text) == nil)
    }

    @Test func splitsACodeIntoTwoGroups() {
        #expect(TOTPCodeRowLogic.groups(of: "287082") == ["287", "082"])
        #expect(TOTPCodeRowLogic.groups(of: "94287082") == ["9428", "7082"])
        #expect(TOTPCodeRowLogic.groups(of: "1234567") == ["1234", "567"])
    }

    @Test func drawsTheRingEmptyAsTheCodeExpires() {
        #expect(TOTPCodeRowLogic.ringFraction(secondsLeft: 1) == 0)
        #expect(TOTPCodeRowLogic.ringFraction(secondsLeft: 16) == 0.5)
        #expect(TOTPCodeRowLogic.ringFraction(secondsLeft: 30) == 29.0 / 30)
    }

    @Test func ticksOnWholeSecondsOfTheCorrectedClock() {
        let now = Date(timeIntervalSince1970: 1_000.7)

        let start = TOTPCodeRowLogic.tickStart(now: now, clockOffset: 12.5)

        #expect(start.timeIntervalSince1970 == 1_000.5)
        #expect(start <= now)
    }

    @Test func spellsTheCodeDigitByDigit() {
        #expect(TOTPCodeRowLogic.spelledOut("081804") == "0 8 1 8 0 4")
    }
}
