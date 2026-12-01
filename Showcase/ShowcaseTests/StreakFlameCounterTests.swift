// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct StreakFlameCounterTests {
    private func calendar(timeZone: TimeZone = .gmt) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    private func date(_ day: Int, hour: Int = 12, minute: Int = 0, in calendar: Calendar) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute)))
    }

    // MARK: - State

    @Test func noCompletedDayIsLost() throws {
        let calendar = calendar()

        let state = StreakFlameCounterLogic.state(lastCompleted: nil, today: try date(20, in: calendar), calendar: calendar)

        #expect(state == .lost)
    }

    @Test(arguments: [(20, StreakFlameCounterState.active), (19, .atRisk), (18, .lost), (2, .lost)])
    func theStateFollowsTheDaysSinceTheLastCompletedOne(lastDay: Int, expected: StreakFlameCounterState) throws {
        let calendar = calendar()

        let state = StreakFlameCounterLogic.state(lastCompleted: try date(lastDay, in: calendar), today: try date(20, in: calendar), calendar: calendar)

        #expect(state == expected)
    }

    @Test func lateYesterdayIsAtRiskEarlyToday() throws {
        let calendar = calendar()

        let state = StreakFlameCounterLogic.state(
            lastCompleted: try date(19, hour: 23, minute: 59, in: calendar),
            today: try date(20, hour: 0, minute: 1, in: calendar),
            calendar: calendar
        )

        #expect(state == .atRisk)
    }

    @Test func aCompletedDayAfterTodayCountsAsActive() throws {
        let calendar = calendar()

        let state = StreakFlameCounterLogic.state(lastCompleted: try date(22, in: calendar), today: try date(20, in: calendar), calendar: calendar)

        #expect(state == .active)
    }

    @Test func daysAreCountedInTheCalendarsTimeZone() throws {
        let tokyo = calendar(timeZone: try #require(TimeZone(identifier: "Asia/Tokyo")))
        let lastCompleted = try date(19, hour: 16, in: calendar())
        let today = try date(20, hour: 10, in: calendar())

        let inTokyo = StreakFlameCounterLogic.state(lastCompleted: lastCompleted, today: today, calendar: tokyo)
        let inGreenwich = StreakFlameCounterLogic.state(lastCompleted: lastCompleted, today: today, calendar: calendar())

        #expect(inTokyo == .active)
        #expect(inGreenwich == .atRisk)
    }

    // MARK: - Week

    @Test func theWeekEndsTodayWithTheOldestDayFirst() throws {
        let calendar = calendar()

        let oldest = try date(14, hour: 0, in: calendar)
        let today = try date(20, hour: 0, in: calendar)

        let week = StreakFlameCounterLogic.week(completed: [], today: try date(20, hour: 18, in: calendar), calendar: calendar)

        #expect(week.count == StreakFlameCounterLogic.daysPerWeek)
        #expect(week.first?.date == oldest)
        #expect(week.last?.date == today)
    }

    @Test func pastDaysAreDoneOrMissedAndTodayStaysOpen() throws {
        let calendar = calendar()
        let completed: Set<Date> = [try date(15, hour: 7, in: calendar), try date(18, hour: 23, in: calendar), try date(19, hour: 0, in: calendar)]

        let week = StreakFlameCounterLogic.week(completed: completed, today: try date(20, in: calendar), calendar: calendar)

        #expect(week.map(\.mark) == [.missed, .done, .missed, .missed, .done, .done, .open])
    }

    @Test func todayIsDoneOnceCompleted() throws {
        let calendar = calendar()

        let week = StreakFlameCounterLogic.week(completed: [try date(20, hour: 6, in: calendar)], today: try date(20, hour: 21, in: calendar), calendar: calendar)

        #expect(week.last?.mark == .done)
    }

    // MARK: - Count

    @Test func theCountRunsBackFromTodayOrFromYesterdayWhileTodayIsOpen() throws {
        let calendar = calendar()
        let completed: Set<Date> = Set(try [12, 13, 15, 16, 17, 18, 19].map { try date($0, hour: 9, in: calendar) })

        let open = StreakFlameCounterLogic.count(completed: completed, today: try date(20, in: calendar), calendar: calendar)
        let done = StreakFlameCounterLogic.count(completed: completed.union([try date(20, in: calendar)]), today: try date(20, in: calendar), calendar: calendar)

        #expect(open == 5)
        #expect(done == 6)
    }

    @Test func aMissedYesterdayResetsTheCount() throws {
        let calendar = calendar()
        let completed: Set<Date> = [try date(17, in: calendar), try date(18, in: calendar)]

        let count = StreakFlameCounterLogic.count(completed: completed, today: try date(20, in: calendar), calendar: calendar)

        #expect(count == 0)
    }
}
