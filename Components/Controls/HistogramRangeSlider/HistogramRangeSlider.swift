// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum HistogramRangeSliderThumb: Equatable, Sendable {
    case lower, upper
}

nonisolated enum HistogramRangeSliderLogic {
    /// Where `value` is along `bounds`, from 0 to 1.
    static func fraction(of value: Double, in bounds: ClosedRange<Double>) -> Double {
        let length = bounds.upperBound - bounds.lowerBound
        guard length > 0, value.isFinite else { return 0 }
        return min(max((value - bounds.lowerBound) / length, 0), 1)
    }

    /// The value at a position along `bounds`, from 0 at the start to 1 at the end.
    static func value(at fraction: Double, in bounds: ClosedRange<Double>) -> Double {
        guard fraction.isFinite else { return bounds.lowerBound }
        return bounds.lowerBound + min(max(fraction, 0), 1) * (bounds.upperBound - bounds.lowerBound)
    }

    /// `value` moved to the nearest multiple of `step`, counted from the start of `bounds`.
    static func snapped(_ value: Double, in bounds: ClosedRange<Double>, step: Double) -> Double {
        guard step > 0 else { return value }
        return bounds.lowerBound + ((value - bounds.lowerBound) / step).rounded() * step
    }

    /// The lower bound a thumb asks for, kept inside `bounds` and `minimumDistance` below `upper`.
    static func lower(_ value: Double, upper: Double, in bounds: ClosedRange<Double>, step: Double = 0, minimumDistance: Double = 0) -> Double {
        guard value.isFinite else { return min(bounds.lowerBound, upper) }
        let highest = max(upper - max(minimumDistance, 0), bounds.lowerBound)
        return min(min(max(snapped(value, in: bounds, step: step), bounds.lowerBound), highest), upper)
    }

    /// The upper bound a thumb asks for, kept inside `bounds` and `minimumDistance` above `lower`.
    static func upper(_ value: Double, lower: Double, in bounds: ClosedRange<Double>, step: Double = 0, minimumDistance: Double = 0) -> Double {
        guard value.isFinite else { return max(bounds.upperBound, lower) }
        let lowest = min(lower + max(minimumDistance, 0), bounds.upperBound)
        return max(max(min(snapped(value, in: bounds, step: step), bounds.upperBound), lowest), lower)
    }

    /// The thumb a tap moves, with every position as a fraction of the track.
    ///
    /// It is the nearest one. When both sit on one spot it is the one that can move toward the
    /// touch, and at one end the one that can leave it.
    static func thumb(nearest touch: Double, lower: Double, upper: Double) -> HistogramRangeSliderThumb {
        let toLower = abs(touch - lower)
        let toUpper = abs(touch - upper)
        if toLower != toUpper { return toLower < toUpper ? .lower : .upper }
        if touch != lower { return touch < lower ? .lower : .upper }
        return lower > 0.5 ? .lower : .upper
    }

    /// The thumb a drag moves, or `nil` while that depends on a movement still to come.
    ///
    /// It is the nearest one. When both sit on one spot it is the one that follows the finger:
    /// the lower thumb toward the start of the track and the upper one toward its end, so thumbs
    /// on one spot never get stuck, wherever they are.
    ///
    /// - Parameters:
    ///   - start: Where the drag began, as a fraction of the track.
    ///   - movement: How far the finger has moved since, as a fraction of the track, positive
    ///     toward its end.
    static func thumb(dragFrom start: Double, by movement: Double, lower: Double, upper: Double) -> HistogramRangeSliderThumb? {
        guard lower == upper else { return thumb(nearest: start, lower: lower, upper: upper) }
        guard movement != 0 else { return nil }
        return movement > 0 ? .upper : .lower
    }

    /// Whether a touch lands on a thumb, both as fractions of the track, `reach` being how far
    /// the touch target of a thumb spreads from its center.
    static func isOnThumb(_ touch: Double, thumb: Double, reach: Double) -> Bool {
        abs(touch - thumb) <= reach
    }

    /// Whether the middle of one of `bucketCount` equal buckets of `bounds` is inside `range`.
    static func isInRange(bucket: Int, of bucketCount: Int, in bounds: ClosedRange<Double>, range: ClosedRange<Double>) -> Bool {
        guard bucketCount > 0, (0..<bucketCount).contains(bucket) else { return false }
        return range.contains(value(at: (Double(bucket) + 0.5) / Double(bucketCount), in: bounds))
    }

    /// How many items the buckets in `range` hold together.
    static func results(in range: ClosedRange<Double>, counts: [Int], bounds: ClosedRange<Double>) -> Int {
        counts.indices
            .filter { isInRange(bucket: $0, of: counts.count, in: bounds, range: range) }
            .reduce(0) { $0 + max(counts[$1], 0) }
    }

    /// The height of each bar, from 0 to 1 of the tallest one.
    static func heights(of counts: [Int]) -> [Double] {
        let tallest = counts.max() ?? 0
        guard tallest > 0 else { return counts.map { _ in 0 } }
        return counts.map { Double(max($0, 0)) / Double(tallest) }
    }
}

