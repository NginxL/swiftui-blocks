// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Charts
import SwiftUI

/// A stage of sleep, drawn on its own row of the chart.
nonisolated enum SleepStagesChartStage: String, CaseIterable, Identifiable, Sendable {
    case awake, rem, core, deep

    var id: Self { self }

    /// The name shown on the row, in the header and in the legend.
    var title: LocalizedStringResource {
        switch self {
        case .awake: "Awake"
        case .rem: "REM"
        case .core: "Core"
        case .deep: "Deep"
        }
    }

    /// The color of the blocks of this stage.
    var color: Color {
        switch self {
        case .awake: .orange
        case .rem: .cyan
        case .core: .blue
        case .deep: .indigo
        }
    }
}

/// A stretch of the night spent in one stage.
nonisolated struct SleepStagesChartSegment: Identifiable, Hashable, Sendable {
    /// The stage slept in.
    var stage: SleepStagesChartStage
    /// When the stretch begins.
    var start: Date
    /// When the stretch ends, after `start`.
    var end: Date

    var id: Date { start }
    var duration: TimeInterval { end.timeIntervalSince(start) }
}

/// Something in the input that the chart has to correct before drawing it.
nonisolated enum SleepStagesChartIssue: Hashable, Sendable {
    /// A block that ends at or before its start. It is not drawn.
    case empty(SleepStagesChartSegment)
    /// A block that starts before the one before it ends. The later one is drawn from that end.
    case overlap(SleepStagesChartSegment, SleepStagesChartSegment)
    /// Time with no stage between two blocks. It is left blank, with no connector across it.
    case gap(Range<Date>)
}

/// The arithmetic behind the chart: totals, the block at a time and checks of the input.
nonisolated enum SleepStagesChartLogic {
    /// The blocks as the chart draws them: in order of time, without the empty ones, and each one
    /// starting no earlier than the end of the one before it.
    static func normalized(_ segments: [SleepStagesChartSegment]) -> [SleepStagesChartSegment] {
        var night: [SleepStagesChartSegment] = []
        for segment in segments.sorted(by: { $0.start < $1.start }) {
            var trimmed = segment
            if let previous = night.last { trimmed.start = max(trimmed.start, previous.end) }
            if trimmed.end > trimmed.start { night.append(trimmed) }
        }
        return night
    }

    /// What is wrong with the input, in order of time. A night whose blocks follow one another
    /// without gaps or overlaps has none, in whatever order they come.
    static func issues(in segments: [SleepStagesChartSegment]) -> [SleepStagesChartIssue] {
        var issues: [SleepStagesChartIssue] = []
        var previous: SleepStagesChartSegment?
        for segment in segments.sorted(by: { $0.start < $1.start }) {
            guard segment.end > segment.start else {
                issues.append(.empty(segment))
                continue
            }
            if let last = previous {
                if segment.start < last.end {
                    issues.append(.overlap(last, segment))
                } else if segment.start > last.end {
                    issues.append(.gap(last.end..<segment.start))
                }
            }
            if segment.end > previous?.end ?? .distantPast { previous = segment }
        }
        return issues
    }

    /// The time spent in each stage, in seconds, with every stage present.
    static func totals(of segments: [SleepStagesChartSegment]) -> [SleepStagesChartStage: TimeInterval] {
        var totals = Dictionary(uniqueKeysWithValues: SleepStagesChartStage.allCases.map { ($0, TimeInterval.zero) })
        for segment in normalized(segments) { totals[segment.stage, default: 0] += segment.duration }
        return totals
    }

    /// The time spent in every stage but awake, in seconds.
    static func timeAsleep(in segments: [SleepStagesChartSegment]) -> TimeInterval {
        totals(of: segments).filter { $0.key != .awake }.values.reduce(0, +)
    }

    /// The block a time falls in, or the nearest one when it falls before, after or between them.
    static func segment(at date: Date, in segments: [SleepStagesChartSegment]) -> SleepStagesChartSegment? {
        let night = normalized(segments)
        if let block = night.first(where: { $0.start <= date && date < $0.end }) { return block }
        return night.min { distance(from: date, to: $0) < distance(from: date, to: $1) }
    }

    /// The hours between two labels of the time axis, so that a night shows five labels at most.
    static func hourStride(for duration: TimeInterval) -> Int {
        max(1, Int((duration / 3_600 / 5).rounded(.up)))
    }

    private static func distance(from date: Date, to segment: SleepStagesChartSegment) -> TimeInterval {
        max(segment.start.timeIntervalSince(date), date.timeIntervalSince(segment.end), 0)
    }
}

