// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// An event drawn on the week.
struct WeekScheduleGridEvent: Identifiable {
    /// What tells the event apart from the others.
    let id: String
    /// The name shown on the block and read by VoiceOver.
    let title: String
    /// When the event begins.
    let start: Date
    /// When the event ends. An event that goes past midnight continues on the next day.
    let end: Date
    /// The color of the block.
    var color: Color = .blue
}

nonisolated enum WeekScheduleGridLogic {
    static let minutesPerHour = 60
    static let hoursPerDay = 24
    static let minutesPerDay = minutesPerHour * hoursPerDay
    static let daysPerWeek = 7

    struct Placement: Equatable, Sendable {
        /// The column of the event, from the leading edge of its day.
        let column: Int
        /// How many columns its cluster of overlapping events needs.
        let columns: Int
    }

    /// The part of an event that falls on one day, in minutes after that day's midnight.
    struct Segment: Equatable, Sendable {
        let event: Int
        let day: Int
        let start: Int
        let end: Int
    }

    /// A segment with its place among the others of its day.
    struct Block: Equatable, Sendable {
        let event: Int
        let day: Int
        let start: Int
        let end: Int
        let column: Int
        let columns: Int
    }

    /// The midnights of the seven days of the week that contains `date`, from the calendar's first weekday.
    static func days(ofWeekContaining date: Date, calendar: Calendar) -> [Date] {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { return [] }
        return (0..<daysPerWeek).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// The minutes after midnight the clock shows at `date`, so a day that changes the clock keeps its hours in place.
    static func minute(of date: Date, calendar: Calendar) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * minutesPerHour + (parts.minute ?? 0)
    }

    /// Each span cut at the midnights of `days`. A span that ends at midnight leaves the next day alone.
    static func segments(of spans: [ClosedRange<Date>], days: [Date], calendar: Calendar) -> [Segment] {
        var segments: [Segment] = []
        for (event, span) in spans.enumerated() {
            for (day, dayStart) in days.enumerated() {
                guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart),
                      span.lowerBound < dayEnd,
                      span.upperBound > dayStart || span.lowerBound >= dayStart else { continue }

                let start = span.lowerBound > dayStart ? minute(of: span.lowerBound, calendar: calendar) : 0
                let end = span.upperBound < dayEnd ? minute(of: span.upperBound, calendar: calendar) : minutesPerDay
                segments.append(Segment(event: event, day: day, start: start, end: max(end, start)))
            }
        }
        return segments
    }

    /// Puts overlapping spans side by side. Each takes the first free column, the longer first when
    /// two start together, and every span of a cluster gets the cluster's number of columns.
    static func placements(for spans: [Range<Int>]) -> [Placement] {
        var placements = [Placement](repeating: Placement(column: 0, columns: 1), count: spans.count)
        let order = spans.indices.sorted { (spans[$0].lowerBound, -spans[$0].upperBound, $0) < (spans[$1].lowerBound, -spans[$1].upperBound, $1) }

        var cluster: [Int] = []
        var columnEnds: [Int] = []
        var clusterEnd = Int.min

        func close() {
            for index in cluster { placements[index] = Placement(column: placements[index].column, columns: columnEnds.count) }
            cluster = []
            columnEnds = []
        }

        for index in order {
            let span = spans[index]
            if span.lowerBound >= clusterEnd { close() }

            let column = columnEnds.firstIndex { $0 <= span.lowerBound } ?? columnEnds.count
            if column == columnEnds.count { columnEnds.append(span.upperBound) } else { columnEnds[column] = span.upperBound }
            placements[index] = Placement(column: column, columns: 1)
            cluster.append(index)
            clusterEnd = max(clusterEnd, span.upperBound)
        }
        close()
        return placements
    }

    /// The blocks of the week in reading order: by day, then by time, then by column.
    ///
    /// A block is laid out at least `minimumMinutes` long, as tall as it is drawn, so a short event
    /// never covers the one after it.
    static func blocks(of spans: [ClosedRange<Date>], days: [Date], minimumMinutes: Int, calendar: Calendar) -> [Block] {
        let segments = segments(of: spans, days: days, calendar: calendar)
        var blocks: [Block] = []
        for day in days.indices {
            let inDay = segments.filter { $0.day == day }
            let placements = placements(for: inDay.map { $0.start..<max($0.end, $0.start + minimumMinutes) })
            blocks += zip(inDay, placements).map {
                Block(event: $0.event, day: day, start: $0.start, end: $0.end, column: $1.column, columns: $1.columns)
            }
        }
        return blocks.sorted { ($0.day, $0.start, $0.column) < ($1.day, $1.start, $1.column) }
    }

    /// How far down from midnight a minute of the day is.
    static func offset(minute: Int, hourHeight: CGFloat) -> CGFloat {
        CGFloat(minute) / CGFloat(minutesPerHour) * hourHeight
    }

    /// When an event happens, as VoiceOver reads it: its day and hours, or the day and time of each end
    /// when it does not start and end on the same day.
    static func spokenTime(from start: Date, to end: Date, locale: Locale, calendar: Calendar) -> String {
        let range = start..<max(end, start)
        let interval = Date.IntervalFormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        guard calendar.isDate(range.lowerBound, inSameDayAs: range.upperBound) else {
            return range.formatted(interval.weekday(.wide).month(.wide).day().hour().minute())
        }
        let day = start.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).weekday(.wide).month(.wide).day())
        let hours = range.formatted(Date.IntervalFormatStyle(date: .omitted, time: .shortened, locale: locale, calendar: calendar, timeZone: calendar.timeZone))
        return day + ", " + hours
    }
}

