// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// Completed days that follow one another in a week row: the column of the first and how many.
nonisolated struct StreakCalendarRun: Equatable {
    let start: Int
    let length: Int
}

nonisolated enum StreakCalendarLogic {
    static let daysPerWeek = 7

    /// The week rows of a month, seven cells each: nil before its first day and after its last.
    static func weeks(inMonthContaining date: Date, calendar: Calendar) -> [[Date?]] {
        guard let first = calendar.dateInterval(of: .month, for: date)?.start,
              let dayCount = calendar.range(of: .day, in: .month, for: first)?.count else { return [] }

        let leading = (calendar.component(.weekday, from: first) - calendar.firstWeekday + daysPerWeek) % daysPerWeek
        var cells = Array(repeating: Date?.none, count: leading)
        cells += (0..<dayCount).map { calendar.date(byAdding: .day, value: $0, to: first) }
        cells += Array(repeating: Date?.none, count: (daysPerWeek - cells.count % daysPerWeek) % daysPerWeek)
        return stride(from: 0, to: cells.count, by: daysPerWeek).map { Array(cells[$0..<$0 + daysPerWeek]) }
    }

    /// The weekday initials, starting on the calendar's first day of the week.
    static func weekdaySymbols(calendar: Calendar) -> [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        guard !symbols.isEmpty else { return [] }
        let start = min(max(calendar.firstWeekday - 1, 0), symbols.count - 1)
        return Array(symbols[start...] + symbols[..<start])
    }

    /// The runs of completed days in one week row, in column order.
    static func runs(in week: [Date?], completed: Set<Date>, calendar: Calendar) -> [StreakCalendarRun] {
        let done = startsOfDays(completed, calendar: calendar)
        var runs: [StreakCalendarRun] = []
        var start: Int?
        for (column, day) in week.enumerated() {
            let isDone = day.map { done.contains(calendar.startOfDay(for: $0)) } ?? false
            if isDone, start == nil { start = column }
            if !isDone, let first = start {
                runs.append(StreakCalendarRun(start: first, length: column - first))
                start = nil
            }
        }
        if let first = start { runs.append(StreakCalendarRun(start: first, length: week.count - first)) }
        return runs
    }

    /// The days in a row up to today, or up to yesterday while today is not done yet.
    static func currentStreak(completed: Set<Date>, today: Date, calendar: Calendar) -> Int {
        let done = startsOfDays(completed, calendar: calendar)
        var day = calendar.startOfDay(for: today)
        if !done.contains(day), let yesterday = adding(-1, to: day, calendar: calendar) { day = yesterday }

        var count = 0
        while done.contains(day) {
            count += 1
            guard let previous = adding(-1, to: day, calendar: calendar) else { break }
            day = previous
        }
        return count
    }

    /// The most days in a row up to today.
    static func longestStreak(completed: Set<Date>, today: Date, calendar: Calendar) -> Int {
        let last = calendar.startOfDay(for: today)
        var longest = 0
        var length = 0
        var previous: Date?
        for day in startsOfDays(completed, calendar: calendar).filter({ $0 <= last }).sorted() {
            length = previous.flatMap { adding(1, to: $0, calendar: calendar) } == day ? length + 1 : 1
            longest = max(longest, length)
            previous = day
        }
        return longest
    }

    /// The completed days with `day` removed when it was done, or added as the start of its day.
    static func toggled(_ completed: Set<Date>, day: Date, calendar: Calendar) -> Set<Date> {
        let target = calendar.startOfDay(for: day)
        let others = completed.filter { calendar.startOfDay(for: $0) != target }
        return others.count < completed.count ? others : others.union([target])
    }

    /// Whether `day` comes after today, so it cannot be done yet.
    static func isFuture(_ day: Date, today: Date, calendar: Calendar) -> Bool {
        calendar.startOfDay(for: day) > calendar.startOfDay(for: today)
    }

    /// What VoiceOver reads for a day, in the same calendar and time zone as the grid.
    static func dayLabel(for day: Date, calendar: Calendar) -> String {
        day.formatted(Date.FormatStyle(date: .complete, time: .omitted, calendar: calendar, timeZone: calendar.timeZone))
    }

    private static func startsOfDays(_ dates: Set<Date>, calendar: Calendar) -> Set<Date> {
        Set(dates.map { calendar.startOfDay(for: $0) })
    }

    private static func adding(_ days: Int, to day: Date, calendar: Calendar) -> Date? {
        calendar.date(byAdding: .day, value: days, to: day).map { calendar.startOfDay(for: $0) }
    }
}

