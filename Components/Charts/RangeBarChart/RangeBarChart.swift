// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Charts
import SwiftUI

nonisolated struct RangeBarChartEntry: Identifiable, Hashable, Sendable {
    var date: Date
    var low: Double
    var high: Double
    var average: Double

    var id: Date { date }
}

nonisolated enum RangeBarChartLogic {
    /// The values the chart shows: from the lowest low to the highest high, with `padding` of that
    /// span added at both ends. A flat set gets one unit on each side, and an empty one `0...1`.
    static func domain(for entries: [RangeBarChartEntry], padding: Double = 0.12) -> ClosedRange<Double> {
        let values = entries.flatMap { [$0.low, $0.high] }.filter(\.isFinite)
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        guard high > low else { return (low - 1)...(high + 1) }
        let room = (high - low) * max(padding, 0)
        return (low - room)...(high + room)
    }

    /// The entry of the day a date falls on, or else the one whose day is closest to it.
    static func nearest(to date: Date, in entries: [RangeBarChartEntry], calendar: Calendar = .current) -> RangeBarChartEntry? {
        if let sameDay = entries.first(where: { calendar.isDate($0.date, inSameDayAs: date) }) { return sameDay }
        return entries.min { abs(middle(of: $0.date, calendar).timeIntervalSince(date)) < abs(middle(of: $1.date, calendar).timeIntervalSince(date)) }
    }

    /// The entry with the date of `selection`, so the chart reads the newest values of that day, or
    /// `selection` itself when no entry has its date any more.
    static func current(_ selection: RangeBarChartEntry, in entries: [RangeBarChartEntry]) -> RangeBarChartEntry {
        entries.first { $0.id == selection.id } ?? selection
    }

    /// The middle of the day of a date, where its bar is drawn.
    static func middle(of date: Date, _ calendar: Calendar = .current) -> Date {
        calendar.dateInterval(of: .day, for: date).map { $0.start.addingTimeInterval($0.duration / 2) } ?? date
    }

    /// The two ends of a bar while it grows from its middle: a point at a `progress` of 0 and the
    /// whole range at 1. It is never shorter than `minimum`, so a day with one value still shows.
    static func span(of entry: RangeBarChartEntry, progress: Double, minimum: Double) -> ClosedRange<Double> {
        let low = min(entry.low, entry.high)
        let high = max(entry.low, entry.high)
        let middle = (low + high) / 2
        let half = max((high - low) * progress, minimum) / 2
        return (middle - half)...(middle + half)
    }

    /// Where the average marker sits while its bar grows: in the middle at a `progress` of 0, and
    /// on the average at 1.
    static func marker(of entry: RangeBarChartEntry, progress: Double) -> Double {
        let middle = (entry.low + entry.high) / 2
        return middle + (entry.average - middle) * progress
    }

    /// The center of the callout: over the bar, but never past either end of the plot.
    static func calloutX(at x: CGFloat, width: CGFloat, in plot: ClosedRange<CGFloat>) -> CGFloat {
        let half = max(width, 0) / 2
        guard plot.upperBound - plot.lowerBound > half * 2 else { return (plot.lowerBound + plot.upperBound) / 2 }
        return min(max(x, plot.lowerBound + half), plot.upperBound - half)
    }
}

/// A chart of daily ranges, like a heart rate: a capsule from the lowest to the highest value of
/// each day, with a marker on its average.
///
/// A tap or a drag selects the day under the finger: a rule and a callout above the plot show its
/// range and average, and the other days dim. A tap on the selected day clears it. Inside a scroll
/// view, a vertical swipe that starts on the chart still scrolls. The vertical axis fits the data
/// with some room at both ends. The capsules grow from their middle when the
/// chart appears, and only fade in with Reduce Motion. VoiceOver reads each day with its lowest,
/// highest and average values.
struct RangeBarChart: View {
    /// The days to draw, one capsule each. Two entries on the same day share its place.
    let entries: [RangeBarChartEntry]
    /// The day being read, or nil. The chart writes it when touched and keeps it after the finger
    /// lifts, and setting it from outside selects that day. It is matched by its date, so the chart
    /// shows the newest values of that day when `entries` change.
    @Binding var selection: RangeBarChartEntry?
    /// The color of the capsules and of the ring of the average marker.
    var tint: Color = .pink
    /// The unit written after the values in the callout and read by VoiceOver, like `"BPM"`.
    var unit: LocalizedStringResource?
    /// Turns a value into the text of the callout and of VoiceOver.
    var format: (Double) -> String = { $0.formatted(.number.precision(.fractionLength(0))) }

