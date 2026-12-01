// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Charts
import SwiftUI

/// One step of a ``WaterfallChart``: a total the caller states, a change, or a total the chart
/// adds up.
nonisolated struct WaterfallChartStep: Equatable, Sendable {
    /// What a step does to the running total.
    nonisolated enum Kind: Equatable, Sendable {
        /// Sets the running total to ``WaterfallChartStep/value`` and draws it as a total.
        case start
        /// Adds ``WaterfallChartStep/value`` to the running total, as a floating bar.
        case change
        /// Draws the running total so far, from zero. ``WaterfallChartStep/value`` is ignored.
        case total
    }

    /// The name under the bar and read by VoiceOver.
    var title: LocalizedStringResource
    /// What the step does to the running total.
    var kind: Kind
    /// The amount of a start or a change. A value that is not finite counts as zero.
    var value: Double

    /// A step that sets the running total, like the revenue a bridge starts from.
    static func start(_ title: LocalizedStringResource, _ value: Double) -> Self {
        Self(title: title, kind: .start, value: value)
    }

    /// A step that adds `value` to the running total: an increase when positive, a decrease when
    /// negative.
    static func change(_ title: LocalizedStringResource, _ value: Double) -> Self {
        Self(title: title, kind: .change, value: value)
    }

    /// A step that shows the running total so far, like a gross or a net profit.
    static func total(_ title: LocalizedStringResource) -> Self {
        Self(title: title, kind: .total, value: 0)
    }
}

nonisolated struct WaterfallChartBar: Identifiable, Equatable, Sendable {
    nonisolated enum Kind: Equatable, Sendable { case increase, decrease, total }

    let id: Int
    let title: LocalizedStringResource
    let kind: Kind
    let start: Double
    let end: Double

    var change: Double { end - start }
    var runningTotal: Double { end }
}

nonisolated enum WaterfallChartLogic {
    nonisolated struct Span: Equatable, Sendable {
        let start: Double
        let end: Double
    }

    /// The bars of the steps, in order: a change floats from the running total before it, and a
    /// start or a total stands on zero.
    static func bars(for steps: [WaterfallChartStep]) -> [WaterfallChartBar] {
        var running = 0.0
        return steps.enumerated().map { index, step in
            let value = step.value.isFinite ? step.value : 0
            switch step.kind {
            case .start:
                running = value
                return WaterfallChartBar(id: index, title: step.title, kind: .total, start: 0, end: value)
            case .total:
                return WaterfallChartBar(id: index, title: step.title, kind: .total, start: 0, end: running)
            case .change:
                let start = running
                running += value
                return WaterfallChartBar(id: index, title: step.title, kind: value < 0 ? .decrease : .increase, start: start, end: running)
            }
        }
    }

    /// The values the chart shows: always zero, the lowest and the highest end of any bar, and
    /// `padding` of that span past the ends that are not zero, for the labels.
    static func domain(for bars: [WaterfallChartBar], padding: Double = 0.12) -> ClosedRange<Double> {
        let values = [0] + bars.map(\.start) + bars.map(\.end)
        let low = values.min() ?? 0
        let high = values.max() ?? 0
        guard high > low else { return 0...1 }
        let room = (high - low) * max(padding, 0)
        return (low < 0 ? low - room : low)...(high > 0 ? high + room : high)
    }

    /// The two ends of a bar while it grows from its start: a point at a `progress` of 0 and the
    /// whole bar at 1.
    static func span(of bar: WaterfallChartBar, progress: Double) -> Span {
        Span(start: bar.start, end: bar.start + bar.change * min(max(progress, 0), 1))
    }

    /// A value with a minus sign when it is negative, so every label uses the same glyph.
    static func amount(_ value: Double, format: (Double) -> String) -> String {
        value < 0 ? "−" + format(-value) : format(value)
    }

    /// The text on a bar: the signed change of a change, and the value of a total.
    static func label(of bar: WaterfallChartBar, format: (Double) -> String) -> String {
        guard bar.kind != .total else { return amount(bar.end, format: format) }
        return bar.change > 0 ? "+" + format(bar.change) : amount(bar.change, format: format)
    }

    /// The bar whose slot holds `x`, the value on the horizontal axis where bar `i` sits at `i`.
    static func index(atX x: Double, count: Int) -> Int? {
        guard count > 0, x.isFinite, x >= -0.5, x <= Double(count) - 0.5 else { return nil }
        return min(max(Int(x.rounded()), 0), count - 1)
    }

    /// The center of the callout: over the bar, but never past either end of the plot.
    static func calloutX(at x: CGFloat, width: CGFloat, in plot: ClosedRange<CGFloat>) -> CGFloat {
        let half = max(width, 0) / 2
        guard plot.upperBound - plot.lowerBound > half * 2 else { return (plot.lowerBound + plot.upperBound) / 2 }
        return min(max(x, plot.lowerBound + half), plot.upperBound - half)
    }
}

