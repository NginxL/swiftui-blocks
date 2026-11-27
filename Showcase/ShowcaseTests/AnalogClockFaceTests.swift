// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct AnalogClockFaceTests {
    private func date(_ hour: Int, _ minute: Int, _ second: Int, in timeZone: TimeZone = .gmt) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 14, hour: hour, minute: minute, second: second)))
    }

    private func isClose(_ angles: AnalogClockFaceAngles, hour: Double, minute: Double, second: Double) -> Bool {
        abs(angles.hour - hour) < 0.0001 && abs(angles.minute - minute) < 0.0001 && abs(angles.second - second) < 0.0001
    }

    @Test func atMidnightEveryHandPointsAtTwelve() throws {
        let angles = AnalogClockFaceLogic.angles(at: try date(0, 0, 0), in: .gmt, sweeping: true)

        #expect(isClose(angles, hour: 0, minute: 0, second: 0))
    }

    @Test func atNoonTheHandsAreBackAtTwelve() throws {
        let angles = AnalogClockFaceLogic.angles(at: try date(12, 0, 0), in: .gmt, sweeping: true)

        #expect(isClose(angles, hour: 0, minute: 0, second: 0))
    }

    @Test func atThreeInTheAfternoonTheHourHandPointsAtThree() throws {
        let angles = AnalogClockFaceLogic.angles(at: try date(15, 0, 0), in: .gmt, sweeping: true)

        #expect(isClose(angles, hour: 90, minute: 0, second: 0))
    }

    @Test(arguments: [(0, 15.0), (6, 195.0), (9, 285.0)])
    func atHalfPastTheHourHandSitsBetweenTwoNumerals(hour: Int, expected: Double) throws {
        let angles = AnalogClockFaceLogic.angles(at: try date(hour, 30, 0), in: .gmt, sweeping: true)

        #expect(isClose(angles, hour: expected, minute: 180, second: 0))
    }

    @Test func theMinuteHandMovesWithTheSeconds() throws {
        let angles = AnalogClockFaceLogic.angles(at: try date(10, 9, 30), in: .gmt, sweeping: true)

        #expect(isClose(angles, hour: 304.75, minute: 57, second: 180))
    }

    @Test func aSweepingSecondHandFollowsTheFractionOfTheSecond() throws {
        let moment = try date(8, 0, 10).addingTimeInterval(0.5)

        let angles = AnalogClockFaceLogic.angles(at: moment, in: .gmt, sweeping: true)

        #expect(abs(angles.second - 63) < 0.0001)
    }

    @Test func aTickingSecondHandWaitsForTheWholeSecond() throws {
        let moment = try date(8, 0, 59).addingTimeInterval(0.9)

        let angles = AnalogClockFaceLogic.angles(at: moment, in: .gmt, sweeping: false)

        #expect(isClose(angles, hour: 240 + 59.0 / 120, minute: 59 * 0.1, second: 354))
    }

    @Test func theSameMomentReadsInEachTimeZone() throws {
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let newYork = try #require(TimeZone(identifier: "America/New_York"))
        let moment = try date(23, 0, 0)

        let inTokyo = AnalogClockFaceLogic.angles(at: moment, in: tokyo, sweeping: true)
        let inNewYork = AnalogClockFaceLogic.angles(at: moment, in: newYork, sweeping: true)

        #expect(isClose(inTokyo, hour: 240, minute: 0, second: 0))
        #expect(isClose(inNewYork, hour: 210, minute: 0, second: 0))
    }

    @Test func aMomentBeforeNineteenSeventyStillPointsForward() throws {
        let moment = try date(1, 30, 0).addingTimeInterval(-60 * 60 * 24 * 365 * 70)

        let angles = AnalogClockFaceLogic.angles(at: moment, in: .gmt, sweeping: true)

        #expect(angles.hour >= 0 && angles.minute >= 0 && angles.second >= 0)
        #expect(abs(angles.minute - 180) < 0.0001)
    }
}
