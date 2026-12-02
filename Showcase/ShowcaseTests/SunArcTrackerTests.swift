// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct SunArcTrackerTests {
    private let day = DateInterval(start: Date(timeIntervalSinceReferenceDate: 0), duration: 24 * 3600)
    private let rect = CGRect(x: 10, y: 20, width: 200, height: 100)

    private func hour(_ value: Double) -> Date {
        day.start.addingTimeInterval(value * 3600)
    }

    @Test func aTimeBecomesAFractionOfTheDay() {
        #expect(SunArcTrackerLogic.fraction(of: hour(0), in: day) == 0)
        #expect(SunArcTrackerLogic.fraction(of: hour(6), in: day) == 0.25)
        #expect(SunArcTrackerLogic.fraction(of: hour(12), in: day) == 0.5)
        #expect(SunArcTrackerLogic.fraction(of: hour(24), in: day) == 1)
    }

    @Test func aTimeOutsideTheDayStopsAtItsEdges() {
        #expect(SunArcTrackerLogic.fraction(of: hour(-3), in: day) == 0)
        #expect(SunArcTrackerLogic.fraction(of: hour(30), in: day) == 1)
        #expect(SunArcTrackerLogic.fraction(of: hour(5), in: DateInterval(start: day.start, duration: 0)) == 0)
    }

    @Test func aFractionTurnsBackIntoTheSameTime() {
        #expect(SunArcTrackerLogic.time(at: 0.75, in: day) == hour(18))
        #expect(SunArcTrackerLogic.time(at: .nan, in: day) == hour(0))
    }

    @Test func theEndOfTheArcStopsAtTheLastMinuteOfTheDay() {
        #expect(SunArcTrackerLogic.time(at: 1, in: day) == hour(24).addingTimeInterval(-60))
        #expect(SunArcTrackerLogic.time(at: 2, in: day) == hour(24).addingTimeInterval(-60))
        #expect(SunArcTrackerLogic.time(at: 1, in: DateInterval(start: day.start, duration: 30)) == day.start)
    }

    @Test func onlyAMostlySidewaysDragMovesTheSun() {
        #expect(SunArcTrackerLogic.isScrub(CGSize(width: 12, height: 3)))
        #expect(SunArcTrackerLogic.isScrub(CGSize(width: -12, height: -3)))
        #expect(!SunArcTrackerLogic.isScrub(CGSize(width: 3, height: -12)))
        #expect(!SunArcTrackerLogic.isScrub(CGSize(width: 8, height: 8)))
    }

    @Test func theSunSitsOnTheHorizonAtSunriseAndSunset() {
        #expect(SunArcTrackerLogic.height(at: 0.25, sunrise: 0.25, sunset: 0.75) == 0)
        #expect(abs(SunArcTrackerLogic.height(at: 0.75, sunrise: 0.25, sunset: 0.75)) < 1e-9)
    }

    @Test func theSunPeaksHalfwayBetweenSunriseAndSunset() {
        #expect(SunArcTrackerLogic.height(at: 0.5, sunrise: 0.3, sunset: 0.7) == 1)
        #expect(SunArcTrackerLogic.height(at: 0.4, sunrise: 0.3, sunset: 0.7) < 1)
        #expect(SunArcTrackerLogic.height(at: 0.4, sunrise: 0.3, sunset: 0.7) > 0)
    }

    @Test(arguments: [0.0, 0.1, 0.29, 0.71, 0.9, 1.0])
    func theSunIsBelowTheHorizonBeforeSunriseAndAfterSunset(fraction: Double) {
        #expect(SunArcTrackerLogic.height(at: fraction, sunrise: 0.3, sunset: 0.7) < 0)
    }

    @Test func theDeepestPointOfTheNightIsHalfwayFromSunsetToSunrise() {
        #expect(abs(SunArcTrackerLogic.height(at: 0.95, sunrise: 0.3, sunset: 0.6) + 1) < 1e-9)
    }

    @Test func theCurveMeetsItselfAcrossMidnight() {
        let start = SunArcTrackerLogic.height(at: 0, sunrise: 0.28, sunset: 0.8)
        let end = SunArcTrackerLogic.height(at: 1, sunrise: 0.28, sunset: 0.8)

        #expect(abs(start - end) < 1e-9)
    }

    @Test func aSunsetBeforeSunriseLeavesTheWholeDayBelowTheHorizon() {
        #expect(SunArcTrackerLogic.height(at: 0.5, sunrise: 0.7, sunset: 0.3) == -1)
        #expect(SunArcTrackerLogic.height(at: 0, sunrise: 0.7, sunset: 0.3) == 0)
        #expect(SunArcTrackerLogic.height(at: .nan, sunrise: 0.3, sunset: 0.7) == 0)
    }

    @Test func aPointOnTheHorizonSitsAtTheHorizonLine() {
        let point = SunArcTrackerLogic.point(at: 0.25, sunrise: 0.25, sunset: 0.75, in: rect)

        #expect(point.x == 60)
        #expect(point.y == SunArcTrackerLogic.horizonY(in: rect))
    }

    @Test func theTopOfTheArcTouchesTheTopOfTheRect() {
        let point = SunArcTrackerLogic.point(at: 0.5, sunrise: 0.25, sunset: 0.75, in: rect)

        #expect(point.x == 110)
        #expect(point.y == rect.minY)
    }

    @Test func theDeepestPointOfTheNightTouchesTheBottomOfTheRect() {
        let point = SunArcTrackerLogic.point(at: 0, sunrise: 0.25, sunset: 0.75, in: rect)

        #expect(point.x == rect.minX)
        #expect(abs(point.y - rect.maxY) < 1e-9)
    }

    @Test(arguments: [0.0, 0.2, 0.5, 0.83, 1.0])
    func aTouchAtAPointGivesBackItsFraction(fraction: Double) {
        let point = SunArcTrackerLogic.point(at: fraction, sunrise: 0.3, sunset: 0.7, in: rect)

        #expect(abs(SunArcTrackerLogic.fraction(atX: point.x, in: rect) - fraction) < 1e-9)
    }

    @Test func aTouchBeyondTheArcStopsAtItsEnds() {
        #expect(SunArcTrackerLogic.fraction(atX: -40, in: rect) == 0)
        #expect(SunArcTrackerLogic.fraction(atX: 500, in: rect) == 1)
        #expect(SunArcTrackerLogic.fraction(atX: 50, in: CGRect(x: 0, y: 0, width: 0, height: 10)) == 0)
    }

    @Test func theWholeDayIsLeftBeforeSunrise() {
        #expect(SunArcTrackerLogic.phase(of: hour(5), sunrise: hour(7), sunset: hour(19)) == .beforeSunrise)
        #expect(SunArcTrackerLogic.daylightLeft(at: hour(5), sunrise: hour(7), sunset: hour(19)) == 12 * 3600)
    }

    @Test func daylightRunsOutAtSunset() {
        #expect(SunArcTrackerLogic.phase(of: hour(7), sunrise: hour(7), sunset: hour(19)) == .daylight)
        #expect(SunArcTrackerLogic.daylightLeft(at: hour(15.5), sunrise: hour(7), sunset: hour(19)) == 3.5 * 3600)
        #expect(SunArcTrackerLogic.phase(of: hour(19), sunrise: hour(7), sunset: hour(19)) == .afterSunset)
    }

    @Test func noDaylightIsLeftAfterSunset() {
        #expect(SunArcTrackerLogic.phase(of: hour(22), sunrise: hour(7), sunset: hour(19)) == .afterSunset)
        #expect(SunArcTrackerLogic.daylightLeft(at: hour(22), sunrise: hour(7), sunset: hour(19)) == 0)
    }

    @Test func aSunsetBeforeSunriseHasNoDaylight() {
        #expect(SunArcTrackerLogic.phase(of: hour(12), sunrise: hour(19), sunset: hour(7)) != .daylight)
        #expect(SunArcTrackerLogic.phase(of: hour(20), sunrise: hour(19), sunset: hour(7)) != .daylight)
        #expect(SunArcTrackerLogic.daylightLeft(at: hour(3), sunrise: hour(19), sunset: hour(7)) == 0)
    }
}
