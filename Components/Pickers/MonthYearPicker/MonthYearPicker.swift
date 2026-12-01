// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A month and year picker: the year with arrows to change it over a grid of its months.
///
/// The months show their short names from the locale and the calendar of the environment, so
/// a Hebrew year shows thirteen in a leap year. The selected month is filled with ``tint``,
/// the current month is outlined, and the months outside ``range`` are dimmed and disabled.
/// The arrows stop at the first and last years of the range, and changing the year keeps the
/// month when the new year allows it, or moves to the nearest one it does. From a selection
/// outside the range, the arrow toward the range leads back into it.
///
/// The grid has four columns, three at accessibility text sizes. The new year slides in from
/// the side it comes from, mirrored right to left, and crossfades with Reduce Motion on.
/// VoiceOver reads each month with its full name, its year and its state.
struct MonthYearPicker: View {
    /// The year and month picked. The picker writes it on each tap and when the year changes.
    @Binding var selection: MonthYearPickerValue
    /// The months that can be picked, or `nil` for any month.
    var range: ClosedRange<MonthYearPickerValue>?
    /// The fill of the selected month and the outline of the current one.
    var tint: Color

    /// Creates a picker.
    ///
    /// - Parameters:
    ///   - selection: The year and month picked.
    ///   - range: The months that can be picked, or `nil` for any month.
    ///   - tint: The fill of the selected month and the outline of the current one.
    init(selection: Binding<MonthYearPickerValue>, in range: ClosedRange<MonthYearPickerValue>? = nil, tint: Color = .accentColor) {
        _selection = selection
        self.range = range
        self.tint = tint
    }

    @State private var shownYear: Int?
    @State private var isMovingForward = true
    @State private var taps = 0
    @ScaledMetric(relativeTo: .body) private var cellHeight = 44.0
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let spacing = 8.0
    private let cornerRadius = 12.0

    private var year: Int { shownYear ?? selection.year }

    var body: some View {
        VStack(spacing: 12) {
            header

            ZStack {
                grid(for: year)
                    .id(year)
                    .transition(reduceMotion ? .opacity : .push(from: isMovingForward ? .trailing : .leading))
            }
            .clipped()
        }
        .sensoryFeedback(.selection, trigger: taps)
        .onAppear { shownYear = selection.year }
        .onChange(of: selection.year) { _, newYear in
            isMovingForward = newYear > year
            Task {
                withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .smooth(duration: 0.35)) {
                    shownYear = newYear
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 4) {
            Text(firstDay(of: year) ?? .now, format: style.year())
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(year)))
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)

            arrow("chevron.backward", label: "Previous year", step: -1)
            arrow("chevron.forward", label: "Next year", step: 1)
        }
    }

    private func arrow(_ systemImage: String, label: LocalizedStringResource, step: Int) -> some View {
        Button {
            taps += 1
            selection = MonthYearPickerLogic.clamped(
                MonthYearPickerValue(year: selection.year + step, month: selection.month),
                to: range,
                calendar: calendar
            )
        } label: {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .tint(tint)
        .disabled(!MonthYearPickerLogic.canStep(from: selection, by: step, in: range, calendar: calendar))
        .accessibilityLabel(Text(label))
    }

    private func grid(for year: Int) -> some View {
        let count = dynamicTypeSize.isAccessibilitySize ? 3 : 4
        let columns = Array(repeating: GridItem(.flexible(), spacing: spacing), count: count)

        return LazyVGrid(columns: columns, spacing: spacing) {
            ForEach(MonthYearPickerLogic.months(in: year, calendar: calendar), id: \.self) { month in
                cell(for: MonthYearPickerValue(year: year, month: month))
            }
        }
    }

    private func cell(for value: MonthYearPickerValue) -> some View {
        let isSelected = value == selection
        let isCurrent = value == MonthYearPickerValue(containing: .now, calendar: calendar)
        let isSelectable = MonthYearPickerLogic.isSelectable(value, in: range, calendar: calendar)
        let date = value.date(in: calendar) ?? .now

        return Button {
            taps += 1
            selection = value
        } label: {
            Text(date, format: style.month(.abbreviated))
                .font(.body.weight(isCurrent ? .semibold : .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(foreground(isSelected: isSelected, isCurrent: isCurrent, isSelectable: isSelectable))
                .frame(maxWidth: .infinity, minHeight: cellHeight)
                .background {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(isSelected ? AnyShapeStyle(tint) : AnyShapeStyle(.fill.quaternary))
                        .opacity(isSelectable ? 1 : 0.4)
                }
                .overlay {
                    if isCurrent && !isSelected {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(tint, lineWidth: 1.5)
                    }
                }
                .contentShape(.rect(cornerRadius: cornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!isSelectable)
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: isSelected)
        .accessibilityLabel(Text(date, format: style.month(.wide).year()))
        .accessibilityValue(isCurrent ? Text("Current month") : Text(verbatim: ""))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func foreground(isSelected: Bool, isCurrent: Bool, isSelectable: Bool) -> AnyShapeStyle {
        if isSelected { return AnyShapeStyle(MonthYearPickerContrastingForeground(background: tint)) }
        if !isSelectable { return AnyShapeStyle(.tertiary) }
        return isCurrent ? AnyShapeStyle(tint) : AnyShapeStyle(.primary)
    }

    private var style: Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
    }

    private func firstDay(of year: Int) -> Date? {
        MonthYearPickerValue(year: year, month: MonthYearPickerLogic.months(in: year, calendar: calendar).first ?? 1).date(in: calendar)
    }
}

/// A year and a month of a ``MonthYearPicker``, in the calendar of its environment.
nonisolated struct MonthYearPickerValue: Hashable, Comparable, Sendable {
    /// The year, as the calendar counts it.
    var year: Int
    /// The month, from 1, as the calendar numbers it.
    var month: Int

    /// Creates a value from a year and a month.
    init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    /// Creates the value of the month that contains a date.
    init(containing date: Date, calendar: Calendar) {
        let components = calendar.dateComponents([.year, .month], from: date)
        self.init(year: components.year ?? 1, month: components.month ?? 1)
    }

    /// The first day of the month, or `nil` when the calendar has no such month.
    func date(in calendar: Calendar) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: 1))
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month)
    }
}

