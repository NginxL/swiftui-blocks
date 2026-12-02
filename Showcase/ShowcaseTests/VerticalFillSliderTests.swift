// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct VerticalFillSliderTests {
    private let range = 20.0...120.0
    private let volume = ["speaker.fill", "speaker.wave.1.fill", "speaker.wave.2.fill", "speaker.wave.3.fill"]

    @Test func aValueBecomesTheShareOfTheHeightItFills() {
        #expect(VerticalFillSliderLogic.fraction(of: 20, in: range) == 0)
        #expect(VerticalFillSliderLogic.fraction(of: 70, in: range) == 0.5)
        #expect(VerticalFillSliderLogic.fraction(of: 120, in: range) == 1)
    }

    @Test func aValueOutsideTheRangeFillsNoMoreThanTheSlider() {
        #expect(VerticalFillSliderLogic.fraction(of: -300, in: range) == 0)
        #expect(VerticalFillSliderLogic.fraction(of: 900, in: range) == 1)
        #expect(VerticalFillSliderLogic.fraction(of: .nan, in: range) == 0)
        #expect(VerticalFillSliderLogic.fraction(of: 5, in: 5...5) == 0)
    }

    @Test func draggingUpRaisesTheLevelFromWhereItWas() {
        #expect(VerticalFillSliderLogic.fraction(from: 0.25, dragged: -100, height: 200) == 0.75)
        #expect(VerticalFillSliderLogic.fraction(from: 0.75, dragged: 50, height: 200) == 0.5)
        #expect(VerticalFillSliderLogic.fraction(from: 0.4, dragged: 0, height: 200) == 0.4)
    }

    @Test func aDragPastTheEndsIsNotClampedYetSoItCanStretch() {
        #expect(VerticalFillSliderLogic.fraction(from: 0.75, dragged: -100, height: 200) == 1.25)
        #expect(VerticalFillSliderLogic.fraction(from: 0.25, dragged: 100, height: 200) == -0.25)
    }

    @Test func aSliderWithNoHeightIgnoresTheDrag() {
        #expect(VerticalFillSliderLogic.fraction(from: 0.3, dragged: -80, height: 0) == 0.3)
    }

    @Test func theValueWrittenStaysInsideTheRange() {
        #expect(VerticalFillSliderLogic.value(at: 0.5, in: range) == 70)
        #expect(VerticalFillSliderLogic.value(at: 1.4, in: range) == 120)
        #expect(VerticalFillSliderLogic.value(at: -0.2, in: range) == 20)
        #expect(VerticalFillSliderLogic.value(at: .nan, in: range) == 20)
    }

    @Test func insideTheRangeTheSliderDoesNotStretch() {
        #expect(VerticalFillSliderLogic.stretch(at: 0, height: 200, limit: 16) == 0)
        #expect(VerticalFillSliderLogic.stretch(at: 0.6, height: 200, limit: 16) == 0)
        #expect(VerticalFillSliderLogic.stretch(at: 1, height: 200, limit: 16) == 0)
    }

    @Test func pastTheTopItStretchesUpAndPastTheBottomDown() {
        #expect(VerticalFillSliderLogic.stretch(at: 1.25, height: 200, limit: 16) > 0)
        #expect(VerticalFillSliderLogic.stretch(at: -0.25, height: 200, limit: 16) < 0)
        #expect(VerticalFillSliderLogic.stretch(at: 1.25, height: 200, limit: 16) == -VerticalFillSliderLogic.stretch(at: -0.25, height: 200, limit: 16))
    }

    @Test func theStretchGrowsLessThanTheFingerAndNeverReachesTheLimit() {
        let near = VerticalFillSliderLogic.stretch(at: 1.1, height: 200, limit: 16)
        let far = VerticalFillSliderLogic.stretch(at: 1.5, height: 200, limit: 16)
        let farther = VerticalFillSliderLogic.stretch(at: 9, height: 200, limit: 16)

        #expect(near < 20)
        #expect(near < far)
        #expect(far < farther)
        #expect(farther < 16)
    }

    @Test func eachSymbolTakesAnEqualBandOfTheLevel() {
        #expect(VerticalFillSliderLogic.symbol(at: 0, in: volume) == "speaker.fill")
        #expect(VerticalFillSliderLogic.symbol(at: 0.24, in: volume) == "speaker.fill")
        #expect(VerticalFillSliderLogic.symbol(at: 0.25, in: volume) == "speaker.wave.1.fill")
        #expect(VerticalFillSliderLogic.symbol(at: 0.6, in: volume) == "speaker.wave.2.fill")
        #expect(VerticalFillSliderLogic.symbol(at: 1, in: volume) == "speaker.wave.3.fill")
    }

    @Test func theSymbolForALevelOutsideTheEndsIsTheOneAtTheEnd() {
        #expect(VerticalFillSliderLogic.symbol(at: -1, in: volume) == "speaker.fill")
        #expect(VerticalFillSliderLogic.symbol(at: 3, in: volume) == "speaker.wave.3.fill")
        #expect(VerticalFillSliderLogic.symbol(at: .nan, in: volume) == "speaker.fill")
    }

    @Test func oneSymbolStaysAndNoSymbolsDrawNone() {
        #expect(VerticalFillSliderLogic.symbol(at: 0.7, in: ["sun.max.fill"]) == "sun.max.fill")
        #expect(VerticalFillSliderLogic.symbol(at: 0.7, in: []) == nil)
    }

    @MainActor
    @Test func theDefaultLabelIsALocalizableText() {
        let slider = VerticalFillSlider(value: .constant(0.5))

        #expect(slider.label.key == "Level")
    }
}
