// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// One month of the year view: its first day, the blanks before it in its first week row and how many days it has.
nonisolated struct YearOverviewCalendarMonth: Equatable, Identifiable {
    let start: Date
    let leadingBlanks: Int
    let dayCount: Int

    var id: Date { start }
}

nonisolated enum YearOverviewCalendarLogic {
    static let daysPerWeek = 7
    /// Six week rows hold any month, so every grid has the same height.
    static let weekRows = 6

    /// The month that contains `date`, in the calendar's time zone.
    static func month(containing date: Date, calendar: Calendar) -> YearOverviewCalendarMonth? {
        guard let start = calendar.dateInterval(of: .month, for: date)?.start,
              let dayCount = calendar.range(of: .day, in: .month, for: start)?.count else { return nil }

        let leading = (calendar.component(.weekday, from: start) - calendar.firstWeekday + daysPerWeek) % daysPerWeek
        return YearOverviewCalendarMonth(start: start, leadingBlanks: leading, dayCount: dayCount)
    }

    /// Every month of the year that contains `date`, in order.
    static func months(inYearContaining date: Date, calendar: Calendar) -> [YearOverviewCalendarMonth] {
        guard let year = calendar.dateInterval(of: .year, for: date) else { return [] }

        var months: [YearOverviewCalendarMonth] = []
        var day = year.start
        while day < year.end, let month = month(containing: day, calendar: calendar) {
            months.append(month)
            guard let next = calendar.date(byAdding: .month, value: 1, to: month.start), next > day else { break }
            day = next
        }
        return months
    }

    /// The six week rows of a month, seven cells each: the day numbers, and nil before the first and after the last.
    static func weeks(of month: YearOverviewCalendarMonth) -> [[Int?]] {
        let count = daysPerWeek * weekRows
        let days = Array(repeating: Int?.none, count: month.leadingBlanks) + (0..<month.dayCount).map { $0 + 1 }
        let cells = Array((days + Array(repeating: nil, count: max(0, count - days.count))).prefix(count))
        return stride(from: 0, to: count, by: daysPerWeek).map { Array(cells[$0..<$0 + daysPerWeek]) }
    }

    /// The weekday initials, starting on the calendar's first day of the week.
    static func weekdaySymbols(calendar: Calendar) -> [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        guard !symbols.isEmpty else { return [] }
        let start = min(max(calendar.firstWeekday - 1, 0), symbols.count - 1)
        return Array(symbols[start...] + symbols[..<start])
    }

    /// The numbers of the days of `month` that have a date in `marked`, at any time of the day.
    static func markedDays(in month: YearOverviewCalendarMonth, marked: Set<Date>, calendar: Calendar) -> Set<Int> {
        Set(marked.filter { calendar.isDate($0, equalTo: month.start, toGranularity: .month) }.map { calendar.component(.day, from: $0) })
    }

    /// The number of today in `month`, or nil when today is in another month.
    static func today(in month: YearOverviewCalendarMonth, now: Date, calendar: Calendar) -> Int? {
        calendar.isDate(now, equalTo: month.start, toGranularity: .month) ? calendar.component(.day, from: now) : nil
    }

    /// `date` moved by a number of years.
    static func year(_ date: Date, movedBy years: Int, calendar: Calendar) -> Date {
        calendar.date(byAdding: .year, value: years, to: date) ?? date
    }

    /// What VoiceOver reads for a day, in the same calendar and time zone as the grid.
    static func dayLabel(_ day: Int, of month: YearOverviewCalendarMonth, calendar: Calendar) -> String {
        guard let date = calendar.date(byAdding: .day, value: day - 1, to: month.start) else { return "" }
        return date.formatted(Date.FormatStyle(date: .complete, time: .omitted, calendar: calendar, timeZone: calendar.timeZone))
    }
}

/// A year at a glance, twelve small months that zoom into a full month when tapped.
///
/// The year view is a scrolling grid of three columns, two from the extra extra large text size,
/// with today circled and a dot under each marked day. Tapping a month zooms it into a larger
/// month with a button back to the year, and the arrows change the year. It follows the
/// `calendar` of the environment for the months, the first weekday, the symbols and the time zone,
/// and mirrors right to left. VoiceOver reads each month of the year as one button with how many
/// days are marked, and the month view day by day. With Reduce Motion on, the views crossfade
/// instead of zooming. The months stop growing at the largest text size that is not an
/// accessibility size.
struct YearOverviewCalendar: View {
    /// A day in the year shown. The arrows move it by a year.
    @Binding var year: Date
    /// A day in the month zoomed into, or nil for the year view.
    ///
    /// Tapping a month writes its first day, and the button back to the year writes nil. A month of
    /// another year than `year` opens too, but without a month to zoom from.
    @Binding var openMonth: Date?
    /// The days that get a dot under their date. A date at any time of a day marks that day.
    var markedDays: Set<Date> = []
    /// The color of today's circle, of the dots, of the current month's name and of the buttons.
    ///
    /// Today's number takes white or black from it.
    var tint: Color = .red

