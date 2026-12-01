// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// One step of a ``FunnelChart``.
struct FunnelChartStage: Identifiable, Equatable {
    /// What tells the stage apart, and what ``FunnelChart/selection`` holds. Unique in a chart.
    let id: String
    /// The name shown on the stage and read by VoiceOver.
    let title: LocalizedStringResource
    /// How many reached this stage. Zero, negative and non-finite values count as zero and keep
    /// the minimum width.
    let value: Double
}

/// A conversion funnel: stacked trapezoids that narrow from the first stage to the last in
/// proportion to their values.
///
/// Each stage shows its name, its count and its share of the first stage, and a chip between two
/// stages gives the drop from one to the next, or the rise when a stage is larger than the one
/// before. The widest stage fills the chart and a stage too small to see keeps
/// ``minimumStageWidth``. A label goes inside its stage when it fits there, and beside it
/// otherwise; at accessibility text sizes it sits above its stage. Tapping a stage selects it and
/// dims the others, and tapping it again clears the selection.
///
/// The stages grow in from the top one after another, and change shape when the values change.
/// With Reduce Motion they fade in one after another and change at once. In a right-to-left
/// layout the funnel stays centered and the labels beside it move to its left. VoiceOver reads
/// each stage with its count, its share and the change from the previous one.
struct FunnelChart: View {
    /// The stages, from the top of the funnel.
    let stages: [FunnelChartStage]
    /// The id of the selected stage, or `nil`. An id that is not in ``stages`` dims nothing.
    @Binding var selection: String?
    /// The fill of the stages. The text over it is white or black, whichever reads better.
    var tint: Color = .indigo
    /// The narrowest a stage is drawn, in points, so that the last stages stay visible.
    var minimumStageWidth: CGFloat = 56

    @State private var chartWidth: CGFloat = 0
    @State private var revealedCount = 0
    @ScaledMetric(relativeTo: .subheadline) private var stageHeight: CGFloat = 72
    @ScaledMetric(relativeTo: .caption2) private var chipRowHeight: CGFloat = 28
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let dimmedOpacity = 0.3

    var body: some View {
        let values = stages.map(\.value)
        let widths = FunnelChartLogic.widths(for: values, in: chartWidth, minimumWidth: minimumStageWidth)
        let shares = FunnelChartLogic.shares(for: values)
        let changes = FunnelChartLogic.changes(for: values)
        let selectedIndex = stages.firstIndex { $0.id == selection }

        VStack(spacing: 0) {
            ForEach(Array(stages.enumerated()), id: \.element.id) { index, stage in
                let isShown = index < revealedCount
                let isDimmed = selectedIndex.map { $0 != index } ?? false

                if index > 0 {
                    Color.clear
                        .frame(height: chipRowHeight)
                        .overlay { chip(changes[index]) }
                        .opacity(isShown ? (isDimmed ? dimmedOpacity : 1) : 0)
                }

                FunnelChartStageRow(
                    title: stage.title,
                    count: FunnelChartLogic.sanitized(stage.value).formatted(),
                    share: shares[index].map { FunnelChartLogic.percent($0) },
                    top: widths[index],
                    bottom: widths[min(index + 1, widths.count - 1)],
                    chartWidth: chartWidth,
                    rowHeight: stageHeight,
                    tint: tint,
                    isShown: isShown,
                    growsIn: !reduceMotion,
                    labelsAbove: dynamicTypeSize.isAccessibilitySize
                ) {
                    selection = selection == stage.id ? nil : stage.id
                }
                .opacity(isDimmed ? dimmedOpacity : 1)
                .accessibilityValue(accessibilityValue(count: stage.value, share: shares[index], change: changes[index]))
                .accessibilityAddTraits(selectedIndex == index ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { chartWidth = $0 }
        .animation(reduceMotion ? nil : .smooth(duration: 0.6), value: stages)
        .animation(.snappy(duration: 0.25), value: selection)
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            while revealedCount < stages.count {
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? .easeOut(duration: 0.4) : .spring(duration: 0.5, bounce: 0.2)) {
                    revealedCount += 1
                }
                try? await Task.sleep(for: .milliseconds(160))
            }
            revealedCount = .max
        }
    }

    @ViewBuilder
    private func chip(_ change: Double?) -> some View {
        if let change {
            Text(FunnelChartLogic.percent(change, showsSign: true))
                .font(.caption2.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .contentTransition(reduceMotion ? .opacity : .numericText(value: change))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(.fill.tertiary, in: .capsule)
                .accessibilityHidden(true)
        }
    }

    private func accessibilityValue(count: Double, share: Double?, change: Double?) -> String {
        var parts = [FunnelChartLogic.sanitized(count).formatted()]
        if let share {
            parts.append(String(localized: "\(FunnelChartLogic.percent(share)) of the first stage"))
        }
        if let change, change < 0 {
            parts.append(String(localized: "\(FunnelChartLogic.percent(-change)) fewer than the previous stage"))
        } else if let change, change > 0 {
            parts.append(String(localized: "\(FunnelChartLogic.percent(change)) more than the previous stage"))
        }
        return parts.joined(separator: ", ")
    }
}

/// The shape of one stage: a trapezoid centered in its rectangle, with rounded corners, whose top
/// and bottom widths animate.
nonisolated struct FunnelChartTrapezoid: Shape {
    var topWidth: CGFloat
    var bottomWidth: CGFloat
    var cornerRadius: CGFloat = 6

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topWidth, bottomWidth) }
        set {
            topWidth = newValue.first
            bottomWidth = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let top = min(max(topWidth, 0), rect.width) / 2
        let bottom = min(max(bottomWidth, 0), rect.width) / 2
        let corners = [
            CGPoint(x: rect.midX - top, y: rect.minY),
            CGPoint(x: rect.midX + top, y: rect.minY),
            CGPoint(x: rect.midX + bottom, y: rect.maxY),
            CGPoint(x: rect.midX - bottom, y: rect.maxY),
        ]
        let radius = min(cornerRadius, rect.height / 2, top, bottom)

        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        for index in 1...corners.count {
            path.addArc(tangent1End: corners[index % corners.count], tangent2End: corners[(index + 1) % corners.count], radius: radius)
        }
        path.closeSubpath()
        return path
    }
}

