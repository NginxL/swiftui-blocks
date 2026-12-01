// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct WeekScheduleGridTests {
    private typealias Logic = WeekScheduleGridLogic
    private typealias Placement = WeekScheduleGridLogic.Placement
    private typealias Segment = WeekScheduleGridLogic.Segment

    private func calendar(firstWeekday: Int = 2, timeZone: String = "UTC") throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: timeZone))
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    private func date(_ calendar: Calendar, _ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 11) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute)))
    }

    // MARK: - Week

    @Test func theWeekStartsOnTheFirstWeekdayOfTheCalendar() throws {
        let monday = try calendar(firstWeekday: 2)
        let sunday = try calendar(firstWeekday: 1)

        let mondayWeek = Logic.days(ofWeekContaining: try date(monday, 26, 15), calendar: monday)
        let sundayWeek = Logic.days(ofWeekContaining: try date(sunday, 26, 15), calendar: sunday)

        #expect(mondayWeek.count == 7)
        #expect(mondayWeek.first == (try date(monday, 23, 0)))
        #expect(mondayWeek.last == (try date(monday, 29, 0)))
        #expect(sundayWeek.first == (try date(sunday, 22, 0)))
    }

    // MARK: - Columns

    @Test func eventsThatDoNotOverlapTakeTheWholeDay() {
        let placements = Logic.placements(for: [540..<570, 600..<660])

        #expect(placements == [Placement(column: 0, columns: 1), Placement(column: 0, columns: 1)])
    }

    @Test func anEventThatStartsWhenAnotherEndsStartsANewCluster() {
        let placements = Logic.placements(for: [540..<600, 600..<660])

        #expect(placements == [Placement(column: 0, columns: 1), Placement(column: 0, columns: 1)])
    }

    @Test func overlappingEventsShareTheDayInAsFewColumnsAsNeeded() {
        let placements = Logic.placements(for: [780..<960, 840..<900, 900..<930])

        #expect(placements == [Placement(column: 0, columns: 2), Placement(column: 1, columns: 2), Placement(column: 1, columns: 2)])
    }

    @Test func eachClusterCountsItsOwnColumns() {
        let placements = Logic.placements(for: [600..<720, 630..<700, 660..<690, 840..<900])

        #expect(placements.map(\.columns) == [3, 3, 3, 1])
        #expect(placements.map(\.column) == [0, 1, 2, 0])
    }

    @Test func theLongerEventTakesTheLeadingColumnWhenTwoStartTogether() {
        let placements = Logic.placements(for: [540..<570, 540..<660])

        #expect(placements == [Placement(column: 1, columns: 2), Placement(column: 0, columns: 2)])
    }

    @Test func noEventsGiveNoPlacements() {
        #expect(Logic.placements(for: []).isEmpty)
    }

    // MARK: - Days

    @Test func anEventThatCrossesMidnightIsClippedToEachDay() throws {
        let calendar = try calendar()
        let days = Logic.days(ofWeekContaining: try date(calendar, 26, 12), calendar: calendar)

        let segments = Logic.segments(of: [try date(calendar, 26, 22)...(try date(calendar, 27, 1, 30))], days: days, calendar: calendar)

        #expect(segments == [Segment(event: 0, day: 3, start: 1320, end: 1440), Segment(event: 0, day: 4, start: 0, end: 90)])
    }

    @Test func anEventThatEndsAtMidnightLeavesTheNextDayEmpty() throws {
        let calendar = try calendar()
        let days = Logic.days(ofWeekContaining: try date(calendar, 26, 12), calendar: calendar)

        let segments = Logic.segments(of: [try date(calendar, 26, 23)...(try date(calendar, 27, 0))], days: days, calendar: calendar)

        #expect(segments == [Segment(event: 0, day: 3, start: 1380, end: 1440)])
    }

    @Test func aDayInsideAnEventIsFilledWhole() throws {
        let calendar = try calendar()
        let days = Logic.days(ofWeekContaining: try date(calendar, 26, 12), calendar: calendar)

        let segments = Logic.segments(of: [try date(calendar, 24, 18)...(try date(calendar, 26, 9))], days: days, calendar: calendar)

        #expect(segments.map(\.day) == [1, 2, 3])
        #expect(segments[1] == Segment(event: 0, day: 2, start: 0, end: 1440))
    }

    @Test func eventsOutsideTheWeekAreLeftOut() throws {
        let calendar = try calendar()
        let days = Logic.days(ofWeekContaining: try date(calendar, 26, 12), calendar: calendar)

        let segments = Logic.segments(of: [try date(calendar, 22, 9)...(try date(calendar, 22, 10)), try date(calendar, 29, 23)...(try date(calendar, 30, 2))], days: days, calendar: calendar)

        #expect(segments == [Segment(event: 1, day: 6, start: 1380, end: 1440)])
    }

    @Test func anEventWithNoLengthStaysOnItsDay() throws {
        let calendar = try calendar()
        let days = Logic.days(ofWeekContaining: try date(calendar, 26, 12), calendar: calendar)
        let start = try date(calendar, 27, 0)

        let segments = Logic.segments(of: [start...start], days: days, calendar: calendar)

        #expect(segments == [Segment(event: 0, day: 4, start: 0, end: 0)])
    }

    @Test func aTimeIsPlacedByTheClockOnADaylightSavingDay() throws {
        let calendar = try calendar(timeZone: "Europe/Madrid")
        let days = Logic.days(ofWeekContaining: try date(calendar, 25, 12, month: 10), calendar: calendar)

        let segments = Logic.segments(of: [try date(calendar, 25, 9, month: 10)...(try date(calendar, 25, 10, month: 10))], days: days, calendar: calendar)

        #expect(segments == [Segment(event: 0, day: 6, start: 540, end: 600)])
    }

    // MARK: - Blocks

    @Test func blocksComeInReadingOrderByDayThenTime() throws {
        let calendar = try calendar()
        let days = Logic.days(ofWeekContaining: try date(calendar, 26, 12), calendar: calendar)
        let spans = [
            try date(calendar, 27, 9)...(try date(calendar, 27, 10)),
            try date(calendar, 26, 14)...(try date(calendar, 26, 15)),
            try date(calendar, 26, 9)...(try date(calendar, 26, 11)),
            try date(calendar, 26, 10)...(try date(calendar, 26, 12)),
        ]

        let blocks = Logic.blocks(of: spans, days: days, minimumMinutes: 30, calendar: calendar)

        #expect(blocks.map(\.event) == [2, 3, 1, 0])
        #expect(blocks.map(\.columns) == [2, 2, 1, 1])
    }

    @Test func aShortEventIsLaidOutAsTallAsItIsDrawn() throws {
        let calendar = try calendar()
        let days = Logic.days(ofWeekContaining: try date(calendar, 26, 12), calendar: calendar)
        let spans = [
            try date(calendar, 26, 9)...(try date(calendar, 26, 9, 10)),
            try date(calendar, 26, 9, 20)...(try date(calendar, 26, 10)),
        ]

        let blocks = Logic.blocks(of: spans, days: days, minimumMinutes: 45, calendar: calendar)

        #expect(blocks.map(\.column) == [0, 1])
        #expect(blocks.map(\.end) == [550, 600])
    }

    // MARK: - VoiceOver

    @Test func anEventOnOneDayIsReadWithItsDayAndHours() throws {
        let calendar = try calendar()

        let time = Logic.spokenTime(from: try date(calendar, 26, 10), to: try date(calendar, 26, 11, 30), locale: Locale(identifier: "en_US"), calendar: calendar)

        #expect(time.hasPrefix("Thursday, November 26, 10:00"))
        #expect(!time.contains("/"))
        #expect(!time.contains("Friday"))
    }

    @Test func anEventAcrossMidnightIsReadWithTheDayOfEachEnd() throws {
        let calendar = try calendar()

        let time = Logic.spokenTime(from: try date(calendar, 26, 22), to: try date(calendar, 27, 1, 30), locale: Locale(identifier: "en_US"), calendar: calendar)

        #expect(time.hasPrefix("Thursday, November 26"))
        #expect(time.contains("Friday, November 27"))
        #expect(!time.contains("/"))
    }

    // MARK: - Position

    @Test func aMinuteIsPlacedDownFromMidnight() {
        #expect(Logic.offset(minute: 0, hourHeight: 60) == 0)
        #expect(Logic.offset(minute: 570, hourHeight: 60) == 570)
        #expect(Logic.offset(minute: 90, hourHeight: 48) == 72)
    }
}