    @Namespace private var zoom
    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let spacing = 12.0

    var body: some View {
        let now = Date.now
        let months = YearOverviewCalendarLogic.months(inYearContaining: year, calendar: calendar)
        let open = openMonth.flatMap { YearOverviewCalendarLogic.month(containing: $0, calendar: calendar) }

        ZStack(alignment: .top) {
            yearView(months, open: open, now: now)
                .opacity(open == nil ? 1 : 0)
                .allowsHitTesting(open == nil)
                .accessibilityHidden(open != nil)

            if let open {
                monthView(open, now: now)
                    .transition(reduceMotion ? .opacity : YearOverviewCalendarZoom.fade)
                    .zIndex(1)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(duration: 0.5, bounce: 0.12), value: open?.start)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: months.first?.start)
    }

    private var yearStyle: Date.FormatStyle {
        Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).year()
    }

    private func yearView(_ months: [YearOverviewCalendarMonth], open: YearOverviewCalendarMonth?, now: Date) -> some View {
        let columns = dynamicTypeSize >= .xxLarge ? 2 : 3
        let rows = stride(from: 0, to: months.count, by: columns).map { Array(months[$0..<min($0 + columns, months.count)]) }

        return VStack(spacing: 4) {
            HStack {
                Text(year, format: yearStyle)
                    .font(.largeTitle.bold())
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)

                arrow("chevron.backward", label: "Previous year", by: -1)
                arrow("chevron.forward", label: "Next year", by: 1)
            }

            ScrollView {
                VStack(spacing: spacing) {
                    ForEach(rows, id: \.first?.start) { row in
                        HStack(alignment: .top, spacing: spacing) {
                            ForEach(row) { month in
                                miniMonth(month, isOpen: month.start == open?.start, now: now)
                            }
                            ForEach(row.count..<columns, id: \.self) { _ in
                                Color.clear.frame(maxWidth: .infinity, maxHeight: 0)
                            }
                        }
                    }
                }
                .padding(.vertical, spacing)
                .id(months.first?.start)
                .transition(.opacity)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func arrow(_ systemImage: String, label: LocalizedStringResource, by years: Int) -> some View {
        Button {
            year = YearOverviewCalendarLogic.year(year, movedBy: years, calendar: calendar)
        } label: {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .frame(minWidth: 44, minHeight: 44)
        }
        .tint(tint)
        .accessibilityLabel(Text(label))
    }

    @ViewBuilder
    private func miniMonth(_ month: YearOverviewCalendarMonth, isOpen: Bool, now: Date) -> some View {
        let marked = YearOverviewCalendarLogic.markedDays(in: month, marked: markedDays, calendar: calendar)
        let card = YearOverviewCalendarCard(month: month, marked: marked, today: YearOverviewCalendarLogic.today(in: month, now: now, calendar: calendar), tint: tint, isLarge: false)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

        ZStack {
            if isOpen {
                card.hidden()
            } else {
                Button {
                    openMonth = month.start
                } label: {
                    card.contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(month.start, format: Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).month(.wide).year()))
                .accessibilityValue(Text("^[\(marked.count) marked day](inflect: true)"))
                .modifier(YearOverviewCalendarZoom(id: month.start, namespace: zoom, isEnabled: !reduceMotion))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func monthView(_ month: YearOverviewCalendarMonth, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                openMonth = nil
            } label: {
                Label {
                    Text(month.start, format: yearStyle)
                } icon: {
                    Image(systemName: "chevron.backward")
                }
                .font(.headline)
                .frame(minHeight: 44)
                .padding(.horizontal, 13)
                .contentShape(.rect)
                .padding(.horizontal, -13)
            }
            .tint(tint)
            .accessibilityLabel(Text("Back to \(month.start, format: yearStyle)"))

            YearOverviewCalendarCard(
                month: month,
                marked: YearOverviewCalendarLogic.markedDays(in: month, marked: markedDays, calendar: calendar),
                today: YearOverviewCalendarLogic.today(in: month, now: now, calendar: calendar),
                tint: tint,
                isLarge: true
            )
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .modifier(YearOverviewCalendarZoom(id: month.start, namespace: zoom, isEnabled: !reduceMotion))

            Spacer(minLength: 0)
        }
    }
}

/// White or black, whichever reads better over today's circle.
nonisolated struct YearOverviewCalendarContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

private struct YearOverviewCalendarZoom: ViewModifier {
    let id: Date
    let namespace: Namespace.ID
    let isEnabled: Bool

    /// A quick fade, so the two cards do not show through each other for the whole zoom.
    static let fade = AnyTransition.opacity.animation(.easeInOut(duration: 0.2))

    func body(content: Content) -> some View {
        if isEnabled {
            content
                .matchedGeometryEffect(id: id, in: namespace)
                .transition(Self.fade)
        } else {
            content
        }
    }
}

private struct YearOverviewCalendarCard: View {
    let month: YearOverviewCalendarMonth
    let marked: Set<Int>
    let today: Int?
    let tint: Color
    let isLarge: Bool

    @ScaledMetric(relativeTo: .body) private var rowHeight = 52.0
    @ScaledMetric(relativeTo: .body) private var largeCircle = 36.0
    @ScaledMetric(relativeTo: .caption2) private var smallCircle = 15.0
    @ScaledMetric(relativeTo: .caption2) private var smallDigits = 9.0
    @Environment(\.calendar) private var calendar

    /// How far a text shrinks while the card zooms, before its frame reaches its full size.
    private let minimumScale = 0.3

    var body: some View {
        VStack(alignment: .leading, spacing: isLarge ? 16 : 6) {
            Text(month.start, format: Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).month(.wide))
                .font(isLarge ? .title.bold() : .subheadline.weight(.semibold))
                .foregroundStyle(today == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(tint))
                .lineLimit(1)
                .minimumScaleFactor(minimumScale)
                .accessibilityAddTraits(.isHeader)
                .accessibilityHidden(!isLarge)

            VStack(spacing: isLarge ? 4 : 1) {
                if isLarge {
                    HStack(spacing: 0) {
                        ForEach(Array(YearOverviewCalendarLogic.weekdaySymbols(calendar: calendar).enumerated()), id: \.offset) { _, symbol in
                            Text(symbol)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(minimumScale)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .accessibilityHidden(true)
                }

                ForEach(Array(YearOverviewCalendarLogic.weeks(of: month).enumerated()), id: \.offset) { _, week in
                    HStack(spacing: 0) {
                        ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                            cell(day)
                        }
                    }
                    .frame(minHeight: 0, maxHeight: isLarge ? rowHeight : nil)
                }
            }
        }
        .padding(isLarge ? 20 : 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: isLarge ? 28 : 16))
    }

    private func cell(_ day: Int?) -> some View {
        let isToday = day != nil && day == today
        let isMarked = day.map(marked.contains) ?? false
        let circle = isLarge ? largeCircle : smallCircle
        let dot = isLarge ? 5.0 : 3.0

        return VStack(spacing: isLarge ? 3 : 1) {
            Text(day ?? 0, format: .number.grouping(.never))
                .font(isLarge ? .body : .system(size: smallDigits))
                .fontWeight(isToday ? .bold : isLarge ? .regular : .medium)
                .foregroundStyle(isToday ? AnyShapeStyle(YearOverviewCalendarContrastingForeground(background: tint)) : AnyShapeStyle(.primary))
                .lineLimit(1)
                .minimumScaleFactor(minimumScale)
                .padding(.horizontal, isToday && !isLarge ? 2 : 0)
                .frame(maxWidth: circle, maxHeight: circle)
                .aspectRatio(1, contentMode: .fit)
                .background {
                    if isToday { Circle().fill(tint).padding(.horizontal, isLarge ? 0 : 1) }
                }

            Circle()
                .fill(tint)
                .frame(width: dot, height: dot)
                .opacity(isMarked ? 1 : 0)
        }
        .frame(maxWidth: .infinity)
        .opacity(day == nil ? 0 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.map { dayLabel($0, isToday: isToday) } ?? Text(verbatim: ""))
        .accessibilityValue(isMarked ? Text("Marked") : Text(verbatim: ""))
        .accessibilityHidden(day == nil || !isLarge)
    }

    private func dayLabel(_ day: Int, isToday: Bool) -> Text {
        let label = YearOverviewCalendarLogic.dayLabel(day, of: month, calendar: calendar)
        return isToday ? Text("Today, \(label)") : Text(label)
    }
}

