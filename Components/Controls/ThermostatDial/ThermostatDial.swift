// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// What a ``ThermostatDial`` is doing to reach its target.
nonisolated enum ThermostatDialMode: Equatable, Sendable {
    case heating, cooling, idle

    var title: LocalizedStringResource {
        switch self {
        case .heating: "Heating"
        case .cooling: "Cooling"
        case .idle: "Idle"
        }
    }

    var systemImage: String {
        switch self {
        case .heating: "flame.fill"
        case .cooling: "snowflake"
        case .idle: "pause.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .heating: .orange
        case .cooling: .blue
        case .idle: .gray
        }
    }
}

nonisolated enum ThermostatDialLogic {
    /// How far the arc runs, in degrees, from half past seven round to half past four.
    static let sweep = 270.0
    /// How far apart, in degrees Celsius, the target and the room stay while the mode is idle.
    static let idleBand = 0.5
    /// The share of the radius, from the center, where the ring starts to answer a touch.
    static let ringStart = 0.6
    /// How far past each end of the arc, in degrees, a touch still reaches the thumb resting there.
    static let touchSlack = 10.0

    /// The unit a person in `locale` reads temperatures in.
    static func unit(for locale: Locale) -> UnitTemperature {
        UnitTemperature(forLocale: locale, usage: .weather)
    }

    /// `celsius` in `unit`.
    static func shown(_ celsius: Double, in unit: UnitTemperature) -> Double {
        guard unit.symbol != UnitTemperature.celsius.symbol else { return celsius }
        return Measurement(value: celsius, unit: UnitTemperature.celsius).converted(to: unit).value
    }

    /// A temperature read in `unit`, back in degrees Celsius.
    static func celsius(_ shown: Double, from unit: UnitTemperature) -> Double {
        guard unit.symbol != UnitTemperature.celsius.symbol else { return shown }
        return Measurement(value: shown, unit: unit).converted(to: .celsius).value
    }

    /// The angle of `point` around the center of `size`, in degrees clockwise from twelve
    /// o'clock, from -180 to 180. `nil` on the very center, where the angle is noise.
    static func angle(of point: CGPoint, in size: CGSize) -> Double? {
        let x = point.x - size.width / 2
        let y = point.y - size.height / 2
        guard hypot(x, y) > min(size.width, size.height) / 2 * 0.1 else { return nil }
        return atan2(x, -y) * 180 / .pi
    }

    /// The part of a dial of `size` that starts a drag: the ring along the arc and a little past
    /// its ends, without the readout inside it, the gap with the buttons or the corners outside.
    static func touchArea(in size: CGSize) -> Path {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let radius = min(size.width, size.height) / 2
        let end = sweep / 2 + touchSlack
        return Path { path in
            path.addArc(center: center, radius: radius, startAngle: .degrees(-end - 90), endAngle: .degrees(end - 90), clockwise: false)
            path.addArc(center: center, radius: radius * ringStart, startAngle: .degrees(end - 90), endAngle: .degrees(-end - 90), clockwise: true)
            path.closeSubpath()
        }
    }

    /// The running angle of a drag after the finger moves from `last` to `finger`.
    ///
    /// It takes the shorter way round and is not wrapped, so a finger that crosses the gap at the
    /// bottom keeps the thumb at the end it left instead of jumping to the other one.
    static func turned(_ angle: Double, from last: Double, to finger: Double) -> Double {
        var delta = (finger - last).truncatingRemainder(dividingBy: 360)
        if delta > 180 { delta -= 360 }
        if delta < -180 { delta += 360 }
        return angle + delta
    }

    /// The target at `angle` along the arc, clamped to `range` at both ends and snapped to `step`.
    static func value(atAngle angle: Double, in range: ClosedRange<Double>, step: Double, unit: UnitTemperature) -> Double {
        guard angle.isFinite else { return range.lowerBound }
        let fraction = min(max(angle / sweep + 0.5, 0), 1)
        return snapped(range.lowerBound + fraction * (range.upperBound - range.lowerBound), in: range, step: step, unit: unit)
    }

    /// `celsius` moved to the nearest multiple of `step` in `unit`, and kept inside `range`.
    static func snapped(_ celsius: Double, in range: ClosedRange<Double>, step: Double, unit: UnitTemperature) -> Double {
        guard celsius.isFinite else { return range.lowerBound }
        guard step > 0 else { return clamped(celsius, to: range) }
        let detent = (shown(celsius, in: unit) / step).rounded() * step
        return clamped(self.celsius(detent, from: unit), to: range)
    }

    /// The detent `steps` away from `celsius`, counted in `unit` and kept inside `range`.
    ///
    /// From a value between detents, one step up or down lands on the nearest detent that way.
    static func stepped(_ celsius: Double, by steps: Int, in range: ClosedRange<Double>, step: Double, unit: UnitTemperature) -> Double {
        guard celsius.isFinite else { return range.lowerBound }
        guard step > 0, steps != 0 else { return clamped(celsius, to: range) }
        let position = shown(celsius, in: unit) / step
        let start = steps > 0 ? (position + 1e-6).rounded(.down) : (position - 1e-6).rounded(.up)
        return clamped(self.celsius((start + Double(steps)) * step, from: unit), to: range)
    }

    /// The angle of `celsius` on the arc, from -135 at its cool end to 135 at its warm one.
    static func angle(for celsius: Double, in range: ClosedRange<Double>) -> Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0, celsius.isFinite else { return -sweep / 2 }
        return (min(max((celsius - range.lowerBound) / span, 0), 1) - 0.5) * sweep
    }

    /// Whether the room needs heating or cooling to reach `target` from `current`.
    static func mode(target: Double, current: Double) -> ThermostatDialMode {
        if target - current > idleBand { return .heating }
        if current - target > idleBand { return .cooling }
        return .idle
    }

    /// `celsius` as the dial shows it in `unit`: digits and a degree sign, like `21.5°`.
    static func digits(_ celsius: Double, unit: UnitTemperature, locale: Locale) -> String {
        Measurement(value: shown(celsius, in: unit), unit: unit)
            .formatted(.measurement(width: .narrow, usage: .asProvided, hidesScaleName: true, numberFormatStyle: .number.precision(.fractionLength(0...1))).locale(locale))
    }

    /// `celsius` in words for VoiceOver, like `21.5 degrees Celsius`.
    static func spoken(_ celsius: Double, unit: UnitTemperature, locale: Locale) -> String {
        Measurement(value: shown(celsius, in: unit), unit: unit)
            .formatted(.measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1))).locale(locale))
    }

    private static func clamped(_ value: Double, to range: ClosedRange<Double>) -> Double {
        min(max(value, range.lowerBound), range.upperBound)
    }
}

