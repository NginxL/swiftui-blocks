// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct YearOverviewCalendarTests {
    private func calendar(firstWeekday: Int = 1) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        calendar.locale = Locale(identifier: "en_US")
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, in calendar: Calendar) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    // MARK: - Months

    @Test func aYearHasTwelveMonthsStartingOnTheirFirstDay() throws {
        let calendar = calendar()

        let months = YearOverviewCalendarLogic.months(inYearContaining: try date(2026, 7, 14, hour: 15, in: calendar), calendar: calendar)

        #expect(months.count == 12)
        #expect(months.first?.start == (try date(2026, 1, 1, in: calendar)))
        #expect(months.last?.start == (try date(2026, 12, 1, in: calendar)))
        #expect(months.map(\.dayCount) == [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31])
    }

    @Test(arguments: [
        (1, [4, 0, 0, 3, 5, 1, 3, 6, 2, 4, 0, 2]),
        (2, [3, 6, 6, 2, 4, 0, 2, 5, 1, 3, 6, 1]),
    ] as [(Int, [Int])])
    func leadingBlanksCountFromTheFirstWeekday(firstWeekday: Int, blanks: [Int]) throws {
        let calendar = calendar(firstWeekday: firstWeekday)

        let months = YearOverviewCalendarLogic.months(inYearContaining: try date(2026, 1, 1, in: calendar), calendar: calendar)

        #expect(months.map(\.leadingBlanks) == blanks)
    }

    @Test(arguments: [(2024, 29, 4), (2100, 28, 1), (2000, 29, 2), (2026, 28, 0)] as [(Int, Int, Int)])
    func februaryFollowsTheLeapYearRule(year: Int, days: Int, blanks: Int) throws {
        let calendar = calendar()

        let february = try #require(YearOverviewCalendarLogic.month(containing: try date(year, 2, 20, in: calendar), calendar: calendar))

        #expect(february.dayCount == days)
        #expect(february.leadingBlanks == blanks)
    }

    // MARK: - Cells

    @Test func cellsFillSixWeekRowsAroundTheDays() throws {
        let calendar = calendar()
        let august = try #require(YearOverviewCalendarLogic.month(containing: try date(2026, 8, 1, in: calendar), calendar: calendar))

        let weeks = YearOverviewCalendarLogic.weeks(of: august)

        #expect(weeks.count == YearOverviewCalendarLogic.weekRows)
        #expect(weeks.allSatisfy { $0.count == YearOverviewCalendarLogic.daysPerWeek })
        #expect(weeks[0] == [nil, nil, nil, nil, nil, nil, 1])
        #expect(weeks[5] == [30, 31, nil, nil, nil, nil, nil])
        #expect(weeks.joined().compactMap(\.self) == Array(1...31))
    }

    @Test func aFebruaryThatStartsTheWeekLeavesTwoEmptyRows() throws {
        let calendar = calendar()
        let february = try #require(YearOverviewCalendarLogic.month(containing: try date(2026, 2, 1, in: calendar), calendar: calendar))

        let weeks = YearOverviewCalendarLogic.weeks(of: february)

        #expect(weeks[0] == Array(1...7))
        #expect(weeks[4].allSatisfy { $0 == nil })
        #expect(weeks[5].allSatisfy { $0 == nil })
    }

    @Test func weekdaysStartOnTheFirstWeekday() {
        #expect(YearOverviewCalendarLogic.weekdaySymbols(calendar: calendar(firstWeekday: 2)) == ["M", "T", "W", "T", "F", "S", "S"])
        #expect(YearOverviewCalendarLogic.weekdaySymbols(calendar: calendar()) == ["S", "M", "T", "W", "T", "F", "S"])
    }

    // MARK: - Marks

    @Test func markedDaysKeepOnlyTheMonthAndCountADayOnce() throws {
        let calendar = calendar()
        let march = try #require(YearOverviewCalendarLogic.month(containing: try date(2026, 3, 10, in: calendar), calendar: calendar))
        let marked: Set<Date> = [
            try date(2026, 3, 4, hour: 8, in: calendar),
            try date(2026, 3, 4, hour: 21, in: calendar),
            try date(2026, 3, 31, hour: 23, in: calendar),
            try date(2026, 4, 1, in: calendar),
            try date(2025, 3, 9, in: calendar),
        ]

        #expect(YearOverviewCalendarLogic.markedDays(in: march, marked: marked, calendar: calendar) == [4, 31])
    }

    @Test func todayIsFoundOnlyInItsOwnMonth() throws {
        let calendar = calendar()
        let now = try date(2026, 11, 28, hour: 17, in: calendar)
        let november = try #require(YearOverviewCalendarLogic.month(containing: now, calendar: calendar))
        let lastNovember = try #require(YearOverviewCalendarLogic.month(containing: try date(2025, 11, 2, in: calendar), calendar: calendar))

        #expect(YearOverviewCalendarLogic.today(in: november, now: now, calendar: calendar) == 28)
        #expect(YearOverviewCalendarLogic.today(in: lastNovember, now: now, calendar: calendar) == nil)
    }

    // MARK: - Years

    @Test func movingTheYearKeepsTheMonthsInStep() throws {
        let calendar = calendar()
        let leapDay = try date(2024, 2, 29, in: calendar)

        let next = YearOverviewCalendarLogic.year(leapDay, movedBy: 1, calendar: calendar)
        let previous = YearOverviewCalendarLogic.year(leapDay, movedBy: -1, calendar: calendar)

        #expect(calendar.component(.year, from: next) == 2025)
        #expect(calendar.component(.year, from: previous) == 2023)
        #expect(YearOverviewCalendarLogic.months(inYearContaining: next, calendar: calendar)[1].dayCount == 28)
    }
}
