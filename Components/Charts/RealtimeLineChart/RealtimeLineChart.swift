// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A live line chart that scrolls as new samples arrive, like a heart rate or a processor monitor.
///
/// The newest value sits at the trailing edge with a pulsing dot and a readout, and older samples
/// slide out at the leading edge. The slide is drawn at the pace of the display, so it moves
/// continuously between samples, and the vertical scale follows the visible window with some
/// headroom. The readout shows the value at the dot, which reaches a new sample one `interval`
/// after it arrives. Time always runs left to right, also in a right-to-left layout. With Reduce Motion
/// on, the line moves in steps, one per sample, and the dot does not pulse. VoiceOver reads the
/// latest value and the range of the window, and updates them while focused without interrupting.
struct RealtimeLineChart: View {
    /// The name VoiceOver reads for the chart, like "Heart rate".
    let title: LocalizedStringResource
    /// The samples to draw. Append to it about once every `interval`.
    let buffer: RealtimeLineChartBuffer
    /// The time between two samples. A sample takes this long to slide one step.
    var interval: Duration = .seconds(0.25)
    /// The color of the line, of the fill under it and of the dot.
    var tint: Color = .red
    /// The share of the visible range added above and below it, so the line never touches an edge.
    var headroom: Double = 0.2
    /// When true, the chart freezes on what it shows, even if samples keep arriving.
    var isPaused = false
    /// Turns a value into the text of the readout and of VoiceOver.
    var format: (Double) -> String = { $0.formatted(.number.precision(.fractionLength(0))) }