/// A round thermostat that sets a target temperature, with a thick arc that runs from cool blue
/// to warm orange, a thumb dragged along it and plus and minus buttons.
///
/// The center shows the target in large digits, the room temperature under it and the mode,
/// heating, cooling or idle, worked out from both. The mode also tints a soft glow behind the
/// dial, which pulses while it heats or cools, and stays still with Reduce Motion. A small dot on
/// the arc marks the room temperature.
///
/// Values are in degrees Celsius, and the dial shows them in the unit of the locale, stepping by
/// half degrees of that unit. A touch on the ring takes the value under it, and past either end
/// the thumb stays at that end without jumping across the gap. The dial runs clockwise in every
/// language, so it does not mirror right to left. VoiceOver reads it as an adjustable control.
/// Give it a width with `frame(width:)`; the digits grow with the dial.
struct ThermostatDial: View {
    /// The temperature to reach, in degrees Celsius, inside `range`. The dial writes it.
    @Binding var target: Double
    /// The temperature of the room now, in degrees Celsius.
    var current: Double
    /// The coolest and the warmest targets, in degrees Celsius, at the two ends of the arc.
    var range: ClosedRange<Double> = 10...30
    /// The distance between targets in the unit shown, Celsius or Fahrenheit.
    var step = 0.5
    /// The name VoiceOver reads for the dial.
    var label: LocalizedStringResource = "Thermostat"

    private let arcWidth = 0.1
    private let tickCount = 55
    private let minimumButton: CGFloat = 44

    @State private var dragAngle: Double?
    @State private var lastFinger: Double?
    @GestureState private var isDragging = false
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var unit: UnitTemperature { ThermostatDialLogic.unit(for: locale) }
    private var mode: ThermostatDialMode { ThermostatDialLogic.mode(target: target, current: current) }

    var body: some View {
        GeometryReader { proxy in
            dial(diameter: min(proxy.size.width, proxy.size.height), size: proxy.size)
        }
        .aspectRatio(1, contentMode: .fit)
        // A thermostat turns clockwise in every language, and a gesture is not mirrored either.
        .environment(\.layoutDirection, .leftToRight)
        .sensoryFeedback(.selection, trigger: target) { _, _ in isDragging }
        .onChange(of: isDragging) { _, dragging in
            if !dragging { endDrag() }
        }
    }

