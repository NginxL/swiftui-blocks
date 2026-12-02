// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
import UIKit
@testable import Showcase

struct InlineBannerAlertTests {
    @Test func everyToneHasItsOwnSymbol() {
        let symbols = InlineBannerAlertTone.allCases.map(\.systemImage)

        #expect(Set(symbols).count == InlineBannerAlertTone.allCases.count)
    }

    @Test(arguments: InlineBannerAlertTone.allCases)
    func everySymbolExistsInSFSymbols(tone: InlineBannerAlertTone) {
        #expect(UIImage(systemName: tone.systemImage) != nil)
    }

    @Test func voiceOverNamesEachTone() {
        let names = InlineBannerAlertTone.allCases.map { String(localized: $0.title) }

        #expect(names == ["Info", "Success", "Warning", "Error"])
    }

    @Test func aBannerWithoutADurationStays() {
        #expect(InlineBannerAlertLogic.dismissDelay(nil, voiceOverEnabled: false) == nil)
    }

    @Test func aDurationOfZeroOrLessNeverDismisses() {
        #expect(InlineBannerAlertLogic.dismissDelay(.zero, voiceOverEnabled: false) == nil)
        #expect(InlineBannerAlertLogic.dismissDelay(.seconds(-2), voiceOverEnabled: false) == nil)
    }

    @Test func voiceOverDoublesTheDuration() {
        #expect(InlineBannerAlertLogic.dismissDelay(.seconds(4), voiceOverEnabled: false) == .seconds(4))
        #expect(InlineBannerAlertLogic.dismissDelay(.seconds(4), voiceOverEnabled: true) == .seconds(8))
    }
}