/// A hypnogram of one night: a block for each stretch of sleep on the row of its stage, joined
/// to the next by a thin line, over a time axis in hours.
///
/// A header above shows the time asleep, and a legend below the total of each stage. Dragging
/// across the chart selects the block under the finger, and the header shows its stage, length and
/// times until the finger lifts. The blocks are drawn in from left to right when the chart
/// appears, and fade in with Reduce Motion. The chart stays left to right in a right-to-left
/// layout, as a time axis does. Its labels stop growing at the `xxLarge` text size so the hours
/// keep apart, while the header and the legend keep scaling. VoiceOver reads the header and the
/// legend as a summary, and each block as its stage and interval.
///
/// The blocks are drawn in order of time. A block that starts before the previous one ends is
/// drawn from that end, an empty one is left out, and a gap stays blank. Call
/// ``SleepStagesChartLogic/issues(in:)`` to find them in your data.
struct SleepStagesChart: View {
    /// The stretches of the night, in any order.
    let segments: [SleepStagesChartSegment]
    /// The block being read, or nil. The chart writes it while a finger is on it and clears it when
    /// the finger lifts. Setting it from outside highlights that block.
    @Binding var selection: SleepStagesChartSegment?

    @State private var touchedDate: Date?
    @State private var isRevealed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let chartHeight = 200.0
    @ScaledMetric(relativeTo: .subheadline) private var swatchSize = 10.0
    private let cornerRadius = 3.0

    var body: some View {
        let night = SleepStagesChartLogic.normalized(segments)
        let totals = SleepStagesChartLogic.totals(of: night)

        VStack(alignment: .leading, spacing: 20) {
            header(night: night)
            chart(night: night)
                .frame(height: chartHeight)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            legend(totals: totals)
        }
    }