/// A range slider over a histogram, like the price filter of a shop.
///
/// The bars show how many items fall in each bucket of `bounds`. The ones inside the range take
/// the tint and the rest stay grey, and a caption under the track shows the two bounds and how
/// many results they keep. Drag a thumb to move its bound, or tap the bare track to bring the
/// nearest thumb there. The thumbs never cross and keep `minimumDistance` apart. VoiceOver reads one
/// adjustable element for each thumb, described by `valueText`. In a right-to-left layout the
/// track and the bars mirror and a drag still follows the finger. With Reduce Motion a tap moves
/// the thumb without animating.
///
/// - Important: The caption counts with `^[… result](inflect: true)`. Give that text a plural
///   entry in your String Catalog for every language your app is translated to.
struct HistogramRangeSlider: View {
    /// The range picked, inside `bounds`. The slider writes it as a thumb moves.
    @Binding var range: ClosedRange<Double>
    /// The values at the two ends of the track.
    var bounds: ClosedRange<Double>
    /// How many items fall in each bucket, from the lowest values to the highest.
    ///
    /// The buckets split `bounds` into equal widths. A bucket is in range, and its items count as
    /// results, when its middle is inside `range`.
    var counts: [Int]
    /// The bounds stop at multiples of it, counted from the start of `bounds`. Zero lets them
    /// stop anywhere.
    var step = 0.0
    /// The shortest distance the two bounds keep between them.
    var minimumDistance = 0.0
    /// The height of the tallest bar, in points.
    var histogramHeight: CGFloat = 72
    /// The name VoiceOver reads for the lower thumb.
    var lowerLabel: LocalizedStringResource = "Minimum"
    /// The name VoiceOver reads for the upper thumb.
    var upperLabel: LocalizedStringResource = "Maximum"
    /// Turns a bound into the text the caption shows and VoiceOver reads, like a price.
    var valueText: (Double) -> String = { $0.formatted() }

    private let thumbSize: CGFloat = 28
    private let trackHeight: CGFloat = 4
    private let touchHeight: CGFloat = 44

    @State private var width: CGFloat = 0
    @State private var grab: HistogramRangeSliderGrab?
    @GestureState private var isDragging = false
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// How far the center of a thumb travels from one end of the track to the other.
    private var travel: CGFloat { max(width - thumbSize, 0) }

    /// How far the touch target of a thumb spreads from its center, as a fraction of the track.
    private var reach: Double { Double(touchHeight / 2 / travel) }