/// A month of a habit, where completed days in a row join into a band, with the current and longest streaks.
///
/// Tapping a day toggles it. Days after today are dimmed and cannot be toggled, and today has a ring.
/// A band stops at the end of a week row and continues on the next. The grid follows the
/// `calendar` of the environment for the first weekday, the weekday symbols and the time zone,
/// and mirrors right to left. With Reduce Motion on, bands and months change without animating.
/// The grid stops growing at the largest text size that is not an accessibility size.
struct StreakCalendar: View {
    /// The days done. The calendar writes the start of each day it toggles on, and reads a date at any time of a day as that day.
    @Binding var completed: Set<Date>
    /// The color of the band, of today's ring and of the arrows. The numbers on the band take white or black from it.
    var tint: Color = .orange
    /// The month the calendar opens on, counted from the current one: -1 is the previous month.
    ///
    /// The arrows page from it, and the next one stops at the current month. A value above 0 reads as 0,
    /// because every later day is disabled.
    var initialMonthOffset: Int = 0

    @State private var pagedMonths = 0
    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var monthOffset: Int { min(initialMonthOffset, 0) + pagedMonths }

    var body: some View {
        let today = Date.now
        let month = calendar.date(byAdding: .month, value: monthOffset, to: today) ?? today

        VStack(spacing: 16) {
            header(month: month)

            let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
            layout {
                stat("Current streak", value: StreakCalendarLogic.currentStreak(completed: completed, today: today, calendar: calendar), systemImage: "flame.fill")
                stat("Longest streak", value: StreakCalendarLogic.longestStreak(completed: completed, today: today, calendar: calendar), systemImage: "trophy.fill")
            }

            StreakCalendarMonth(completed: $completed, month: month, today: today, tint: tint)
                .id(monthOffset)
                .transition(.opacity)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .animation(reduceMotion ? nil : .snappy, value: completed)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: monthOffset)
    }

    private func header(month: Date) -> some View {
        HStack {
            Text(month.formatted(Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).month(.wide).year()))
                .font(.title3.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)

            arrow("chevron.backward", label: "Previous month", by: -1)
            arrow("chevron.forward", label: "Next month", by: 1)
                .disabled(monthOffset >= 0)
        }
    }

    private func arrow(_ systemImage: String, label: LocalizedStringResource, by step: Int) -> some View {
        Button {
            pagedMonths += step
        } label: {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .frame(minWidth: 44, minHeight: 44)
        }
        .tint(tint)
        .accessibilityLabel(Text(label))
    }

    private func stat(_ title: LocalizedStringResource, value: Int, systemImage: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint)

            VStack(alignment: .leading, spacing: 0) {
                Text(value, format: .number)
                    .font(.title2.bold())
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(value)))
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.fill.tertiary, in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text("^[\(value) day](inflect: true)"))
    }
}

/// White or black, whichever reads better over the band's tint.
nonisolated struct StreakCalendarContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

private struct StreakCalendarMonth: View {
    @Binding var completed: Set<Date>
    let month: Date
    let today: Date
    let tint: Color

    @ScaledMetric(relativeTo: .body) private var rowHeight = 44.0
    @Environment(\.calendar) private var calendar

    private var bandHeight: Double { rowHeight - 8 }