// MARK: - Demo

struct YearOverviewCalendarDemo: View {
    @State private var year = Date.now
    @State private var openMonth: Date?
    @State private var workouts = YearOverviewCalendarDemo.loggedDays(now: .now, calendar: .current)

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            YearOverviewCalendar(year: $year, openMonth: $openMonth, markedDays: workouts)

            Label("Days with a run", systemImage: "circle.fill")
                .labelStyle(YearOverviewCalendarDemoLegend())
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.vertical, 8)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(0.8))
                guard !Task.isCancelled, isAutoPlaying else { return }
                openMonth = .now

                try? await Task.sleep(for: .seconds(2.0))
                guard !Task.isCancelled, isAutoPlaying else { return }
                openMonth = nil

                try? await Task.sleep(for: .seconds(1.6))
                guard !reduceMotion else { return }
            }
        }
    }

    private static func loggedDays(now: Date, calendar: Calendar) -> Set<Date> {
        let months = YearOverviewCalendarLogic.months(inYearContaining: now, calendar: calendar)
        let days = months.enumerated().flatMap { index, month in
            [2, 5, 9, 12, 16, 19, 23, 26]
                .filter { ($0 + index) % 3 != 0 }
                .compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: month.start) }
        }
        return Set(days.filter { $0 <= now })
    }
}

private struct YearOverviewCalendarDemoLegend: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
                .font(.system(size: 6))
                .foregroundStyle(.red)
            configuration.title
        }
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
    YearOverviewCalendarDemo()
}
