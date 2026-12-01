// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct AnalogClockTimePickerTests {
    private typealias Logic = AnalogClockTimePickerLogic

    // MARK: - Angles

    @Test func anAngleIsMeasuredClockwiseFromTwelve() {
        #expect(Logic.angle(x: 0, y: -10) == 0)
        #expect(Logic.angle(x: 10, y: 0) == 90)
        #expect(Logic.angle(x: 0, y: 10) == 180)
        #expect(Logic.angle(x: -10, y: 0) == 270)
    }

    @Test func theRingHourIsTheNearestNumberWithTwelveAtTheTop() {
        #expect(Logic.ringHour(at: 0) == 12)
        #expect(Logic.ringHour(at: 90) == 3)
        #expect(Logic.ringHour(at: 180) == 6)
        #expect(Logic.ringHour(at: 270) == 9)
        #expect(Logic.ringHour(at: 44) == 1)
        #expect(Logic.ringHour(at: 46) == 2)
        #expect(Logic.ringHour(at: 359) == 12)
    }

    @Test func theMinuteSnapsToTheNearestStepAndNeverReachesSixty() {
        #expect(Logic.minute(at: 0, step: 5) == 0)
        #expect(Logic.minute(at: 90, step: 5) == 15)
        #expect(Logic.minute(at: 104, step: 5) == 15)
        #expect(Logic.minute(at: 106, step: 5) == 20)
        #expect(Logic.minute(at: 358, step: 5) == 0)
        #expect(Logic.minute(at: 222, step: 1) == 37)
    }

    @Test func aStepOutsideAnHourIsKeptBetweenOneAndSixty() {
        #expect(Logic.minute(at: 222, step: 0) == 37)
        #expect(Logic.minute(at: 200, step: 90) == 0)
    }

    @Test func aStepThatDoesNotDivideTheHourSnapsToZeroNearTwelve() {
        #expect(Logic.minute(at: 359, step: 40) == 0)
        #expect(Logic.minute(at: 290, step: 40) == 40)
        #expect(Logic.minute(at: 357, step: 7) == 0)
        #expect(Logic.minute(at: 345, step: 7) == 56)
    }

    @Test func theHandPointsAtTheHourOnTheRing() {
        #expect(Logic.handAngle(hour: 0) == 0)
        #expect(Logic.handAngle(hour: 3) == 90)
        #expect(Logic.handAngle(hour: 12) == 0)
        #expect(Logic.handAngle(hour: 21) == 270)
    }

    @Test func theHandPointsAtAnyMinuteEvenOffTheSteps() {
        #expect(Logic.handAngle(minute: 0) == 0)
        #expect(Logic.handAngle(minute: 15) == 90)
        #expect(Logic.handAngle(minute: 37) == 222)
    }

    @Test func theHandTurnsTheShortWayRound() {
        #expect(Logic.turn(from: 330, to: 0) == 360)
        #expect(Logic.turn(from: 30, to: 330) == -30)
        #expect(Logic.turn(from: 720, to: 90) == 810)
        #expect(Logic.turn(from: 90, to: 180) == 180)
    }

    // MARK: - Twenty-four hours

    @Test func theInnerRingIsTakenByDistanceFromTheCenter() {
        #expect(Logic.isInnerRing(distance: 50, radius: 140))
        #expect(!Logic.isInnerRing(distance: 115, radius: 140))
        #expect(Logic.isInnerRing(distance: 90, radius: 140))
        #expect(!Logic.isInnerRing(distance: 95, radius: 140))
        #expect(!Logic.isInnerRing(distance: 50, radius: 0))
    }

    @Test func theInnerRingHoldsThirteenToMidnight() {
        #expect(Logic.hour(ringHour: 1, isInner: true) == 13)
        #expect(Logic.hour(ringHour: 11, isInner: true) == 23)
        #expect(Logic.hour(ringHour: 12, isInner: true) == 0)
        #expect(Logic.hour(ringHour: 12, isInner: false) == 12)
        #expect(Logic.hour(ringHour: 5, isInner: false) == 5)
    }

    @Test func midnightAndTheAfternoonSitOnTheInnerRing() {
        #expect(Logic.isOnInnerRing(hour: 0))
        #expect(Logic.isOnInnerRing(hour: 13))
        #expect(Logic.isOnInnerRing(hour: 23))
        #expect(!Logic.isOnInnerRing(hour: 12))
        #expect(!Logic.isOnInnerRing(hour: 1))
    }

    @Test func onlyTheTwentyFourHourCyclesDrawTheInnerRing() {
        #expect(Logic.uses24Hours(.zeroToTwentyThree))
        #expect(Logic.uses24Hours(.oneToTwentyFour))
        #expect(!Logic.uses24Hours(.oneToTwelve))
        #expect(!Logic.uses24Hours(.zeroToEleven))
    }

    // MARK: - AM and PM

    @Test func twelveAMIsMidnightAndTwelvePMIsNoon() {
        #expect(Logic.hour(twelveHour: 12, period: .am) == 0)
        #expect(Logic.hour(twelveHour: 12, period: .pm) == 12)
        #expect(Logic.hour(twelveHour: 7, period: .am) == 7)
        #expect(Logic.hour(twelveHour: 7, period: .pm) == 19)
    }

    @Test func aDayHourReadsBackOnATwelveHourClock() {
        #expect(Logic.twelveHour(of: 0) == 12)
        #expect(Logic.twelveHour(of: 12) == 12)
        #expect(Logic.twelveHour(of: 19) == 7)
        #expect(Logic.period(of: 0) == .am)
        #expect(Logic.period(of: 11) == .am)
        #expect(Logic.period(of: 12) == .pm)
        #expect(Logic.period(of: 23) == .pm)
    }

    @Test func switchingThePeriodKeepsTheHourOnTheFace() {
        #expect(Logic.hour(7, in: .pm) == 19)
        #expect(Logic.hour(19, in: .am) == 7)
        #expect(Logic.hour(0, in: .pm) == 12)
        #expect(Logic.hour(12, in: .pm) == 12)
    }

    // MARK: - VoiceOver

    @Test func theHourWrapsAroundTheDay() {
        #expect(Logic.adjustedHour(23, forward: true) == 0)
        #expect(Logic.adjustedHour(0, forward: false) == 23)
        #expect(Logic.adjustedHour(7, forward: true) == 8)
    }

    @Test func theMinuteMovesToTheNextStepAndWraps() {
        #expect(Logic.adjustedMinute(30, step: 5, forward: true) == 35)
        #expect(Logic.adjustedMinute(55, step: 5, forward: true) == 0)
        #expect(Logic.adjustedMinute(0, step: 5, forward: false) == 55)
        #expect(Logic.adjustedMinute(37, step: 5, forward: true) == 40)
        #expect(Logic.adjustedMinute(37, step: 5, forward: false) == 35)
    }

    @Test func theMinuteWrapsToAMultipleOfAStepThatDoesNotDivideTheHour() {
        #expect(Logic.adjustedMinute(56, step: 7, forward: true) == 0)
        #expect(Logic.adjustedMinute(0, step: 7, forward: false) == 56)
        #expect(Logic.adjustedMinute(40, step: 40, forward: true) == 0)
        #expect(Logic.adjustedMinute(0, step: 40, forward: false) == 40)
    }

    @Test func thePeriodTitlesAreLocalizableTexts() {
        #expect(AnalogClockTimePickerPeriod.am.title.key == "AM")
        #expect(AnalogClockTimePickerPeriod.pm.title.key == "PM")
    }
}
