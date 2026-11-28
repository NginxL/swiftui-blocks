// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct PaymentSuccessScreenTests {
    @Test func lastFourKeepsOnlyTheFinalDigits() {
        #expect(PaymentSuccessScreenLogic.lastFour(of: "4000 1234 5678 9012") == "9012")
        #expect(PaymentSuccessScreenLogic.lastFour(of: "ES91-2100-0418-4502-0005-1332") == "1332")
    }

    @Test func lastFourOfAShortOrEmptyNumberIsWhatThereIs() {
        #expect(PaymentSuccessScreenLogic.lastFour(of: "57") == "57")
        #expect(PaymentSuccessScreenLogic.lastFour(of: "") == "")
        #expect(PaymentSuccessScreenLogic.lastFour(of: "no digits") == "")
    }

    @Test func maskedMethodHidesAllButTheLastFourDigits() {
        #expect(PaymentSuccessScreenLogic.maskedMethod("Debit card", number: "4000 1234 5678 9012") == "Debit card •••• 9012")
    }

    @Test func maskedMethodWithoutDigitsIsTheNameAlone() {
        #expect(PaymentSuccessScreenLogic.maskedMethod("Wallet", number: "") == "Wallet")
    }

    @Test func referenceIsGroupedInFoursInUppercase() {
        #expect(PaymentSuccessScreenLogic.groupedReference("tx7q4m92kd1a") == "TX7Q 4M92 KD1A")
    }

    @Test func referenceDropsSeparatorsAndLeavesAShortLastGroup() {
        #expect(PaymentSuccessScreenLogic.groupedReference(" tx-7q4m_92k d1 ") == "TX7Q 4M92 KD1")
        #expect(PaymentSuccessScreenLogic.groupedReference("ab") == "AB")
        #expect(PaymentSuccessScreenLogic.groupedReference("") == "")
    }
}