/// A waterfall, or bridge, chart: how a starting total turns into a closing one, step by step.
///
/// A start and a total stand on zero. Each change floats from where the bar before it ended, green
/// when it adds and red when it takes away, with a thin line joining the two. Every bar is
/// labelled with its signed value, and a dashed line marks zero when the total goes below it.
/// Tapping a bar shows the running total at that point in a callout above the plot, with a dashed
/// line at its level, and dims the other bars; tapping it again clears it.
///
/// The bars grow from their start one after another when the chart appears and when the steps
/// change. With Reduce Motion they fade in together. The chart reads from left to right in a
/// right-to-left layout too, as accounts do. The names and values in the chart stop growing at the
/// large text size so the columns keep their place, and the callout grows with the text. VoiceOver
/// reads each bar as its name, its change and the running total.
struct WaterfallChart: View {
    /// The steps, from left to right. Begin with ``WaterfallChartStep/start(_:_:)`` and end with
    /// ``WaterfallChartStep/total(_:)``; a total in between draws a subtotal.
    let steps: [WaterfallChartStep]
    /// The color of the bars that add to the running total.
    var increaseColor: Color = .green
    /// The color of the bars that take away from it.
    var decreaseColor: Color = .red
    /// The color of the starts and the totals.
    var totalColor: Color = .blue
    /// Turns a value, never negative, into the text of the labels, the callout and VoiceOver. The
    /// chart adds the sign.
    var format: (Double) -> String = { $0.formatted(.number.precision(.fractionLength(0))) }

    @State private var grownCount = 0
    @State private var selectedIndex: Int?
    @State private var calloutSize = CGSize.zero
    private let barHalfWidth = 0.32
    private let dimmedOpacity = 0.35
    private let labelSizeLimit = DynamicTypeSize.large
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @ScaledMetric(relativeTo: .title3) private var calloutHeadroom = 64.0