private struct FunnelChartStageRow: View {
    let title: LocalizedStringResource
    let count: String
    let share: String?
    let top: CGFloat
    let bottom: CGFloat
    let chartWidth: CGFloat
    let rowHeight: CGFloat
    let tint: Color
    let isShown: Bool
    let growsIn: Bool
    let labelsAbove: Bool
    let action: () -> Void

    @State private var labelSize: CGSize = .zero

    private let spacing: CGFloat = 10
    private let shapeHeightBelowLabel: CGFloat = 64

    var body: some View {
        Button(action: action) {
            Group {
                if labelsAbove {
                    VStack(alignment: .leading, spacing: 6) {
                        label(alignment: .leading)
                            .opacity(isShown ? 1 : 0)
                        trapezoid
                            .frame(height: shapeHeightBelowLabel)
                    }
                } else {
                    let slot = FunnelChartLogic.labelSlot(
                        labelSize: labelSize, top: top, bottom: bottom,
                        rowHeight: rowHeight, chartWidth: chartWidth, spacing: spacing
                    )

                    ZStack(alignment: slot.isInside ? .center : .leading) {
                        trapezoid
                        label(alignment: slot.isInside ? .center : .leading)
                            .foregroundStyle(slot.isInside ? AnyShapeStyle(FunnelChartContrastingForeground(background: tint)) : AnyShapeStyle(.primary))
                            .frame(maxWidth: slot.width)
                            .padding(.leading, slot.isInside ? 0 : chartWidth - slot.width)
                            .opacity(isShown ? 1 : 0)
                    }
                    .frame(height: rowHeight)
                    .background {
                        label(alignment: .leading)
                            .fixedSize()
                            .hidden()
                            .accessibilityHidden(true)
                            .onGeometryChange(for: CGSize.self) { $0.size } action: { labelSize = $0 }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
    }

    private var trapezoid: some View {
        FunnelChartTrapezoid(topWidth: top, bottomWidth: bottom)
            .fill(tint.gradient)
            .scaleEffect(x: 1, y: isShown || !growsIn ? 1 : 0.001, anchor: .top)
            .opacity(isShown ? 1 : 0)
    }

    private func label(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(share.map { "\(count) · \($0)" } ?? count)
                .font(.caption)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

/// Where the label of a stage goes, and how wide it may be.
nonisolated struct FunnelChartLabelSlot: Equatable {
    /// Whether the label goes inside its stage, or beside it.
    let isInside: Bool
    /// The width the label has there, in points.
    let width: CGFloat
}

nonisolated struct FunnelChartContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

nonisolated enum FunnelChartLogic {
    static func sanitized(_ value: Double) -> Double {
        value.isFinite ? max(value, 0) : 0
    }

    /// `value` as a percentage, whole from 10 percent up and with one decimal below it. Close to
    /// 100 percent without reaching it, it keeps one decimal and stops at 99.9 percent, so that a
    /// drop that leaves a few never reads as all of them.
    static func percent(_ value: Double, showsSign: Bool = false, locale: Locale = .autoupdatingCurrent) -> String {
        let magnitude = abs(value)
        let isNearlyWhole = magnitude >= 0.995 && magnitude < 1
        let shown = isNearlyWhole ? (value < 0 ? -1 : 1) * min(magnitude, 0.999) : value
        let digits = (magnitude > 0 && magnitude < 0.0995) || isNearlyWhole ? 1 : 0
        let style = FloatingPointFormatStyle<Double>.Percent(locale: locale).precision(.fractionLength(digits))
        return showsSign ? shown.formatted(style.sign(strategy: .always(includingZero: false))) : shown.formatted(style)
    }

    /// The width of each stage in a chart `width` points wide: the largest value fills it, and
    /// none is narrower than `minimumWidth`, itself never wider than the chart.
    static func widths(for values: [Double], in width: CGFloat, minimumWidth: CGFloat) -> [CGFloat] {
        let full = max(width, 0)
        let minimum = min(max(minimumWidth, 0), full)
        let largest = values.map(sanitized).max() ?? 0
        return values.map { value in
            guard largest > 0 else { return minimum }
            return max(full * CGFloat(sanitized(value) / largest), minimum)
        }
    }

    /// The share of the first stage each stage keeps, or `nil` for all when the first is zero.
    static func shares(for values: [Double]) -> [Double?] {
        let first = sanitized(values.first ?? 0)
        return values.map { first > 0 ? sanitized($0) / first : nil }
    }

    /// The change from the previous stage, negative for a drop: `nil` for the first stage and for
    /// a stage after a zero one.
    static func changes(for values: [Double]) -> [Double?] {
        values.indices.map { index in
            guard index > 0 else { return nil }
            let previous = sanitized(values[index - 1])
            return previous > 0 ? sanitized(values[index]) / previous - 1 : nil
        }
    }

    /// Where a label of `labelSize` fits in a stage of a row `rowHeight` points tall that goes
    /// from `top` to `bottom` wide, centered in a chart `chartWidth` points wide. Inside counts
    /// the width of the stage where the label starts and ends, less `spacing` on each side;
    /// beside it, the room from the stage to the edge of the chart, less `spacing`. When it fits
    /// neither, the label takes the larger of the two.
    static func labelSlot(labelSize: CGSize, top: CGFloat, bottom: CGFloat, rowHeight: CGFloat, chartWidth: CGFloat, spacing: CGFloat) -> FunnelChartLabelSlot {
        func width(at y: CGFloat) -> CGFloat {
            guard rowHeight > 0 else { return min(top, bottom) }
            let fraction = min(max(y / rowHeight, 0), 1)
            return top + (bottom - top) * fraction
        }
        let labelTop = (rowHeight - labelSize.height) / 2
        let edges = [width(at: labelTop), width(at: labelTop + labelSize.height)]
        let inside = max((edges.min() ?? 0) - spacing * 2, 0)
        let beside = max((chartWidth - (edges.max() ?? 0)) / 2 - spacing, 0)

        if labelSize.width <= inside {
            return FunnelChartLabelSlot(isInside: true, width: inside)
        }
        if labelSize.width <= beside {
            return FunnelChartLabelSlot(isInside: false, width: beside)
        }
        return FunnelChartLabelSlot(isInside: inside >= beside, width: max(inside, beside))
    }
}

// MARK: - Demo

private enum FunnelChartDemoPeriod: String, CaseIterable, Identifiable {
    case thisMonth, lastMonth

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .thisMonth: "This month"
        case .lastMonth: "Last month"
        }
    }

    var stages: [FunnelChartStage] {
        let values: [Double] = switch self {
        case .thisMonth: [12_400, 7_690, 3_920, 610]
        case .lastMonth: [9_600, 8_100, 4_900, 1_750]
        }
        return [
            FunnelChartStage(id: "visited", title: "Visited", value: values[0]),
            FunnelChartStage(id: "signed-up", title: "Signed up", value: values[1]),
            FunnelChartStage(id: "activated", title: "Activated", value: values[2]),
            FunnelChartStage(id: "subscribed", title: "Subscribed", value: values[3]),
        ]
    }
}

struct FunnelChartDemo: View {
    @State private var period = FunnelChartDemoPeriod.thisMonth
    @State private var selection: String?
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var conversion: Double {
        let values = period.stages.map(\.value)
        return FunnelChartLogic.shares(for: values).last.flatMap { $0 } ?? 0
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Sign-ups")
                    .font(.largeTitle.bold())

                // A closure, not `show` itself: Swift 6.3 crashes converting the method to this setter.
                Picker("Period", selection: Binding(get: { period }, set: { show($0) })) {
                    ForEach(FunnelChartDemoPeriod.allCases) { period in
                        Text(period.title).tag(period)
                    }
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Visit to subscription")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(conversion.formatted(.percent.precision(.fractionLength(1))))
                            .font(.title.bold())
                            .contentTransition(.numericText(value: conversion))
                            .animation(reduceMotion ? nil : .smooth, value: period)
                    }
                    .accessibilityElement(children: .combine)

                    FunnelChart(stages: period.stages, selection: $selection)
                }
                .padding(16)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(step == 0 ? 2.8 : 1.6))
                guard !Task.isCancelled, isAutoPlaying else { return }
                switch step % 4 {
                case 1: selection = "activated"
                case 3: selection = nil
                default: show(period == .thisMonth ? .lastMonth : .thisMonth)
                }
                step += 1
            }
        }
    }

    private func show(_ newPeriod: FunnelChartDemoPeriod) {
        period = newPeriod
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
    FunnelChartDemo()
}