    var body: some View {
        let lower = HistogramRangeSliderLogic.fraction(of: range.lowerBound, in: bounds)
        let upper = HistogramRangeSliderLogic.fraction(of: range.upperBound, in: bounds)

        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                histogram
                track(lower: lower, upper: upper)
            }
            caption
        }
        .sensoryFeedback(trigger: range) { _, _ in step > 0 ? .selection : nil }
        .onChange(of: isDragging) { _, dragging in
            if !dragging { grab = nil }
        }
    }

    private var histogram: some View {
        let heights = HistogramRangeSliderLogic.heights(of: counts)

        return HStack(alignment: .bottom, spacing: 2) {
            ForEach(heights.indices, id: \.self) { index in
                let isInRange = HistogramRangeSliderLogic.isInRange(bucket: index, of: counts.count, in: bounds, range: range)

                UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3)
                    .fill(isInRange ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.secondary))
                    .frame(height: max(histogramHeight * heights[index], 2))
                    .animation(.easeOut(duration: 0.15), value: isInRange)
            }
        }
        .frame(height: histogramHeight, alignment: .bottom)
        .padding(.horizontal, thumbSize / 2)
        .accessibilityHidden(true)
    }

    private func track(lower: Double, upper: Double) -> some View {
        ZStack(alignment: .leading) {
            Capsule()
                .fill(.fill.tertiary)
                .frame(height: trackHeight)

            Capsule()
                .fill(.tint)
                .frame(width: CGFloat(upper - lower) * travel + thumbSize, height: trackHeight)
                .offset(x: CGFloat(lower) * travel)

            thumb(.lower, at: lower)
            thumb(.upper, at: upper)
        }
        .frame(height: touchHeight)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .contentShape(.rect)
        .gesture(drag(lower: lower, upper: upper))
        .onTapGesture { location in tap(at: location.x, lower: lower, upper: upper) }
    }

    private func thumb(_ thumb: HistogramRangeSliderThumb, at fraction: Double) -> some View {
        let value = thumb == .lower ? range.lowerBound : range.upperBound

        return Circle()
            .fill(.white)
            .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
            .frame(width: thumbSize, height: thumbSize)
            .offset(x: CGFloat(fraction) * travel)
            .accessibilityElement()
            .accessibilityLabel(thumb == .lower ? lowerLabel : upperLabel)
            .accessibilityValue(valueText(value))
            .accessibilityAdjustableAction { direction in
                let stride = step > 0 ? step : (bounds.upperBound - bounds.lowerBound) / 20
                switch direction {
                case .increment: set(thumb, to: value + stride)
                case .decrement: set(thumb, to: value - stride)
                @unknown default: break
                }
            }
    }

    private var caption: some View {
        let results = HistogramRangeSliderLogic.results(in: range, counts: counts, bounds: bounds)
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 8))

        return layout {
            Text("\(valueText(range.lowerBound)) – \(valueText(range.upperBound))")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("^[\(results) result](inflect: true)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }

    private func drag(lower: Double, upper: Double) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { value in
                guard travel > 0 else { return }

                if grab == nil {
                    let start = position(of: value.startLocation.x)
                    let movement = position(of: value.location.x) - start
                    guard let thumb = HistogramRangeSliderLogic.thumb(dragFrom: start, by: movement, lower: lower, upper: upper) else { return }
                    let current = thumb == .lower ? lower : upper
                    let isOnThumb = HistogramRangeSliderLogic.isOnThumb(start, thumb: current, reach: reach)
                    grab = HistogramRangeSliderGrab(thumb: thumb, offset: isOnThumb ? current - start : 0)
                }
                guard let grab else { return }

                let fraction = position(of: value.location.x) + grab.offset
                set(grab.thumb, to: HistogramRangeSliderLogic.value(at: fraction, in: bounds))
            }
            .onEnded { _ in grab = nil }
    }

    private func tap(at x: CGFloat, lower: Double, upper: Double) {
        guard travel > 0 else { return }
        let touch = position(of: x)
        let thumb = HistogramRangeSliderLogic.thumb(nearest: touch, lower: lower, upper: upper)
        guard !HistogramRangeSliderLogic.isOnThumb(touch, thumb: thumb == .lower ? lower : upper, reach: reach) else { return }

        withAnimation(reduceMotion ? nil : .snappy) {
            set(thumb, to: HistogramRangeSliderLogic.value(at: touch, in: bounds))
        }
    }

    /// Where a point of the track is, from 0 at its start to 1 at its end.
    private func position(of x: CGFloat) -> Double {
        // The track is mirrored in a right-to-left layout and the touch is not.
        let x = layoutDirection == .rightToLeft ? width - x : x
        return Double((x - thumbSize / 2) / travel)
    }

    private func set(_ thumb: HistogramRangeSliderThumb, to value: Double) {
        let new = thumb == .lower
            ? HistogramRangeSliderLogic.lower(value, upper: range.upperBound, in: bounds, step: step, minimumDistance: minimumDistance)...range.upperBound
            : range.lowerBound...HistogramRangeSliderLogic.upper(value, lower: range.lowerBound, in: bounds, step: step, minimumDistance: minimumDistance)
        if new != range { range = new }
    }
}

private struct HistogramRangeSliderGrab {
    var thumb: HistogramRangeSliderThumb
    /// How far the thumb sat from the finger when the drag began, as a fraction of the track.
    var offset: Double
}

// MARK: - Demo

struct HistogramRangeSliderDemo: View {
    private let bounds = 0.0...480.0
    /// How many chairs of a made-up catalog cost each slice of 20 dollars, from the cheapest.
    private let chairs = [3, 8, 15, 26, 38, 47, 52, 44, 35, 28, 24, 29, 34, 31, 24, 17, 13, 10, 12, 15, 11, 7, 4, 2]

    @State private var price = 80.0...320.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var results: Int {
        HistogramRangeSliderLogic.results(in: price, counts: chairs, bounds: bounds)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Price")
                        .font(.title2.bold())
                    Text("Office chairs, before shipping")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 12)

                Button("Reset") {
                    withAnimation(reduceMotion ? nil : .snappy) { price = bounds }
                }
                .disabled(price == bounds)
            }

            HistogramRangeSlider(
                range: $price,
                bounds: bounds,
                counts: chairs,
                step: 20,
                minimumDistance: 40,
                lowerLabel: "Minimum price",
                upperLabel: "Maximum price",
                valueText: dollars
            )

            Button {} label: {
                Text("Show ^[\(results) result](inflect: true)")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
        .padding(24)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 28))
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .tint(.indigo)
    }

    private func dollars(_ value: Double) -> String {
        value.formatted(.currency(code: "USD").precision(.fractionLength(0)))
    }
}

#Preview {
    HistogramRangeSliderDemo()
}