    var body: some View {
        let done = Set(completed.map { calendar.startOfDay(for: $0) })

        VStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(Array(StreakCalendarLogic.weekdaySymbols(calendar: calendar).enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)

            ForEach(Array(StreakCalendarLogic.weeks(inMonthContaining: month, calendar: calendar).enumerated()), id: \.offset) { _, week in
                HStack(spacing: 0) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                        if let day {
                            dayButton(day, isDone: done.contains(calendar.startOfDay(for: day)))
                        } else {
                            Color.clear
                                .frame(maxWidth: .infinity)
                                .frame(height: rowHeight)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .background { bands(for: week) }
            }
        }
    }

    private func bands(for week: [Date?]) -> some View {
        let runs = StreakCalendarLogic.runs(in: week, completed: completed, calendar: calendar)
        let bandHeight = bandHeight

        return Rectangle()
            .fill(tint)
            .mask {
                GeometryReader { proxy in
                    let column = proxy.size.width / Double(StreakCalendarLogic.daysPerWeek)
                    // A copy of its run's capsule under each completed day, so runs that grow, merge or split stretch instead of fading.
                    ForEach(0..<StreakCalendarLogic.daysPerWeek, id: \.self) { day in
                        if let run = runs.first(where: { $0.start <= day && day < $0.start + $0.length }) {
                            Capsule()
                                .frame(width: column * Double(run.length - 1) + bandHeight, height: bandHeight)
                                .offset(x: column * Double(run.start) + (column - bandHeight) / 2, y: (proxy.size.height - bandHeight) / 2)
                                .transition(.opacity)
                        }
                    }
                }
            }
    }

    private func dayButton(_ day: Date, isDone: Bool) -> some View {
        let isToday = calendar.isDate(day, inSameDayAs: today)
        let isFuture = StreakCalendarLogic.isFuture(day, today: today, calendar: calendar)
        let label = StreakCalendarLogic.dayLabel(for: day, calendar: calendar)

        return Button {
            completed = StreakCalendarLogic.toggled(completed, day: day, calendar: calendar)
        } label: {
            Text(calendar.component(.day, from: day), format: .number.grouping(.never))
                .font(.body.weight(isDone || isToday ? .semibold : .regular))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .foregroundStyle(numberStyle(isDone: isDone, isToday: isToday, isFuture: isFuture))
                .frame(maxWidth: .infinity)
                .frame(height: rowHeight)
                .overlay {
                    if isToday {
                        Circle()
                            .strokeBorder(isDone ? AnyShapeStyle(StreakCalendarContrastingForeground(background: tint)) : AnyShapeStyle(tint), lineWidth: 2)
                            .frame(width: isDone ? bandHeight - 6 : bandHeight, height: isDone ? bandHeight - 6 : bandHeight)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .accessibilityLabel(isToday ? Text("Today, \(label)") : Text(label))
        .accessibilityValue(isDone ? Text("Completed") : Text("Not completed"))
    }

    private func numberStyle(isDone: Bool, isToday: Bool, isFuture: Bool) -> AnyShapeStyle {
        if isDone { return AnyShapeStyle(StreakCalendarContrastingForeground(background: tint)) }
        if isFuture { return AnyShapeStyle(.tertiary) }
        return isToday ? AnyShapeStyle(tint) : AnyShapeStyle(.primary)
    }
}

// MARK: - Demo

struct StreakCalendarDemo: View {
    nonisolated private static let seed = [-18, -17, -16, -15, -14, -11, -10, -4, -3, -2, -1]
    nonisolated private static let steps = [0, -9, -8, -7, -6, -5, -13, -12]

    @State private var completed = StreakCalendarDemo.days(StreakCalendarDemo.seed)

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @ScaledMetric(relativeTo: .title3) private var iconSize = 44.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                for step in Self.steps {
                    try? await Task.sleep(for: .seconds(0.45))
                    guard !Task.isCancelled, isAutoPlaying else { return }
                    completed.formUnion(Self.days([step]))
                }

                try? await Task.sleep(for: .seconds(1.6))
                guard !Task.isCancelled, isAutoPlaying, !reduceMotion else { return }
                completed = Self.days(Self.seed)
            }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                Image(systemName: "book.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: iconSize, height: iconSize)
                    .background(.orange.gradient, in: .rect(cornerRadius: iconSize / 4))
                    .accessibilityHidden(true)

                VStack(alignment: .leading) {
                    Text("Read 20 minutes")
                        .font(.headline)
                    Text("Every day")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            StreakCalendar(completed: $completed, initialMonthOffset: Self.monthOffset)
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 28)
                .fill(Color(.secondarySystemGroupedBackground))
                .shadow(color: .black.opacity(0.06), radius: 16, y: 8)
        }
        .padding(16)
    }

    nonisolated static func anchor(today: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: today)
        let earliest = (seed + steps).min() ?? 0
        guard calendar.component(.day, from: day) + earliest < 1,
              let first = calendar.dateInterval(of: .month, for: day)?.start,
              let lastOfPrevious = calendar.date(byAdding: .day, value: -1, to: first) else { return day }
        return lastOfPrevious
    }

    private static var monthOffset: Int {
        Calendar.current.isDate(anchor(today: .now, calendar: .current), equalTo: .now, toGranularity: .month) ? 0 : -1
    }

    private static func days(_ offsets: [Int]) -> Set<Date> {
        let calendar = Calendar.current
        let anchor = anchor(today: .now, calendar: calendar)
        return Set(offsets.compactMap { calendar.date(byAdding: .day, value: $0, to: anchor) })
    }
}

/// Only for this demo: it sees every touch begin and lets it through to what was touched.
private struct DemoTouchObserver: UIGestureRecognizerRepresentable {
    let onTouch: () -> Void

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let recognizer = Recognizer()
        recognizer.onTouch = onTouch
        return recognizer
    }

    final class Recognizer: UIGestureRecognizer {
        var onTouch: () -> Void = {}

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            super.touchesBegan(touches, with: event)
            onTouch()
            state = .failed
        }
    }
}

#Preview {
    StreakCalendarDemo()
}