    private func dial(diameter: CGFloat, size: CGSize) -> some View {
        let line = diameter * arcWidth
        let thumb = line * 1.2
        let radius = diameter / 2 - thumb / 2
        let targetAngle = ThermostatDialLogic.angle(for: target, in: range)
        let currentAngle = ThermostatDialLogic.angle(for: current, in: range)

        return ZStack {
            glow(diameter: diameter)
                .animation(reduceMotion ? nil : .smooth, value: mode)

            ZStack {
                ThermostatDialArc(from: -ThermostatDialLogic.sweep / 2, to: ThermostatDialLogic.sweep / 2)
                    .stroke(gradient, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .padding(thumb / 2)

                ThermostatDialTicks(count: tickCount, length: diameter * 0.035)
                    .stroke(.tertiary, style: StrokeStyle(lineWidth: max(diameter / 150, 1), lineCap: .round))
                    .padding(thumb / 2 + line / 2 + diameter * 0.03)
                ThermostatDialTicks(count: tickCount, length: diameter * 0.035, from: min(targetAngle, currentAngle), to: max(targetAngle, currentAngle))
                    .stroke(mode == .idle ? AnyShapeStyle(.secondary) : AnyShapeStyle(mode.color), style: StrokeStyle(lineWidth: max(diameter / 100, 1.5), lineCap: .round))
                    .padding(thumb / 2 + line / 2 + diameter * 0.03)

                Circle()
                    .fill(.white)
                    .overlay { Circle().strokeBorder(.black.opacity(0.4), lineWidth: max(diameter / 200, 1)) }
                    .frame(width: line * 0.36, height: line * 0.36)
                    .offset(y: -radius)
                    .rotationEffect(.degrees(currentAngle))

                Circle()
                    .fill(.white)
                    .overlay { Circle().fill(mode.color.opacity(mode == .idle ? 0 : 0.9)).padding(thumb * 0.3) }
                    .frame(width: thumb, height: thumb)
                    .shadow(color: .black.opacity(0.3), radius: thumb * 0.12, y: thumb * 0.06)
                    .offset(y: -radius)
                    .rotationEffect(.degrees(targetAngle))

                readout(diameter: diameter)
                    .animation(reduceMotion ? nil : .smooth, value: mode)
                    .allowsHitTesting(false)
            }
            .frame(width: size.width, height: size.height)
            .contentShape(ThermostatDialLogic.touchArea(in: size))
            .gesture(drag(in: size))
            .contentShape(.accessibility, Path(CGRect(x: 0, y: 0, width: size.width, height: size.height / 2 + diameter * 0.32)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(label))
            .accessibilityValue(Text("\(ThermostatDialLogic.spoken(target, unit: unit, locale: locale)), \(Text(mode.title)), now \(ThermostatDialLogic.spoken(current, unit: unit, locale: locale))"))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: move(by: 1)
                case .decrement: move(by: -1)
                @unknown default: break
                }
            }

            HStack(spacing: diameter * 0.1) {
                stepButton(by: -1, systemImage: "minus", label: "Lower the temperature", diameter: diameter)
                    .disabled(target <= range.lowerBound)
                stepButton(by: 1, systemImage: "plus", label: "Raise the temperature", diameter: diameter)
                    .disabled(target >= range.upperBound)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(width: size.width, height: size.height)
    }

    private var gradient: AngularGradient {
        let gap = (360 - ThermostatDialLogic.sweep) / 360 / 2
        return AngularGradient(
            stops: [
                .init(color: .blue, location: gap),
                .init(color: .cyan, location: 0.42),
                .init(color: Color(red: 1, green: 0.78, blue: 0.3), location: 0.58),
                .init(color: .orange, location: 0.75),
                .init(color: Color(red: 1, green: 0.42, blue: 0.2), location: 1 - gap),
            ],
            center: .center,
            startAngle: .degrees(90),
            endAngle: .degrees(450)
        )
    }

    private func glow(diameter: CGFloat) -> some View {
        let pulses = mode != .idle && !reduceMotion
        return Circle()
            .fill(mode.color.opacity(mode == .idle ? 0.18 : 0.35))
            .blur(radius: diameter * 0.1)
            .phaseAnimator([false, true]) { content, phase in
                content
                    .opacity(pulses && phase ? 0.55 : 1)
                    .scaleEffect(pulses && phase ? 0.92 : 1)
            } animation: { _ in .easeInOut(duration: 1.6) }
            .accessibilityHidden(true)
    }

    private func readout(diameter: CGFloat) -> some View {
        VStack(spacing: diameter * 0.01) {
            Label { Text(mode.title) } icon: { Image(systemName: mode.systemImage) }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(mode == .idle ? AnyShapeStyle(.secondary) : AnyShapeStyle(mode.color))
                .contentTransition(.opacity)
            Text(ThermostatDialLogic.digits(target, unit: unit, locale: locale))
                .font(.system(size: diameter * 0.2, weight: .medium, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(value: target))
            Text("Now \(ThermostatDialLogic.digits(current, unit: unit, locale: locale))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.4)
        .frame(width: diameter * 0.46)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func stepButton(by steps: Int, systemImage: String, label: LocalizedStringResource, diameter: CGFloat) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy) { move(by: steps) }
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: diameter * 0.055, weight: .semibold))
                .frame(width: max(diameter * 0.15, minimumButton), height: max(diameter * 0.15, minimumButton))
                .background(.fill.tertiary, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    private func drag(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { drag in
                guard let finger = ThermostatDialLogic.angle(of: drag.location, in: size) else { return }
                let angle = dragAngle.map { ThermostatDialLogic.turned($0, from: lastFinger ?? finger, to: finger) } ?? finger
                dragAngle = angle
                lastFinger = finger
                set(ThermostatDialLogic.value(atAngle: angle, in: range, step: step, unit: unit))
            }
            .onEnded { _ in endDrag() }
    }

    private func move(by steps: Int) {
        set(ThermostatDialLogic.stepped(target, by: steps, in: range, step: step, unit: unit))
    }

    private func set(_ new: Double) {
        if new != target { target = new }
    }

    private func endDrag() {
        dragAngle = nil
        lastFinger = nil
    }
}

/// The part of a circle between two angles, in degrees clockwise from twelve o'clock.
nonisolated struct ThermostatDialArc: Shape {
    var from: Double
    var to: Double

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addArc(
                center: CGPoint(x: rect.midX, y: rect.midY),
                radius: min(rect.width, rect.height) / 2,
                startAngle: .degrees(from - 90),
                endAngle: .degrees(to - 90),
                clockwise: false
            )
        }
    }
}

/// Marks spread evenly along the arc of a ``ThermostatDial``, drawn inward from the edge, only
/// where they fall between two angles.
nonisolated struct ThermostatDialTicks: Shape {
    var count: Int
    var length: CGFloat
    var from = -ThermostatDialLogic.sweep / 2
    var to = ThermostatDialLogic.sweep / 2

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(from, to) }
        set { (from, to) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        for index in 0..<max(count, 0) {
            let share = count > 1 ? Double(index) / Double(count - 1) : 0.5
            let angle = (share - 0.5) * ThermostatDialLogic.sweep
            guard angle >= from - 0.01, angle <= to + 0.01 else { continue }
            let direction = CGPoint(x: sin(angle * .pi / 180), y: -cos(angle * .pi / 180))
            path.move(to: CGPoint(x: rect.midX + direction.x * radius, y: rect.midY + direction.y * radius))
            path.addLine(to: CGPoint(x: rect.midX + direction.x * (radius - length), y: rect.midY + direction.y * (radius - length)))
        }
        return path
    }
}

// MARK: - Demo

struct ThermostatDialDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var target = 20.0
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title3) private var iconSize = 44.0

    private let indoor = 20.0
    private let range = 10.0...30.0
    private static let targets = [22.5, 18.5, 24, 17, 21.5, 20]

    var body: some View {
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            let unit = ThermostatDialLogic.unit(for: locale)
            while isAutoPlaying {
                for next in Self.targets {
                    try? await Task.sleep(for: .seconds(reduceMotion ? 1.3 : 0.6))
                    guard !Task.isCancelled, isAutoPlaying else { return }
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.9)) {
                        target = ThermostatDialLogic.snapped(next, in: range, step: 0.5, unit: unit)
                    }
                    try? await Task.sleep(for: .seconds(reduceMotion ? 0 : 1.2))
                }
                guard !reduceMotion else { return }
            }
        }
    }

    private var card: some View {
        let stats = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))

        return VStack(spacing: 28) {
            HStack(spacing: 12) {
                Image(systemName: "sofa.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: iconSize, height: iconSize)
                    .background(.orange.gradient, in: .rect(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Living Room")
                        .font(.title2.bold())
                    Text("Thermostat · Schedule on")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            ThermostatDial(target: $target, current: indoor, range: range, label: "Living room thermostat")
                .frame(maxWidth: 300)

            stats {
                stat("Humidity", value: Text(0.46.formatted(.percent)), systemImage: "humidity.fill")
                stat("Outside", value: Text(Measurement(value: 10, unit: UnitTemperature.celsius).formatted(.measurement(width: .narrow, usage: .weather))), systemImage: "cloud.sun.fill")
                stat("Fan", value: Text("Auto"), systemImage: "fan.fill")
            }
        }
        .padding(24)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 32))
        .padding(16)
        .frame(maxHeight: .infinity)
    }

    private func stat(_ title: LocalizedStringResource, value: Text, systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label { Text(title) } icon: { Image(systemName: systemImage) }
                .font(.caption)
                .foregroundStyle(.secondary)
            value
                .font(.headline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.fill.quaternary, in: .rect(cornerRadius: 16))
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
    ThermostatDialDemo()
}