    @State private var frozen: RealtimeLineChartFrozen?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .caption) private var dotRadius = 4.5

    var body: some View {
        let live = buffer
        let frozen = frozen
        let interval = interval
        let tint = tint
        let headroom = headroom
        let format = format
        let reduceMotion = reduceMotion
        let dotRadius = dotRadius

        TimelineView(.animation(paused: reduceMotion || frozen != nil)) { timeline in
            Canvas { context, size in
                let buffer = frozen?.buffer ?? live
                let now = frozen?.date ?? timeline.date
                let phase = reduceMotion ? 1 : buffer.phase(at: now, interval: interval)
                guard let domain = buffer.domain(phase: phase, headroom: headroom),
                      let latest = buffer.latest,
                      let range = buffer.range,
                      let headValue = buffer.headValue(phase: phase)
                else { return }

                func resolved(_ value: Double) -> GraphicsContext.ResolvedText {
                    context.resolve(Text(format(value)).font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(.primary))
                }
                let readout = resolved(headValue)
                let readoutHeight = readout.measure(in: size).height
                let widest = [range.lowerBound, range.upperBound, latest].map { resolved($0).measure(in: size).width }.max() ?? 0
                let tag = CGSize(width: widest + 12, height: readoutHeight + 6)
                let halo = dotRadius * 3
                let plot = CGRect(x: 0, y: halo, width: max(size.width - tag.width - halo, 1), height: max(size.height - halo * 2, 1))

                for row in 0...4 {
                    let y = plot.minY + plot.height * Double(row) / 4
                    context.stroke(
                        Path { $0.move(to: CGPoint(x: 0, y: y)); $0.addLine(to: CGPoint(x: plot.maxX, y: y)) },
                        with: .color(.secondary.opacity(0.25)),
                        style: StrokeStyle(lineWidth: 1, dash: [3, 4])
                    )
                }

                let values = buffer.values
                let head = RealtimeLineChartLogic.point(age: 1, value: headValue, phase: 0, capacity: buffer.capacity, domain: domain, in: plot)
                var line = Path()
                for (index, value) in values.dropLast().enumerated() {
                    let age = values.count - 1 - index
                    let point = RealtimeLineChartLogic.point(age: age, value: value, phase: phase, capacity: buffer.capacity, domain: domain, in: plot)
                    if index == 0 { line.move(to: point) } else { line.addLine(to: point) }
                }
                if line.isEmpty { line.move(to: head) } else { line.addLine(to: head) }

                var area = line
                area.addLine(to: CGPoint(x: head.x, y: size.height))
                area.addLine(to: CGPoint(x: line.boundingRect.minX, y: size.height))
                area.closeSubpath()

                context.drawLayer { layer in
                    layer.clip(to: Path(CGRect(x: 0, y: 0, width: plot.maxX, height: size.height)))
                    layer.fill(area, with: .linearGradient(
                        Gradient(colors: [tint.opacity(0.3), tint.opacity(0)]),
                        startPoint: CGPoint(x: 0, y: plot.minY),
                        endPoint: CGPoint(x: 0, y: size.height)
                    ))
                    layer.stroke(line, with: .color(tint), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }

                if !reduceMotion {
                    let pulse = now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) / 1.2
                    let radius = dotRadius * (1 + pulse * 2)
                    context.fill(
                        Path(ellipseIn: CGRect(x: head.x - radius, y: head.y - radius, width: radius * 2, height: radius * 2)),
                        with: .color(tint.opacity(0.4 * (1 - pulse)))
                    )
                }
                context.fill(
                    Path(ellipseIn: CGRect(x: head.x - dotRadius, y: head.y - dotRadius, width: dotRadius * 2, height: dotRadius * 2)),
                    with: .color(tint)
                )

                let tagY = min(max(head.y - tag.height / 2, 0), size.height - tag.height)
                let tagRect = CGRect(origin: CGPoint(x: size.width - tag.width, y: tagY), size: tag)
                context.fill(Path(roundedRect: tagRect, cornerRadius: tag.height / 2), with: .color(tint.opacity(0.18)))
                context.draw(readout, at: CGPoint(x: tagRect.midX, y: tagRect.midY))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .onChange(of: isPaused, initial: true) { _, isPaused in
            self.frozen = isPaused ? RealtimeLineChartFrozen(buffer: buffer, date: .now) : nil
        }
        .accessibilityElement()
        .accessibilityLabel(Text(title))
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var accessibilityValue: Text {
        let shown = frozen?.buffer ?? buffer
        guard let latest = shown.latest, let range = shown.range else { return Text("No data") }
        return Text("\(format(latest)), range \(format(range.lowerBound)) to \(format(range.upperBound))")
    }
}

/// The samples of a ``RealtimeLineChart``: a ring buffer that keeps the newest ones and when the last arrived.
///
/// Keep it in `@State` and call ``append(_:at:)`` for each new sample. Once it holds
/// ``capacity`` samples, each new one replaces the oldest.
nonisolated struct RealtimeLineChartBuffer: Equatable, Sendable {
    /// How many samples it keeps, at least 3. The chart shows two intervals fewer than this.
    let capacity: Int
    /// When the newest sample was appended.
    private(set) var lastAppend = Date.distantPast

    private var storage: [Double] = []
    private var oldest = 0

    /// Creates an empty buffer.
    ///
    /// - Parameter capacity: How many samples it keeps. Below 3 it keeps 3.
    init(capacity: Int) {
        self.capacity = max(capacity, 3)
        storage.reserveCapacity(self.capacity)
    }

    /// The samples, oldest first.
    var values: [Double] { Array(storage[oldest...] + storage[..<oldest]) }

    /// The newest sample, or `nil` when there is none.
    var latest: Double? { storage.isEmpty ? nil : storage[(oldest + storage.count - 1) % storage.count] }

    /// Whether it holds ``capacity`` samples, so the next one replaces the oldest.
    var isFull: Bool { storage.count == capacity }

    /// The lowest and the highest sample, without headroom, or `nil` when it is empty.
    var range: ClosedRange<Double>? {
        guard let low = storage.min(), let high = storage.max() else { return nil }
        return low...high
    }

    /// Adds a sample, replacing the oldest when it is full. A value that is not finite is ignored.
    ///
    /// - Parameters:
    ///   - value: The new sample.
    ///   - date: When it arrived, which starts its slide into view.
    mutating func append(_ value: Double, at date: Date = .now) {
        guard value.isFinite else { return }
        if storage.count < capacity {
            storage.append(value)
        } else {
            storage[oldest] = value
            oldest = (oldest + 1) % capacity
        }
        lastAppend = date
    }

    /// How far the newest sample has slid into view at `date`, from 0 when it arrives to 1 one `interval` later.
    func phase(at date: Date, interval: Duration) -> Double {
        let seconds = interval / .seconds(1)
        guard seconds > 0 else { return 1 }
        return min(max(date.timeIntervalSince(lastAppend) / seconds, 0), 1)
    }

    /// The vertical scale at a `phase`: from the window without the newest sample to the window
    /// without the oldest, so it never jumps when a sample arrives.
    func domain(phase: Double, headroom: Double) -> ClosedRange<Double>? {
        let values = values
        let end = RealtimeLineChartLogic.domain(for: isFull ? Array(values.dropFirst()) : values, headroom: headroom)
        guard let end else { return nil }
        let start = RealtimeLineChartLogic.domain(for: Array(values.dropLast()), headroom: headroom) ?? end
        return RealtimeLineChartLogic.mix(start.lowerBound, end.lowerBound, phase)...RealtimeLineChartLogic.mix(start.upperBound, end.upperBound, phase)
    }

    /// The value of the line where it meets the trailing edge at a `phase`, on its way from the
    /// previous sample to the newest.
    func headValue(phase: Double) -> Double? {
        let values = values
        guard let newest = values.last else { return nil }
        guard values.count > 1 else { return newest }
        return RealtimeLineChartLogic.mix(values[values.count - 2], newest, phase)
    }
}

nonisolated enum RealtimeLineChartLogic {
    /// The range of `values` with `headroom` times its span added above and below, or `nil` when empty.
    static func domain(for values: [Double], headroom: Double) -> ClosedRange<Double>? {
        guard let low = values.min(), let high = values.max() else { return nil }
        let span = high - low
        guard span > 0 else { return (low - 1)...(high + 1) }
        return (low - span * headroom)...(high + span * headroom)
    }

    /// Where a sample is drawn: `age` 0 is the newest, which enters from one step past the
    /// trailing edge at `phase` 0 and reaches it at `phase` 1.
    static func point(age: Int, value: Double, phase: Double, capacity: Int, domain: ClosedRange<Double>, in plot: CGRect) -> CGPoint {
        let step = plot.width / Double(max(capacity - 2, 1))
        let span = domain.upperBound - domain.lowerBound
        let fraction = span > 0 ? (value - domain.lowerBound) / span : 0.5
        return CGPoint(
            x: plot.maxX - (Double(age) - 1 + phase) * step,
            y: plot.maxY - fraction * plot.height
        )
    }

    static func mix(_ start: Double, _ end: Double, _ amount: Double) -> Double {
        start + (end - start) * amount
    }
}

private nonisolated struct RealtimeLineChartFrozen {
    let buffer: RealtimeLineChartBuffer
    let date: Date
}

// MARK: - Demo

struct RealtimeLineChartDemo: View {
    @State private var buffer = RealtimeLineChartBuffer(capacity: 60)
    @State private var signal = RealtimeLineChartDemoSignal()
    @State private var isPaused = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let interval = Duration.seconds(0.25)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Workout")
                    .font(.largeTitle.bold())

                VStack(alignment: .leading, spacing: 16) {
                    header

                    RealtimeLineChart(title: "Heart rate", buffer: buffer, interval: interval, tint: .pink, isPaused: isPaused)
                        .frame(height: 250)

                    stats
                }
                .padding(18)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 26))
                .shadow(color: .black.opacity(0.08), radius: 16, y: 6)
            }
            .padding(20)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .background(Color.pink.opacity(0.08).ignoresSafeArea())
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .task {
            guard buffer.values.isEmpty else { return }
            for _ in 0..<buffer.capacity {
                buffer.append(signal.next(), at: .distantPast)
            }
        }
        .task(id: isPaused) {
            while !isPaused {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, !isPaused else { return }
                buffer.append(signal.next())
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "heart.fill")
                .font(.title2)
                .foregroundStyle(.pink)
                .symbolEffect(.pulse, isActive: !isPaused && !reduceMotion)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Heart Rate")
                    .font(.headline)
                Text(isPaused ? "Paused" : "Live · BPM")
                    .font(.subheadline)
                    .foregroundStyle(isPaused ? .orange : .secondary)
            }

            Spacer(minLength: 8)

            Button {
                isPaused.toggle()
            } label: {
                Image(systemName: isPaused ? "play.fill" : "pause.fill")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(.pink.opacity(0.15), in: .circle)
                    .contentShape(.circle)
            }
            .foregroundStyle(.pink)
            .accessibilityLabel(isPaused ? "Resume" : "Pause")
        }
    }

    private var stats: some View {
        let values = buffer.values
        let average = values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))

        return layout {
            stat("Min", buffer.range?.lowerBound ?? 0)
            stat("Average", average)
            stat("Max", buffer.range?.upperBound ?? 0)
        }
    }

    private func stat(_ title: LocalizedStringResource, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value.formatted(.number.precision(.fractionLength(0))))
                .font(.title3.weight(.semibold).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct RealtimeLineChartDemoSignal {
    private var tick = 0
    private var seed: UInt64 = 0x2545_F491_4F6C_DD1D
    private var spike = 0.0

    mutating func next() -> Double {
        tick += 1
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        let noise = Double(seed >> 33) / Double(1 << 31) - 0.5
        if tick % 22 == 0 { spike = 26 }
        spike *= 0.78
        let drift = sin(Double(tick) * 0.07) * 6 + sin(Double(tick) * 0.023) * 4
        return (74 + drift + noise * 5 + spike).rounded()
    }
}

#Preview {
    RealtimeLineChartDemo()
}