    @State private var touchedDate: Date?
    @State private var tapLocation: CGPoint?
    @State private var clearsOnLift = false
    @State private var touchSelections = 0
    @State private var isRevealed = false
    @State private var calloutSize = CGSize.zero
    private let markerSize = 9.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @ScaledMetric(relativeTo: .title3) private var calloutHeadroom = 86.0

    var body: some View {
        let domain = RangeBarChartLogic.domain(for: entries)
        let minimumSpan = (domain.upperBound - domain.lowerBound) * 0.02
        let progress = isRevealed || reduceMotion ? 1.0 : 0
        let selected = selection.map { RangeBarChartLogic.current($0, in: entries) }

        Chart {
            if let selected {
                RuleMark(x: .value("Selected", selected.date, unit: .day))
                    .foregroundStyle(Color.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .accessibilityHidden(true)
            }

            ForEach(entries) { entry in
                let span = RangeBarChartLogic.span(of: entry, progress: progress, minimum: minimumSpan)
                let opacity = (isRevealed ? 1 : 0) * (selected == nil || selected?.id == entry.id ? 1 : 0.3)

                BarMark(
                    x: .value("Day", entry.date, unit: .day),
                    yStart: .value("Lowest", span.lowerBound),
                    yEnd: .value("Highest", span.upperBound),
                    width: .ratio(0.42)
                )
                .foregroundStyle(tint.gradient)
                .clipShape(Capsule())
                .opacity(opacity)
                .accessibilityLabel(entry.date.formatted(.dateTime.weekday(.wide).month().day()))
                .accessibilityValue(valueDescription(of: entry))

                PointMark(
                    x: .value("Day", entry.date, unit: .day),
                    y: .value("Average", RangeBarChartLogic.marker(of: entry, progress: progress))
                )
                .symbol {
                    Circle()
                        .fill(.background)
                        .stroke(tint, lineWidth: 2.5)
                        .frame(width: markerSize, height: markerSize)
                }
                .opacity(opacity)
                .accessibilityHidden(true)
            }
        }
        .chartYScale(domain: domain, range: .plotDimension(endPadding: calloutHeadroom))
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { _ in
                AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
            }
        }
        .chartXSelection(value: $touchedDate)
        .onChange(of: touchedDate) { old, new in select(from: old, to: new) }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Color.clear
                    .onChange(of: tapLocation) { _, location in
                        guard let location, let plotFrame = proxy.plotFrame else { return }
                        tapLocation = nil
                        if let date: Date = proxy.value(atX: location.x - geometry[plotFrame].minX) { tap(at: date) }
                    }
                if let selected, let plotFrame = proxy.plotFrame,
                   let day = Calendar.current.dateInterval(of: .day, for: selected.date),
                   let start = proxy.position(forX: day.start), let end = proxy.position(forX: day.end) {
                    let plot = geometry[plotFrame]
                    callout(for: selected)
                        .environment(\.layoutDirection, layoutDirection)
                        .fixedSize()
                        .onGeometryChange(for: CGSize.self) { $0.size } action: { calloutSize = $0 }
                        .position(
                            x: RangeBarChartLogic.calloutX(at: plot.minX + (start + end) / 2, width: calloutSize.width, in: plot.minX...plot.maxX),
                            y: plot.minY + calloutSize.height / 2
                        )
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            // The chart reports screen points, which a right-to-left layout would mirror.
            .environment(\.layoutDirection, .leftToRight)
            .allowsHitTesting(false)
        }
        // The default selection gesture yields to scrolling but ignores a quick tap, which this adds.
        .simultaneousGesture(SpatialTapGesture().onEnded { if touchedDate == nil { tapLocation = $0.location } })
        .sensoryFeedback(.selection, trigger: touchSelections)
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.5) : .spring(duration: 0.9, bounce: 0.25)) {
                isRevealed = true
            }
        }
    }

    private func select(from old: Date?, to new: Date?) {
        guard let new else {
            if clearsOnLift { touch(nil) }
            clearsOnLift = false
            return
        }
        guard let entry = RangeBarChartLogic.nearest(to: new, in: entries) else { return }
        if old == nil { clearsOnLift = entry.id == selection?.id }
        if entry.id != selection?.id {
            touch(entry)
            clearsOnLift = false
        }
    }

    private func tap(at date: Date) {
        guard let entry = RangeBarChartLogic.nearest(to: date, in: entries) else { return }
        touch(entry.id == selection?.id ? nil : entry)
    }

    private func touch(_ entry: RangeBarChartEntry?) {
        selection = entry
        touchSelections += 1
    }

    private func valueDescription(of entry: RangeBarChartEntry) -> Text {
        let unitText = unit.map { Text($0) } ?? Text(verbatim: "")
        return Text("\(format(entry.low)) to \(format(entry.high)) \(unitText), average \(format(entry.average))")
    }

    private func callout(for entry: RangeBarChartEntry) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.date, format: .dateTime.weekday(.wide).month().day())
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(verbatim: "\(format(entry.low))–\(format(entry.high))")
                    .font(.title3.bold())
                if let unit {
                    Text(unit)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            Text("Average \(format(entry.average))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .monospacedDigit()
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.separator) }
    }
}

