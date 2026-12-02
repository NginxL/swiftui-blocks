// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct StreakCalendarTests {
    private func calendar(firstWeekday: Int = 1, timeZone: TimeZone = .gmt) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = Locale(identifier: "en_US")
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, in calendar: Calendar) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    private func days(_ year: Int, _ month: Int, _ days: [Int], in calendar: Calendar) throws -> Set<Date> {
        Set(try days.map { try date(year, month, $0, in: calendar) })
    }

    // MARK: - Grid

    @Test(arguments: [(1, 0, 5), (2, 6, 6)] as [(Int, Int, Int)])
    func theFirstDayLandsOnItsWeekday(firstWeekday: Int, leadingBlanks: Int, rows: Int) throws {
        let calendar = calendar(firstWeekday: firstWeekday)

        let weeks = StreakCalendarLogic.weeks(inMonthContaining: try date(2026, 11, 15, in: calendar), calendar: calendar)

        #expect(weeks.count == rows)
        #expect(weeks.allSatisfy { $0.count == StreakCalendarLogic.daysPerWeek })
        #expect(weeks[0].prefix(leadingBlanks).allSatisfy { $0 == nil })
        #expect(calendar.component(.day, from: try #require(weeks[0][leadingBlanks])) == 1)
        #expect(weeks.joined().compactMap(\.self).count == 30)
    }

    @Test func aFebruaryStartingOnTheFirstWeekdayFillsFourRows() throws {
        let calendar = calendar()

        let weeks = StreakCalendarLogic.weeks(inMonthContaining: try date(2026, 2, 10, in: calendar), calendar: calendar)

        #expect(weeks.count == 4)
        #expect(weeks.joined().allSatisfy { $0 != nil })
    }

    @Test func weekdaysStartOnTheFirstWeekday() {
        let symbols = StreakCalendarLogic.weekdaySymbols(calendar: calendar(firstWeekday: 2))

        #expect(symbols == ["M", "T", "W", "T", "F", "S", "S"])
    }

    // MARK: - Runs

    @Test func aRunStopsAtTheEndOfTheRowAndContinuesOnTheNext() throws {
        let calendar = calendar()
        let weeks = StreakCalendarLogic.weeks(inMonthContaining: try date(2026, 11, 1, in: calendar), calendar: calendar)
        let completed = try days(2026, 11, [3, 6, 7, 8, 9], in: calendar)

        #expect(StreakCalendarLogic.runs(in: weeks[0], completed: completed, calendar: calendar) == [
            StreakCalendarRun(start: 2, length: 1),
            StreakCalendarRun(start: 5, length: 2),
        ])
        #expect(StreakCalendarLogic.runs(in: weeks[1], completed: completed, calendar: calendar) == [
            StreakCalendarRun(start: 0, length: 2),
        ])
    }

    @Test func runColumnsCountTheLeadingBlanks() throws {
        let calendar = calendar(firstWeekday: 2)
        let weeks = StreakCalendarLogic.weeks(inMonthContaining: try date(2026, 11, 1, in: calendar), calendar: calendar)
        let completed = try days(2026, 11, [1, 2, 3], in: calendar)

        #expect(StreakCalendarLogic.runs(in: weeks[0], completed: completed, calendar: calendar) == [
            StreakCalendarRun(start: 6, length: 1),
        ])
        #expect(StreakCalendarLogic.runs(in: weeks[1], completed: completed, calendar: calendar) == [
            StreakCalendarRun(start: 0, length: 2),
        ])
    }

    @Test func aRunFromThePreviousMonthStartsAtTheFirstDay() throws {
        let calendar = calendar(firstWeekday: 2)
        let weeks = StreakCalendarLogic.weeks(inMonthContaining: try date(2026, 12, 1, in: calendar), calendar: calendar)
        let completed = try days(2026, 11, [29, 30], in: calendar).union(try days(2026, 12, [1, 2], in: calendar))

        #expect(StreakCalendarLogic.runs(in: weeks[0], completed: completed, calendar: calendar) == [
            StreakCalendarRun(start: 1, length: 2),
        ])
    }

    @Test func aDayCompletedAtAnyHourJoinsTheRun() throws {
        let calendar = calendar()
        let weeks = StreakCalendarLogic.weeks(inMonthContaining: try date(2026, 11, 1, in: calendar), calendar: calendar)
        let completed: Set<Date> = [try date(2026, 11, 2, hour: 15, in: calendar), try date(2026, 11, 3, hour: 7, in: calendar)]

        #expect(StreakCalendarLogic.runs(in: weeks[0], completed: completed, calendar: calendar) == [
            StreakCalendarRun(start: 1, length: 2),
        ])
    }

    // MARK: - Streaks

    @Test(arguments: [
        ([25, 26, 27], 3),
        ([24, 25, 26], 3),
        ([24, 25], 0),
        ([], 0),
    ] as [([Int], Int)])
    func theCurrentStreakEndsTodayOrYesterday(completedDays: [Int], expected: Int) throws {
        let calendar = calendar()
        let today = try date(2026, 11, 27, hour: 10, in: calendar)

        let streak = StreakCalendarLogic.currentStreak(completed: try days(2026, 11, completedDays, in: calendar), today: today, calendar: calendar)

        #expect(streak == expected)
    }

    @Test func theCurrentStreakCrossesTheNewYear() throws {
        let calendar = calendar()
        let completed = try days(2026, 12, [30, 31], in: calendar).union(try days(2027, 1, [1, 2], in: calendar))

        let streak = StreakCalendarLogic.currentStreak(completed: completed, today: try date(2027, 1, 2, hour: 20, in: calendar), calendar: calendar)

        #expect(streak == 4)
    }

    @Test func theLongestStreakCrossesAMonthAndCanBeOlderThanTheCurrentOne() throws {
        let calendar = calendar()
        let completed = try days(2026, 10, [30, 31], in: calendar).union(try days(2026, 11, [1, 2, 25, 26, 27], in: calendar))
        let today = try date(2026, 11, 27, in: calendar)

        #expect(StreakCalendarLogic.longestStreak(completed: completed, today: today, calendar: calendar) == 4)
        #expect(StreakCalendarLogic.currentStreak(completed: completed, today: today, calendar: calendar) == 3)
    }

    @Test func daysAfterTodayDoNotCount() throws {
        let calendar = calendar()
        let completed = try days(2026, 11, [27, 28, 29, 30], in: calendar)
        let today = try date(2026, 11, 27, in: calendar)

        #expect(StreakCalendarLogic.currentStreak(completed: completed, today: today, calendar: calendar) == 1)
        #expect(StreakCalendarLogic.longestStreak(completed: completed, today: today, calendar: calendar) == 1)
    }

    @Test func aStreakSurvivesTheChangeToSummerTime() throws {
        let calendar = calendar(timeZone: try #require(TimeZone(identifier: "Europe/Madrid")))
        let completed: Set<Date> = Set(try [28, 29, 30].map { try date(2026, 3, $0, hour: 12, in: calendar) })
        let today = try date(2026, 3, 30, hour: 23, in: calendar)

        #expect(StreakCalendarLogic.currentStreak(completed: completed, today: today, calendar: calendar) == 3)
        #expect(StreakCalendarLogic.longestStreak(completed: completed, today: today, calendar: calendar) == 3)
    }

    // MARK: - Toggling

    @Test func togglingAddsTheStartOfTheDayAndRemovesAnyTimeOfThatDay() throws {
        let calendar = calendar()
        let afternoon = try date(2026, 11, 5, hour: 15, in: calendar)

        let added = StreakCalendarLogic.toggled([], day: afternoon, calendar: calendar)
        let removed = StreakCalendarLogic.toggled([afternoon], day: try date(2026, 11, 5, hour: 8, in: calendar), calendar: calendar)

        #expect(added == [try date(2026, 11, 5, in: calendar)])
        #expect(removed.isEmpty)
    }

    @Test func onlyTodayAndEarlierCanBeToggled() throws {
        let calendar = calendar()
        let today = try date(2026, 11, 27, hour: 23, in: calendar)

        #expect(StreakCalendarLogic.isFuture(try date(2026, 11, 27, in: calendar), today: today, calendar: calendar) == false)
        #expect(StreakCalendarLogic.isFuture(try date(2026, 11, 28, in: calendar), today: today, calendar: calendar))
    }

    // MARK: - Demo

    @Test(arguments: [
        ((2026, 12, 1), (2026, 11, 30)),
        ((2026, 12, 18), (2026, 11, 30)),
        ((2026, 12, 19), (2026, 12, 19)),
        ((2027, 1, 5), (2026, 12, 31)),
    ] as [((Int, Int, Int), (Int, Int, Int))])
    func theDemoAnchorsItsDaysWhereTheyAllFitInOneMonth(today: (Int, Int, Int), expected: (Int, Int, Int)) throws {
        let calendar = calendar()

        let anchor = StreakCalendarDemo.anchor(today: try date(today.0, today.1, today.2, hour: 9, in: calendar), calendar: calendar)

        #expect(anchor == (try date(expected.0, expected.1, expected.2, in: calendar)))
    }
}
