// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum RotaryKnobLogic {
    /// How far the pointer travels, in degrees, from seven o'clock round to five.
    static let sweep = 300.0
    /// The share of the knob's radius around its center where a touch has no clear angle.
    static let deadCenter = 0.1

    /// The angle of `point` around the center of `size`, in degrees clockwise from twelve
    /// o'clock, from -180 to 180. `nil` too close to the center, where the angle is noise.
    static func angle(of point: CGPoint, in size: CGSize) -> Double? {
        let x = point.x - size.width / 2
        let y = point.y - size.height / 2
        guard hypot(x, y) > min(size.width, size.height) / 2 * deadCenter else { return nil }
        return atan2(x, -y) * 180 / .pi
    }

    /// The running angle of a drag after the finger moves from `last` to `finger`.
    ///
    /// It takes the shorter way round, so crossing six o'clock is a small step, and it is not
    /// clamped: a finger that goes past an end has to come back as far before the pointer moves.
    static func turned(_ angle: Double, from last: Double, to finger: Double) -> Double {
        var delta = (finger - last).truncatingRemainder(dividingBy: 360)
        if delta > 180 { delta -= 360 }
        if delta < -180 { delta += 360 }
        return angle + delta
    }

    /// The value the pointer at `angle` points to, clamped to `range` and snapped to `step`.
    static func value(atAngle angle: Double, in range: ClosedRange<Double>, step: Double?) -> Double {
        guard angle.isFinite else { return range.lowerBound }
        let fraction = min(max(angle / sweep + 0.5, 0), 1)
        return snapped(range.lowerBound + fraction * (range.upperBound - range.lowerBound), in: range, step: step)
    }

    /// `value` kept inside `range` and moved to the nearest multiple of `step` above the lower end.
    ///
    /// When `step` does not divide the range, the upper end is out of reach.
    static func snapped(_ value: Double, in range: ClosedRange<Double>, step: Double?) -> Double {
        let clamped = min(max(value, range.lowerBound), range.upperBound)
        guard let index = detent(of: clamped, in: range, step: step), let step else { return clamped }
        let detent = range.lowerBound + Double(index) * step
        return detent > range.upperBound ? detent - step : detent
    }

    /// Which detent `value` sits on, counted from the lower end. `nil` without detents.
    static func detent(of value: Double, in range: ClosedRange<Double>, step: Double?) -> Int? {
        guard let step, step > 0, value.isFinite else { return nil }
        return Int(((value - range.lowerBound) / step).rounded())
    }

    /// The angle of the pointer for `value`, from -150 at seven o'clock to 150 at five.
    static func angle(for value: Double, in range: ClosedRange<Double>) -> Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0, value.isFinite else { return -sweep / 2 }
        return (min(max((value - range.lowerBound) / span, 0), 1) - 0.5) * sweep
    }
}

/// How a ``RotaryKnob`` draws its face.
nonisolated enum RotaryKnobStyle: Sendable {
    /// A plain disc, for dense panels.
    case flat
    /// A disc that stands off the surface, lit softly from above.
    case raised
}

/// A round control turned by dragging around its center, with a pointer, tick marks, an arc that
/// shows the value and a readout below.
///
/// The pointer sweeps from seven o'clock round to five. A touch takes the value it points at,
/// and the drag then follows the finger around the center. Past either end the knob stays at the
/// end, without jumping to the other one across the gap at the bottom, until the finger comes
/// back. With a `step`, it stops at detents with a haptic tick.
///
/// A knob turns clockwise in every language, so it does not mirror right to left. VoiceOver
/// reads it as an adjustable control with the text of `valueText`. Give it a width with
/// `frame(width:)` and color it with `tint(_:)`. The readout takes the font of the environment,
/// and it and the name keep to one line, growing wider than the knob rather than wrapping.
struct RotaryKnob: View {
    /// The value of the knob, inside `range`. The knob writes it while turned.
    @Binding var value: Double
    /// The values at seven o'clock and at five.
    var range: ClosedRange<Double> = 0...1
    /// The distance between detents, counted from the lower end. `nil` turns it smoothly.
    var step: Double?
    /// Where the arc starts, like 0 for a value that goes both ways. `nil` starts it at the lower end.
    var neutralValue: Double?
    /// The number of marks around the knob, evenly spaced from one end to the other.
    var tickCount = 11
    /// Whether the face is flat or raised.
    var style: RotaryKnobStyle = .raised
    /// The name shown under the readout, which VoiceOver reads.
    var label: LocalizedStringResource = "Value"
    /// Turns the value into the readout, which VoiceOver reads too, like `+3 dB`.
    var valueText: (Double) -> String = { $0.formatted(.number.precision(.fractionLength(0...1))) }