// MARK: - Demo

struct RangeBarChartDemo: View {
    @State private var selection: RangeBarChartEntry?
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let entries: [RangeBarChartEntry] = {
        let today = Calendar.current.startOfDay(for: .now)
        let days: [(low: Double, high: Double, average: Double)] = [
            (54, 138, 76), (58, 121, 72), (51, 152, 84), (56, 117, 70), (60, 163, 88), (49, 144, 79), (55, 128, 74),
        ]
        return days.enumerated().compactMap { index, day in
            Calendar.current.date(byAdding: .day, value: index - days.count + 1, to: today).map {
                RangeBarChartEntry(date: $0, low: day.low, high: day.high, average: day.average)
            }
        }
    }()

    private var weekLow: Double { entries.map(\.low).min() ?? 0 }
    private var weekHigh: Double { entries.map(\.high).max() ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label {
                Text("Heart Rate")
            } icon: {
                Image(systemName: "heart.fill")
                    .accessibilityHidden(true)
            }
            .font(.subheadline.weight(.semibold))
                .foregroundStyle(.pink)

            header

            RangeBarChart(entries: entries, selection: $selection, unit: "BPM")
                .frame(minHeight: 300, maxHeight: 420)

            Text("Tap or drag across the chart to read a day.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 24))
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            let days = [4, 1, 6, 2]
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                selection = step < days.count ? entries[days[step]] : nil
                step = (step + 1) % (days.count + 1)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("RANGE")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: "\(Int(selection?.low ?? weekLow))–\(Int(selection?.high ?? weekHigh))")
                    .font(.largeTitle.bold())
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("BPM")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            Group {
                if let selection {
                    Text(selection.date, format: .dateTime.weekday(.wide).month().day())
                } else if let first = entries.first, let last = entries.last {
                    Text((first.date..<last.date).formatted(.interval.month(.abbreviated).day()))
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .animation(.snappy, value: selection)
        .accessibilityElement(children: .combine)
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
    RangeBarChartDemo()
}