/// The rules of a ``MonthYearPicker`` that do not need a view.
nonisolated enum MonthYearPickerLogic {
    /// The months a year has in a calendar, in order: twelve in most, thirteen in a Hebrew leap year.
    static func months(in year: Int, calendar: Calendar) -> [Int] {
        guard let all = calendar.maximumRange(of: .month) else { return [] }
        return all.filter { month in
            let value = MonthYearPickerValue(year: year, month: month)
            guard let date = value.date(in: calendar) else { return false }
            return MonthYearPickerValue(containing: date, calendar: calendar) == value
        }
    }

    /// Whether a month exists in its year and lies in the range.
    static func isSelectable(_ value: MonthYearPickerValue, in range: ClosedRange<MonthYearPickerValue>?, calendar: Calendar) -> Bool {
        (range?.contains(value) ?? true) && months(in: value.year, calendar: calendar).contains(value.month)
    }

    /// Whether an arrow can move a value by `step` years.
    ///
    /// The year after the step has to have months, and the range a year in that direction, so
    /// a value that lies outside the range can always step back into it.
    static func canStep(from value: MonthYearPickerValue, by step: Int, in range: ClosedRange<MonthYearPickerValue>?, calendar: Calendar) -> Bool {
        guard !months(in: value.year + step, calendar: calendar).isEmpty else { return false }
        guard let range else { return true }
        return step > 0 ? value.year < range.upperBound.year : value.year > range.lowerBound.year
    }

    /// The value moved into the range, and then to the nearest month its year can pick.
    static func clamped(_ value: MonthYearPickerValue, to range: ClosedRange<MonthYearPickerValue>?, calendar: Calendar) -> MonthYearPickerValue {
        let inRange = range.map { min(max(value, $0.lowerBound), $0.upperBound) } ?? value
        let options = months(in: inRange.year, calendar: calendar).filter {
            isSelectable(MonthYearPickerValue(year: inRange.year, month: $0), in: range, calendar: calendar)
        }
        guard !options.contains(inRange.month),
              let nearest = options.min(by: { abs($0 - inRange.month) < abs($1 - inRange.month) })
        else { return inRange }
        return MonthYearPickerValue(year: inRange.year, month: nearest)
    }
}

/// White or black, whichever reads better over a color.
nonisolated struct MonthYearPickerContrastingForeground: ShapeStyle {
    /// The color the text sits on.
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct MonthYearPickerDemo: View {
    @State private var expiry: MonthYearPickerValue
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let range: ClosedRange<MonthYearPickerValue>

    init() {
        let calendar = Calendar.current
        let now = MonthYearPickerValue(containing: .now, calendar: calendar)
        let range = now...MonthYearPickerValue(year: now.year + 10, month: now.month)
        self.range = range
        _expiry = State(initialValue: MonthYearPickerLogic.clamped(MonthYearPickerValue(year: now.year, month: 11), to: range, calendar: calendar))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Add a Card")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("Choose the month your card expires.")
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 16) {
                    let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout())
                    layout {
                        Label("Expires", systemImage: "creditcard")
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        Text(expiry.date(in: calendar) ?? .now, format: Date.FormatStyle(calendar: calendar).month(.wide).year())
                            .font(.headline)
                            .contentTransition(.identity)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(.fill.tertiary, in: .rect(cornerRadius: 14, style: .continuous))
                    .accessibilityElement(children: .combine)

                    MonthYearPicker(selection: $expiry, in: range, tint: .indigo)
                }
                .padding(16)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 28, style: .continuous))
                .shadow(color: .black.opacity(0.08), radius: 20, y: 10)
            }
            .padding(20)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .background(Color(uiColor: .systemGroupedBackground))
        .animation(reduceMotion ? nil : .snappy, value: expiry)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                expiry = nextMonth(after: expiry)
            }
        }
    }

    private func nextMonth(after value: MonthYearPickerValue) -> MonthYearPickerValue {
        guard let date = value.date(in: calendar), let next = calendar.date(byAdding: .month, value: 1, to: date) else { return range.lowerBound }
        let month = MonthYearPickerValue(containing: next, calendar: calendar)
        return range.contains(month) ? month : range.lowerBound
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
    MonthYearPickerDemo()
}
