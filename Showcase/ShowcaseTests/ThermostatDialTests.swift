// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct ThermostatDialTests {
    private let size = CGSize(width: 200, height: 200)
    private let range = 10.0...30.0

    @Test func aTouchOnTheRingIsMeasuredClockwiseFromTwelve() throws {
        #expect(try #require(ThermostatDialLogic.angle(of: CGPoint(x: 100, y: 5), in: size)) == 0)
        #expect(try #require(ThermostatDialLogic.angle(of: CGPoint(x: 195, y: 100), in: size)) == 90)
        #expect(try #require(ThermostatDialLogic.angle(of: CGPoint(x: 5, y: 100), in: size)) == -90)
        #expect(try #require(ThermostatDialLogic.angle(of: CGPoint(x: 100, y: 195), in: size)) == 180)
    }

    @Test func aTouchOnTheCenterHasNoAngle() {
        #expect(ThermostatDialLogic.angle(of: CGPoint(x: 100, y: 100), in: size) == nil)
        #expect(ThermostatDialLogic.angle(of: CGPoint(x: 104, y: 103), in: size) == nil)
    }

    @Test func onlyTheRingAnswersATouchAndNotTheReadoutInside() {
        let area = ThermostatDialLogic.touchArea(in: size)

        #expect(area.contains(CGPoint(x: 100, y: 5)))
        #expect(area.contains(CGPoint(x: 30, y: 170)))
        #expect(area.contains(CGPoint(x: 170, y: 170)))
        #expect(!area.contains(CGPoint(x: 100, y: 60)))
        #expect(!area.contains(CGPoint(x: 100, y: 100)))
    }

    @Test func theGapBetweenTheButtonsAndTheCornersOutsideTheRingDoNotAnswerATouch() {
        let area = ThermostatDialLogic.touchArea(in: size)

        #expect(!area.contains(CGPoint(x: 99, y: 189)))
        #expect(!area.contains(CGPoint(x: 103, y: 188)))
        #expect(!area.contains(CGPoint(x: 80, y: 185)))
        #expect(!area.contains(CGPoint(x: 3, y: 3)))
        #expect(!area.contains(CGPoint(x: 197, y: 197)))
    }

    @Test func theArcRunsFromHalfPastSevenToHalfPastFour() {
        #expect(ThermostatDialLogic.value(atAngle: -135, in: range, step: 0.5, unit: .celsius) == 10)
        #expect(ThermostatDialLogic.value(atAngle: 0, in: range, step: 0.5, unit: .celsius) == 20)
        #expect(ThermostatDialLogic.value(atAngle: 135, in: range, step: 0.5, unit: .celsius) == 30)
    }

    @Test func anglesPastTheEndsClampWithoutWrapping() {
        #expect(ThermostatDialLogic.value(atAngle: 170, in: range, step: 0.5, unit: .celsius) == 30)
        #expect(ThermostatDialLogic.value(atAngle: 400, in: range, step: 0.5, unit: .celsius) == 30)
        #expect(ThermostatDialLogic.value(atAngle: -170, in: range, step: 0.5, unit: .celsius) == 10)
        #expect(ThermostatDialLogic.value(atAngle: -400, in: range, step: 0.5, unit: .celsius) == 10)
    }

    @Test func crossingTheGapAtTheBottomKeepsTurningInsteadOfJumpingToTheOtherEnd() {
        let past = ThermostatDialLogic.turned(170, from: 170, to: -170)

        #expect(past == 190)
        #expect(ThermostatDialLogic.value(atAngle: past, in: range, step: 0.5, unit: .celsius) == 30)
        #expect(ThermostatDialLogic.turned(-170, from: -170, to: 170) == -190)
    }

    @Test func valuesSnapToHalfDegreesOfTheUnitShown() {
        #expect(ThermostatDialLogic.snapped(21.3, in: range, step: 0.5, unit: .celsius) == 21.5)
        #expect(ThermostatDialLogic.snapped(21.2, in: range, step: 0.5, unit: .celsius) == 21)

        let fahrenheit = ThermostatDialLogic.snapped(21.3, in: range, step: 0.5, unit: .fahrenheit)

        #expect(abs(ThermostatDialLogic.shown(fahrenheit, in: .fahrenheit) - 70.5) < 0.0001)
    }

    @Test func snappingTwiceChangesNothingAndNeverLeavesTheRange() {
        let once = ThermostatDialLogic.snapped(22.4, in: range, step: 0.5, unit: .fahrenheit)

        #expect(abs(ThermostatDialLogic.snapped(once, in: range, step: 0.5, unit: .fahrenheit) - once) < 0.0001)
        #expect(ThermostatDialLogic.snapped(29.9, in: 10...29.9, step: 0.5, unit: .celsius) == 29.9)
        #expect(ThermostatDialLogic.snapped(.nan, in: range, step: 0.5, unit: .celsius) == 10)
    }

    @Test func aStepGoesToTheNextDetentAndStopsAtTheEnds() {
        #expect(ThermostatDialLogic.stepped(21.3, by: 1, in: range, step: 0.5, unit: .celsius) == 21.5)
        #expect(ThermostatDialLogic.stepped(21.5, by: 1, in: range, step: 0.5, unit: .celsius) == 22)
        #expect(ThermostatDialLogic.stepped(21.3, by: -1, in: range, step: 0.5, unit: .celsius) == 21)
        #expect(ThermostatDialLogic.stepped(30, by: 1, in: range, step: 0.5, unit: .celsius) == 30)
        #expect(ThermostatDialLogic.stepped(10, by: -1, in: range, step: 0.5, unit: .celsius) == 10)
    }

    @Test func aStepUpAndOneDownComeBackInFahrenheit() {
        let start = ThermostatDialLogic.snapped(21, in: range, step: 0.5, unit: .fahrenheit)
        let up = ThermostatDialLogic.stepped(start, by: 1, in: range, step: 0.5, unit: .fahrenheit)

        #expect(abs(ThermostatDialLogic.shown(up, in: .fahrenheit) - ThermostatDialLogic.shown(start, in: .fahrenheit) - 0.5) < 0.0001)
        #expect(abs(ThermostatDialLogic.stepped(up, by: -1, in: range, step: 0.5, unit: .fahrenheit) - start) < 0.0001)
    }

    @Test func theAngleForAValueStaysOnTheArc() {
        #expect(ThermostatDialLogic.angle(for: 10, in: range) == -135)
        #expect(ThermostatDialLogic.angle(for: 20, in: range) == 0)
        #expect(ThermostatDialLogic.angle(for: 30, in: range) == 135)
        #expect(ThermostatDialLogic.angle(for: 99, in: range) == 135)
        #expect(ThermostatDialLogic.angle(for: .nan, in: range) == -135)
    }

    @Test func theModeHeatsOrCoolsOnlyPastHalfADegree() {
        #expect(ThermostatDialLogic.mode(target: 22, current: 20.5) == .heating)
        #expect(ThermostatDialLogic.mode(target: 19, current: 20.5) == .cooling)
        #expect(ThermostatDialLogic.mode(target: 21, current: 20.6) == .idle)
        #expect(ThermostatDialLogic.mode(target: 20, current: 20.5) == .idle)
    }

    @Test func theUnitFollowsTheLocale() {
        #expect(ThermostatDialLogic.unit(for: Locale(identifier: "en_US")).symbol == UnitTemperature.fahrenheit.symbol)
        #expect(ThermostatDialLogic.unit(for: Locale(identifier: "es_ES")).symbol == UnitTemperature.celsius.symbol)
    }

    @Test func theDigitsShowTheUnitOfTheLocaleWithoutItsLetter() {
        let spanish = ThermostatDialLogic.digits(21.5, unit: .celsius, locale: Locale(identifier: "es_ES"))
        let whole = ThermostatDialLogic.digits(21, unit: .celsius, locale: Locale(identifier: "es_ES"))
        let american = ThermostatDialLogic.digits(21.5, unit: .fahrenheit, locale: Locale(identifier: "en_US"))

        #expect(spanish.hasPrefix("21,5") && spanish.hasSuffix("°") && !spanish.contains("C"))
        #expect(whole.hasPrefix("21") && !whole.contains(","))
        #expect(american.hasPrefix("70.7") && american.hasSuffix("°") && !american.contains("F"))
    }
}