    private let tickLength = 0.07
    private let arcWidth = 0.045
    private let arcInset = 0.11
    private let faceInset = 0.2

    @State private var dragAngle: Double?
    @State private var lastFinger: Double?
    @GestureState private var isDragging = false

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { proxy in
                dial(diameter: min(proxy.size.width, proxy.size.height), size: proxy.size)
            }
            .aspectRatio(1, contentMode: .fit)
            // A knob turns clockwise in every language, and a gesture is not mirrored either.
            .environment(\.layoutDirection, .leftToRight)

            Text(valueText(value))
                .fontWeight(.semibold)
                .monospacedDigit()
                .contentTransition(.numericText(value: value))
                .fixedSize()
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize()
        }
        .multilineTextAlignment(.center)
        .sensoryFeedback(.selection, trigger: RotaryKnobLogic.detent(of: value, in: range, step: step)) { _, _ in isDragging }
        .onChange(of: isDragging) { _, dragging in
            if !dragging { endDrag() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(valueText(value)))
        .accessibilityAdjustableAction { direction in
            let stride = step ?? (range.upperBound - range.lowerBound) / 20
            switch direction {
            case .increment: set(RotaryKnobLogic.snapped(value + stride, in: range, step: step))
            case .decrement: set(RotaryKnobLogic.snapped(value - stride, in: range, step: step))
            @unknown default: break
            }
        }
    }

    private func dial(diameter: CGFloat, size: CGSize) -> some View {
        let pointer = RotaryKnobLogic.angle(for: value, in: range)
        let origin = RotaryKnobLogic.angle(for: neutralValue ?? range.lowerBound, in: range)
        let line = StrokeStyle(lineWidth: diameter * arcWidth, lineCap: .round)
        let arcPadding = diameter * (arcInset + arcWidth / 2)

        return ZStack {
            RotaryKnobTicks(count: tickCount, length: diameter * tickLength)
                .stroke(.secondary, style: StrokeStyle(lineWidth: max(diameter / 90, 1), lineCap: .round))

            RotaryKnobArc(from: -RotaryKnobLogic.sweep / 2, to: RotaryKnobLogic.sweep / 2)
                .stroke(.fill.tertiary, style: line)
                .padding(arcPadding)
            RotaryKnobArc(from: origin, to: pointer)
                .stroke(.tint, style: line)
                .padding(arcPadding)

            face(diameter: diameter)
                .padding(diameter * faceInset)

            RotaryKnobPointer(angle: pointer, length: diameter * tickLength * 1.5)
                .stroke(.tint, style: line)
                .padding(diameter * (faceInset + arcWidth))
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($isDragging) { _, state, _ in state = true }
                .onChanged { drag in
                    guard let finger = RotaryKnobLogic.angle(of: drag.location, in: size) else { return }
                    let angle = dragAngle.map { RotaryKnobLogic.turned($0, from: lastFinger ?? finger, to: finger) } ?? finger
                    dragAngle = angle
                    lastFinger = finger
                    set(RotaryKnobLogic.value(atAngle: angle, in: range, step: step))
                }
                .onEnded { _ in endDrag() }
        )
    }

    @ViewBuilder
    private func face(diameter: CGFloat) -> some View {
        switch style {
        case .flat:
            Circle()
                .fill(.fill.secondary)
        case .raised:
            Circle()
                .fill(Color(.tertiarySystemBackground))
                .overlay {
                    Circle()
                        .fill(LinearGradient(colors: [.white.opacity(0.16), .black.opacity(0.1)], startPoint: .top, endPoint: .bottom))
                }
                .overlay {
                    Circle()
                        .strokeBorder(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0)], startPoint: .top, endPoint: .center), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
                .shadow(color: .black.opacity(0.22), radius: diameter * 0.05, y: diameter * 0.04)
        }
    }

    private func set(_ new: Double) {
        if new != value { value = new }
    }

    private func endDrag() {
        dragAngle = nil
        lastFinger = nil
    }
}