    private func header(night: [SleepStagesChartSegment]) -> some View {
        let asleep = SleepStagesChartLogic.timeAsleep(in: night)

        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                if let selection {
                    swatch(selection.stage)
                    Text(selection.stage.title)
                } else {
                    Text("Time Asleep")
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .transaction { $0.animation = nil }

            Text(Self.length(selection?.duration ?? asleep))
                .font(.largeTitle.bold())
                .contentTransition(.numericText())

            if let first = selection ?? night.first, let last = selection ?? night.last {
                Text("\(first.start, format: Self.clock) – \(last.end, format: Self.clock)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2, reservesSpace: dynamicTypeSize.isAccessibilitySize)
                    .transaction { $0.animation = nil }
            }
        }
        .monospacedDigit()
        .animation(.snappy, value: selection)
        .accessibilityElement(children: .combine)
    }

    private func chart(night: [SleepStagesChartSegment]) -> some View {
        let stride = SleepStagesChartLogic.hourStride(for: (night.last?.end ?? .now).timeIntervalSince(night.first?.start ?? .now))
        let reveal = isRevealed || reduceMotion ? 1.0 : 0
        let halfHeight = 0.3

        return Chart {
            ForEach(Array(zip(night, night.dropFirst())), id: \.0.id) { block, next in
                if block.end == next.start {
                    RuleMark(x: .value("Time", block.end), yStart: .value("Stage", Self.row(of: block.stage)), yEnd: .value("Stage", Self.row(of: next.stage)))
                        .foregroundStyle(Color.secondary.opacity(selection == nil ? 0.6 : 0.25))
                        .lineStyle(StrokeStyle(lineWidth: 1))
                        .accessibilityHidden(true)
                }
            }

            ForEach(night) { block in
                RectangleMark(
                    xStart: .value("Start", block.start),
                    xEnd: .value("End", block.end),
                    yStart: .value("Stage", Self.row(of: block.stage) - halfHeight),
                    yEnd: .value("Stage", Self.row(of: block.stage) + halfHeight)
                )
                .foregroundStyle(block.stage.color.gradient)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .opacity(selection == nil || selection?.id == block.id ? 1 : 0.3)
                .accessibilityLabel(Text(block.stage.title))
                .accessibilityValue(Text("\(block.start, format: Self.clock) to \(block.end, format: Self.clock), \(Self.length(block.duration, width: .wide))"))
            }
        }
        .chartYScale(domain: -0.5...(Double(SleepStagesChartStage.allCases.count) - 0.5))
        .chartXScale(domain: (night.first?.start ?? .now)...(night.last?.end ?? .now))
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: stride)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                AxisValueLabel(format: .dateTime.hour())
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: SleepStagesChartStage.allCases.map { Self.row(of: $0) }) { value in
                if let row = value.as(Double.self), let stage = Self.stage(atRow: row) {
                    AxisValueLabel { Text(stage.title) }
                }
            }
        }
        .chartPlotStyle { plot in
            plot.mask(alignment: .leading) {
                Rectangle().scaleEffect(x: reveal, anchor: .leading)
            }
        }
        .opacity(reduceMotion && !isRevealed ? 0 : 1)
        .chartXSelection(value: $touchedDate)
        .onChange(of: touchedDate) { _, date in
            selection = date.flatMap { SleepStagesChartLogic.segment(at: $0, in: segments) }
        }
        .sensoryFeedback(.selection, trigger: touchedDate.flatMap { SleepStagesChartLogic.segment(at: $0, in: night)?.id })
        .environment(\.layoutDirection, .leftToRight)
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.5) : .easeInOut(duration: 1.2)) {
                isRevealed = true
            }
        }
    }

    private func legend(totals: [SleepStagesChartStage: TimeInterval]) -> some View {
        let columns = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        let rows = Swift.stride(from: 0, to: SleepStagesChartStage.allCases.count, by: columns).map {
            Array(SleepStagesChartStage.allCases[$0..<min($0 + columns, SleepStagesChartStage.allCases.count)])
        }

        return Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
            ForEach(rows, id: \.self) { row in
                GridRow {
                    ForEach(row) { stage in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            swatch(stage)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(stage.title)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(Self.length(totals[stage] ?? 0))
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private func swatch(_ stage: SleepStagesChartStage) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(stage.color.gradient)
            .frame(width: swatchSize, height: swatchSize)
            .accessibilityHidden(true)
    }

    private static let clock = Date.FormatStyle.dateTime.hour().minute()

    private static func row(of stage: SleepStagesChartStage) -> Double {
        Double(SleepStagesChartStage.allCases.count - 1 - (SleepStagesChartStage.allCases.firstIndex(of: stage) ?? 0))
    }

    private static func stage(atRow row: Double) -> SleepStagesChartStage? {
        SleepStagesChartStage.allCases.first { Self.row(of: $0) == row }
    }

    private static func length(_ seconds: TimeInterval, width: Duration.UnitsFormatStyle.UnitWidth = .abbreviated) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: width))
    }
}

// MARK: - Demo

struct SleepStagesChartDemo: View {
    @State private var selection: SleepStagesChartSegment?
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let night: [SleepStagesChartSegment] = {
        let bedtime = Calendar.current.startOfDay(for: .now).addingTimeInterval(-50 * 60)
        let stretches: [(SleepStagesChartStage, Double)] = [
            (.awake, 6), (.core, 22), (.deep, 38), (.core, 18), (.rem, 14), (.awake, 2), (.core, 30), (.deep, 28),
            (.core, 20), (.rem, 26), (.core, 34), (.deep, 12), (.core, 24), (.rem, 32), (.awake, 4), (.core, 36),
            (.rem, 38), (.core, 22), (.awake, 3), (.rem, 30), (.core, 24), (.awake, 12),
        ]
        var start = bedtime
        return stretches.map { stage, minutes in
            let end = start.addingTimeInterval(minutes * 60)
            defer { start = end }
            return SleepStagesChartSegment(stage: stage, start: start, end: end)
        }
    }()

    var body: some View {
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .onChange(of: isAutoPlaying) { selection = nil }
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            let blocks = [2, 9, 13, 16]
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                selection = step < blocks.count ? night[blocks[step]] : nil
                step = (step + 1) % (blocks.count + 1)
            }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Sleep", systemImage: "bed.double.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.indigo)

            SleepStagesChart(segments: night, selection: $selection)

            Text("Drag across the chart to read a stage.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 24))
        .padding(16)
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
    SleepStagesChartDemo()
}