/// A week of a calendar: a column for each day under its weekday and date, the hours down the
/// side and each event as a block over the time it takes.
///
/// Events that overlap in a day share its width, in as few columns as they need, and an event that
/// goes past midnight continues on the next day. A line marks the time it is now, and the grid opens
/// scrolled near it. The first weekday, the names of the days and the hour format come from the
/// `calendar` and the `locale` of the environment, and right to left the days run from the right.
///
/// With accessibility text sizes the hours and the weekdays shorten and the blocks show only their
/// title. The day columns do not widen, so the text of a block stops growing at `xxxLarge`, and at
/// `large` in a block shared with other events. A title that does not fit a shared block, or any
/// block above `large`, ends in an ellipsis instead of breaking inside a word. VoiceOver reads each event with its day, its time and its
/// title, day by day, and an event across midnight with the day and time of each end.
///
/// Every block answers to taps in at least 44 points of height. Events side by side share the width
/// of their day, so on a phone two of them are each narrower than 44 points: widening one would take
/// taps from its neighbour.
struct WeekScheduleGrid: View {
    /// The events to draw. Those outside the week are left out.
    let events: [WeekScheduleGridEvent]
    /// Any moment of the week to show.
    var week: Date = .now
    /// The hour the grid opens scrolled to, from 0 to 23. Nil opens it an hour before the time it is now.
    var openingHour: Int? = nil
    /// The color of today's date and of the line at the current time.
    var tint: Color = .red
    /// Called with the event whose block was tapped.
    let action: (WeekScheduleGridEvent) -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var hourHeight = 60.0
    @ScaledMetric(relativeTo: .caption2) private var gutterWidth = 42.0
    @ScaledMetric(relativeTo: .callout) private var dateSize = 30.0
    @ScaledMetric(relativeTo: .caption2) private var edgeInset = 10.0
    @State private var position = ScrollPosition(edge: .top)

    private let minimumHeight: CGFloat = 44
    private let gap: CGFloat = 2
    private let cornerRadius: CGFloat = 6
    private let dotSize: CGFloat = 8
    private let minutesPerHour = WeekScheduleGridLogic.minutesPerHour

    private var isLarge: Bool { dynamicTypeSize.isAccessibilitySize }
    private var gutter: CGFloat { min(gutterWidth, 56) }