/// Marks spread evenly over the sweep of a ``RotaryKnob``, drawn inward from the edge.
nonisolated struct RotaryKnobTicks: Shape {
    var count: Int
    var length: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for index in 0..<max(count, 0) {
            let share = count > 1 ? Double(index) / Double(count - 1) : 0.5
            path.addPath(RotaryKnobPointer(angle: (share - 0.5) * RotaryKnobLogic.sweep, length: length).path(in: rect))
        }
        return path
    }
}

/// A line from the edge toward the center at an angle in degrees clockwise from twelve o'clock.
///
/// The pointer animates with the arc as a shape, so the two stay together while the value moves.
nonisolated struct RotaryKnobPointer: Shape {
    var angle: Double
    var length: CGFloat

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2
        let radians = angle * .pi / 180
        let direction = CGPoint(x: sin(radians), y: -cos(radians))
        return Path { path in
            path.move(to: CGPoint(x: rect.midX + direction.x * radius, y: rect.midY + direction.y * radius))
            path.addLine(to: CGPoint(x: rect.midX + direction.x * (radius - length), y: rect.midY + direction.y * (radius - length)))
        }
    }
}

/// The part of a circle between two angles, in degrees clockwise from twelve o'clock.
nonisolated struct RotaryKnobArc: Shape {
    var from: Double
    var to: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(from, to) }
        set { (from, to) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addArc(
                center: CGPoint(x: rect.midX, y: rect.midY),
                radius: min(rect.width, rect.height) / 2,
                startAngle: .degrees(min(from, to) - 90),
                endAngle: .degrees(max(from, to) - 90),
                clockwise: false
            )
        }
    }
}

// MARK: - Demo

struct RotaryKnobDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var gain = 3.5
    @State private var bass = -2.0
    @State private var treble = 4.0
    @State private var volume = 0.3
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let volumes = [0.82, 0.55, 0.95, 0.18, 0.3]

    var body: some View {
        ViewThatFits(in: .vertical) {
            panel
            ScrollView { panel }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                for level in Self.volumes {
                    try? await Task.sleep(for: .seconds(reduceMotion ? 1.3 : 0.4))
                    guard !Task.isCancelled, isAutoPlaying else { return }
                    withAnimation(reduceMotion ? nil : .smooth(duration: 1)) { volume = level }
                    try? await Task.sleep(for: .seconds(reduceMotion ? 0 : 0.9))
                }
                guard !reduceMotion else { return }
            }
        }
    }

    private var panel: some View {
        let tones = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 24)) : AnyLayout(HStackLayout(alignment: .top, spacing: 16))

        return VStack(spacing: 32) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Channel 1")
                        .font(.title2.bold())
                    Text("Vocal mic")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Label("Live", systemImage: "waveform")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.green)
            }

            tones {
                RotaryKnob(value: $gain, range: -12...12, step: 0.5, neutralValue: 0, tickCount: 9, style: .flat, label: "Gain") { decibels($0, digits: 1) }
                    .frame(width: 84)
                    .frame(maxWidth: .infinity)
                RotaryKnob(value: $bass, range: -12...12, step: 1, neutralValue: 0, tickCount: 9, style: .flat, label: "Bass") { decibels($0, digits: 0) }
                    .frame(width: 84)
                    .frame(maxWidth: .infinity)
                RotaryKnob(value: $treble, range: -12...12, step: 1, neutralValue: 0, tickCount: 9, style: .flat, label: "Treble") { decibels($0, digits: 0) }
                    .frame(width: 84)
                    .frame(maxWidth: .infinity)
            }
            .tint(.teal)

            Divider()

            RotaryKnob(value: $volume, label: "Volume") { $0.formatted(.percent.precision(.fractionLength(0))) }
                .font(.title2)
                .frame(width: 210)
                .tint(.orange)
        }
        .padding(24)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 32))
        .padding(16)
        .frame(maxHeight: .infinity)
    }

    private func decibels(_ value: Double, digits: Int) -> String {
        let number = value.formatted(.number.precision(.fractionLength(digits)).sign(strategy: .always(includingZero: false)))
        return "\(number) dB"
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
    RotaryKnobDemo()
}