    var body: some View {
        let bars = WaterfallChartLogic.bars(for: steps)
        let selected = selectedIndex.flatMap { bars.indices.contains($0) ? bars[$0] : nil }

        VStack(spacing: 6) {
            chart(of: bars, selected: selected)

            HStack(alignment: .top, spacing: 0) {
                ForEach(bars) { bar in
                    Text(bar.title)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 1)
                        .frame(maxWidth: .infinity)
                }
            }
            .dynamicTypeSize(...labelSizeLimit)
            .accessibilityHidden(true)
        }
        .environment(\.layoutDirection, .leftToRight)
        .sensoryFeedback(.selection, trigger: selectedIndex)
        .onChange(of: steps) {
            selectedIndex = nil
            var reset = Transaction()
            reset.disablesAnimations = true
            withTransaction(reset) { grownCount = 0 }
        }
        .task(id: steps) {
            guard !reduceMotion else {
                withAnimation(.easeOut(duration: 0.5)) { grownCount = steps.count }
                return
            }
            for index in steps.indices {
                withAnimation(.spring(duration: 0.5, bounce: 0.2)) { grownCount = index + 1 }
                try? await Task.sleep(for: .seconds(0.14))
                guard !Task.isCancelled else { return }
            }
        }
    }

    private func chart(of bars: [WaterfallChartBar], selected: WaterfallChartBar?) -> some View {
        Chart {
            if bars.contains(where: { min($0.start, $0.end) < 0 }) {
                RuleMark(y: .value("Zero", 0))
                    .foregroundStyle(Color.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    .accessibilityHidden(true)
            }

            if let selected {
                RuleMark(y: .value("Running total", selected.runningTotal))
                    .foregroundStyle(color(of: selected))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    .accessibilityHidden(true)
            }

            ForEach(bars) { bar in
                marks(of: bar, isLast: bar.id == bars.count - 1, selected: selected)
            }
        }
        .chartXScale(domain: -0.5...(Double(max(bars.count, 1)) - 0.5))
        .chartYScale(domain: WaterfallChartLogic.domain(for: bars), range: .plotDimension(endPadding: calloutHeadroom))
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine()
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle()
                    .fill(.clear)
                    .contentShape(.rect)
                    .onTapGesture { location in
                        guard let plotFrame = proxy.plotFrame else { return }
                        let x: Double? = proxy.value(atX: location.x - geometry[plotFrame].minX)
                        let index = x.flatMap { WaterfallChartLogic.index(atX: $0, count: bars.count) }
                        selectedIndex = index == selectedIndex ? nil : index
                    }
                    .accessibilityHidden(true)

                if let selected, let plotFrame = proxy.plotFrame, let x = proxy.position(forX: Double(selected.id)) {
                    let plot = geometry[plotFrame]
                    callout(for: selected)
                        .environment(\.layoutDirection, layoutDirection)
                        .fixedSize()
                        .onGeometryChange(for: CGSize.self) { $0.size } action: { calloutSize = $0 }
                        .position(
                            x: WaterfallChartLogic.calloutX(at: plot.minX + x, width: calloutSize.width, in: plot.minX...plot.maxX),
                            y: plot.minY + calloutSize.height / 2
                        )
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    @ChartContentBuilder
    private func marks(of bar: WaterfallChartBar, isLast: Bool, selected: WaterfallChartBar?) -> some ChartContent {
        let x = Double(bar.id)
        let isGrown = bar.id < grownCount
        let span = WaterfallChartLogic.span(of: bar, progress: reduceMotion || isGrown ? 1 : 0)
        let emphasis = selected == nil || selected?.id == bar.id ? 1 : dimmedOpacity
        let opacity = isGrown ? emphasis : 0
        let labelStyle: HierarchicalShapeStyle = bar.kind == .total ? .primary : .secondary
        let labelPosition: AnnotationPosition = bar.end < bar.start ? .bottom : .top

        RectangleMark(
            xStart: .value("Step", x - barHalfWidth),
            xEnd: .value("Step", x + barHalfWidth),
            yStart: .value("From", span.start),
            yEnd: .value("To", span.end)
        )
        .foregroundStyle(color(of: bar).gradient)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .opacity(opacity)
        .annotation(position: labelPosition, spacing: 3) {
            Text(WaterfallChartLogic.label(of: bar, format: format))
                .font(.caption2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(labelStyle)
                .opacity(opacity)
                .dynamicTypeSize(...labelSizeLimit)
        }
        .accessibilityLabel(Text(bar.title))
        .accessibilityValue(valueDescription(of: bar))

        if !isLast {
            let connectorOpacity = bar.id + 1 < grownCount ? (selected == nil ? 1 : dimmedOpacity) : 0
            RuleMark(
                xStart: .value("Step", x + barHalfWidth),
                xEnd: .value("Step", x + 1 - barHalfWidth),
                y: .value("Running total", bar.end)
            )
            .foregroundStyle(Color.secondary)
            .lineStyle(StrokeStyle(lineWidth: 1))
            .opacity(connectorOpacity)
            .accessibilityHidden(true)
        }
    }

    private func color(of bar: WaterfallChartBar) -> Color {
        switch bar.kind {
        case .increase: increaseColor
        case .decrease: decreaseColor
        case .total: totalColor
        }
    }

    private func valueDescription(of bar: WaterfallChartBar) -> Text {
        let total = WaterfallChartLogic.amount(bar.runningTotal, format: format)
        guard bar.kind != .total else { return Text("Running total \(total)") }
        return Text("\(WaterfallChartLogic.label(of: bar, format: format)), running total \(total)")
    }

    private func callout(for bar: WaterfallChartBar) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(bar.title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(WaterfallChartLogic.amount(bar.runningTotal, format: format))
                    .font(.title3.bold())
                if bar.kind != .total {
                    Text(WaterfallChartLogic.label(of: bar, format: format))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .monospacedDigit()
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.separator) }
    }
}

// MARK: - Demo

struct WaterfallChartDemo: View {
    @State private var quarter = 0
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let quarters: [(name: LocalizedStringResource, steps: [WaterfallChartStep])] = [
        ("Q1", Self.steps(revenue: 820_000, costOfSales: -310_000, operating: -262_000, other: 35_000, tax: -64_000)),
        ("Q2", Self.steps(revenue: 940_000, costOfSales: -352_000, operating: -276_000, other: 18_000, tax: -83_000)),
        ("Q3", Self.steps(revenue: 610_000, costOfSales: -298_000, operating: -390_000, other: 14_000, tax: 8_000)),
        ("Q4", Self.steps(revenue: 1_080_000, costOfSales: -402_000, operating: -310_000, other: 42_000, tax: -102_000)),
    ]

    private static func steps(revenue: Double, costOfSales: Double, operating: Double, other: Double, tax: Double) -> [WaterfallChartStep] {
        [
            .start("Revenue", revenue),
            .change("Cost of sales", costOfSales),
            .total("Gross profit"),
            .change("Running costs", operating),
            .change("Other income", other),
            .change("Tax", tax),
            .total("Net profit"),
        ]
    }

    private var steps: [WaterfallChartStep] { quarters[quarter].steps }
    private var revenue: Double { steps.first?.value ?? 0 }
    private var netProfit: Double { WaterfallChartLogic.bars(for: steps).last?.runningTotal ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Net profit")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(netProfit, format: .currency(code: "USD").precision(.fractionLength(0)))
                    .font(.largeTitle.bold())
                    .monospacedDigit()
                    .contentTransition(.numericText(value: netProfit))
                Text("\(revenue > 0 ? netProfit / revenue : 0, format: .percent.precision(.fractionLength(1))) of revenue")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .animation(.snappy, value: quarter)
            .accessibilityElement(children: .combine)

            Picker("Quarter", selection: $quarter) {
                ForEach(quarters.indices, id: \.self) { index in
                    Text(quarters[index].name).tag(index)
                }
            }
            .pickerStyle(.segmented)

            WaterfallChart(steps: steps, format: { $0.formatted(.currency(code: "USD").notation(.compactName)) })
                .frame(minHeight: 320, maxHeight: 440)

            Text("Tap a bar to see the running total.")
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
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(2.2))
                guard !Task.isCancelled, isAutoPlaying else { return }
                quarter = (quarter + 1) % quarters.count
            }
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
    WaterfallChartDemo()
}