    private var style: Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
    }

    private func offset(_ minute: Int) -> CGFloat {
        WeekScheduleGridLogic.offset(minute: minute, hourHeight: hourHeight)
    }

    var body: some View {
        let days = WeekScheduleGridLogic.days(ofWeekContaining: week, calendar: calendar)

        VStack(spacing: 0) {
            header(days)
            Divider()

            ScrollView {
                HStack(alignment: .top, spacing: 0) {
                    hourLabels(days)
                    dayColumns(days)
                }
                .frame(height: offset(WeekScheduleGridLogic.minutesPerDay))
                .padding(.vertical, edgeInset)
            }
            .scrollPosition($position)
            .onAppear {
                let hour = openingHour ?? calendar.component(.hour, from: .now) - 1
                position.scrollTo(y: offset(min(max(hour, 0), WeekScheduleGridLogic.hoursPerDay - 1) * minutesPerHour))
            }
        }
    }

    // MARK: - Header

    private func header(_ days: [Date]) -> some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: gutter, height: 1)

            ForEach(days, id: \.self) { day in
                let isToday = calendar.isDateInToday(day)

                VStack(spacing: 2) {
                    Text(day, format: style.weekday(isLarge ? .narrow : .abbreviated))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(isToday ? AnyShapeStyle(tint) : AnyShapeStyle(.secondary))
                    Text(day, format: style.day())
                        .font(.callout.weight(isToday ? .bold : .regular))
                        .foregroundStyle(isToday ? AnyShapeStyle(WeekScheduleGridContrastingForeground(background: tint)) : AnyShapeStyle(.primary))
                        .frame(width: min(dateSize, 40), height: min(dateSize, 40))
                        .background { if isToday { Circle().fill(tint) } }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(day, format: style.weekday(.wide).month(.wide).day()))
                .accessibilityValue(isToday ? Text("Today") : Text(verbatim: ""))
                .accessibilityAddTraits(.isHeader)
            }
        }
        .padding(.vertical, 8)
    }

    // MARK: - Grid

    private func hourLabels(_ days: [Date]) -> some View {
        // A midweek day, because the clock never changes on one and every hour exists.
        let reference = days.isEmpty ? calendar.startOfDay(for: week) : days[days.count / 2]
        let format = style.hour(isLarge ? .defaultDigits(amPM: .narrow) : .defaultDigits(amPM: .abbreviated))

        return ZStack(alignment: .topTrailing) {
            ForEach(0..<WeekScheduleGridLogic.hoursPerDay, id: \.self) { hour in
                Text(calendar.date(byAdding: .hour, value: hour, to: reference) ?? reference, format: format)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.trailing, 4)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(height: 0)
                    .offset(y: offset(hour * minutesPerHour))
            }
        }
        .frame(width: gutter, alignment: .topTrailing)
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityHidden(true)
    }

    private func dayColumns(_ days: [Date]) -> some View {
        let minimumMinutes = Int((minimumHeight / hourHeight * CGFloat(minutesPerHour)).rounded(.up))
        let blocks = WeekScheduleGridLogic.blocks(of: events.map { $0.start...max($0.end, $0.start) }, days: days, minimumMinutes: minimumMinutes, calendar: calendar)

        return GeometryReader { proxy in
            let dayWidth = proxy.size.width / CGFloat(max(days.count, 1))

            ZStack(alignment: .topLeading) {
                lines(days)

                ForEach(Array(blocks.enumerated()), id: \.offset) { order, block in
                    let event = events[block.event]
                    let width = dayWidth / CGFloat(block.columns)
                    let top = offset(block.start)

                    blockButton(event, isShared: block.columns > 1, showsTime: block.columns == 1 && (block.start > 0 || event.start >= days[block.day]))
                        .frame(width: width, height: max(offset(block.end) - top, minimumHeight))
                        .offset(x: dayWidth * CGFloat(block.day) + width * CGFloat(block.column), y: top)
                        .accessibilitySortPriority(Double(blocks.count - order))
                }

                currentTime(days, dayWidth: dayWidth)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .accessibilityElement(children: .contain)
        }
    }

    private func lines(_ days: [Date]) -> some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                ForEach(0..<WeekScheduleGridLogic.hoursPerDay, id: \.self) { _ in
                    Rectangle()
                        .fill(.quaternary)
                        .frame(height: 1)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
            }

            HStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    Rectangle()
                        .fill(calendar.isDateInToday(day) ? AnyShapeStyle(tint.opacity(0.06)) : AnyShapeStyle(.clear))
                        .overlay(alignment: .leading) {
                            Rectangle().fill(.quaternary).frame(width: 1)
                        }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func blockButton(_ event: WeekScheduleGridEvent, isShared: Bool, showsTime: Bool) -> some View {
        let isNarrow = isShared || dynamicTypeSize > .large
        let time = WeekScheduleGridLogic.spokenTime(from: event.start, to: event.end, locale: locale, calendar: calendar)

        return Button {
            action(event)
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(isNarrow ? 1 : nil)
                    .allowsTightening(true)
                    .minimumScaleFactor(0.7)
                if !isLarge, showsTime {
                    Text(event.start, format: style.hour(.defaultDigits(amPM: .omitted)).minute())
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .padding(.leading, isNarrow ? gap * 2 : 6)
            .padding(.trailing, isNarrow ? 0 : 2)
            .padding(.vertical, gap)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(event.color.opacity(0.2), in: .rect(cornerRadius: cornerRadius))
            .overlay(alignment: .leading) {
                UnevenRoundedRectangle(cornerRadii: .init(topLeading: cornerRadius, bottomLeading: cornerRadius))
                    .fill(event.color)
                    .frame(width: gap * 1.5)
            }
            .clipShape(.rect(cornerRadius: cornerRadius))
            .dynamicTypeSize(...(isShared ? DynamicTypeSize.large : .xxxLarge))
            .padding([.trailing, .bottom], gap)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: [time, event.title].joined(separator: ", ")))
    }

    private func currentTime(_ days: [Date], dayWidth: CGFloat) -> some View {
        TimelineView(.everyMinute) { context in
            if let day = days.firstIndex(where: { calendar.isDate($0, inSameDayAs: context.date) }) {
                let y = offset(WeekScheduleGridLogic.minute(of: context.date, calendar: calendar))

                ZStack(alignment: .topLeading) {
                    Rectangle()
                        .fill(tint.opacity(0.35))
                        .frame(height: 1)
                        .offset(y: y)

                    HStack(spacing: 0) {
                        Circle().fill(tint).frame(width: dotSize, height: dotSize)
                        Rectangle().fill(tint).frame(width: max(dayWidth - dotSize / 2, 0), height: 2)
                    }
                    .offset(x: dayWidth * CGFloat(day) - dotSize / 2, y: y - dotSize / 2)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct WeekScheduleGridContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct WeekScheduleGridDemo: View {
    @Environment(\.calendar) private var calendar
    @State private var tapped: WeekScheduleGridEvent?

    private func date(_ weekday: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        let start = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        let offset = (weekday - calendar.component(.weekday, from: start) + 7) % 7
        let day = calendar.date(byAdding: .day, value: offset, to: start) ?? start
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    private var events: [WeekScheduleGridEvent] {
        [
            WeekScheduleGridEvent(id: "standup", title: "Stand-up", start: date(2, 9), end: date(2, 9, 30), color: .teal),
            WeekScheduleGridEvent(id: "planning", title: "Sprint planning", start: date(2, 10), end: date(2, 11, 30), color: .indigo),
            WeekScheduleGridEvent(id: "lunch", title: "Team lunch", start: date(2, 13), end: date(2, 14), color: .green),
            WeekScheduleGridEvent(id: "review", title: "Design review", start: date(3, 10), end: date(3, 11, 30), color: .purple),
            WeekScheduleGridEvent(id: "interview", title: "Interview", start: date(3, 10, 30), end: date(3, 11, 30), color: .orange),
            WeekScheduleGridEvent(id: "one-on-one", title: "1:1", start: date(3, 15), end: date(3, 15, 45), color: .teal),
            WeekScheduleGridEvent(id: "sync", title: "Team sync", start: date(4, 9, 30), end: date(4, 10, 30), color: .pink),
            WeekScheduleGridEvent(id: "focus", title: "Focus time", start: date(4, 13), end: date(4, 16), color: .blue),
            WeekScheduleGridEvent(id: "vendor", title: "Vendor call", start: date(4, 14), end: date(4, 15), color: .orange),
            WeekScheduleGridEvent(id: "workshop", title: "Workshop", start: date(5, 13), end: date(5, 15, 30), color: .indigo),
            WeekScheduleGridEvent(id: "release", title: "Night release", start: date(5, 22), end: date(6, 1, 30), color: .red),
            WeekScheduleGridEvent(id: "demo", title: "Demo day", start: date(6, 11), end: date(6, 12, 30), color: .purple),
            WeekScheduleGridEvent(id: "retro", title: "Retro", start: date(6, 12), end: date(6, 13), color: .green),
            WeekScheduleGridEvent(id: "run", title: "Long run", start: date(7, 9), end: date(7, 10, 30), color: .mint),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date.now, format: .dateTime.month(.wide).year())
                    .font(.largeTitle.bold())
                Text("Work week")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            WeekScheduleGrid(events: events, openingHour: 8) { event in
                tapped = event
            }
            .padding(.horizontal, 8)

            details
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
        }
    }

    private var details: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3)
                .fill(tapped?.color ?? .secondary.opacity(0.4))
                .frame(width: 6, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                if let tapped {
                    Text(tapped.title)
                        .font(.headline)
                    Text(tapped.start.formatted(.dateTime.weekday(.wide).hour().minute()) + " – " + tapped.end.formatted(.dateTime.hour().minute()))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Tap an event")
                        .font(.headline)
                    Text("Its details show up here.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.background.secondary, in: .rect(cornerRadius: 18))
    }
}

#Preview {
    WeekScheduleGridDemo()
}
