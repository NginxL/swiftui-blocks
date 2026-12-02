// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum AnalogClockTimePickerMode: Equatable, Sendable {
    case hour, minute
}

nonisolated enum AnalogClockTimePickerPeriod: Equatable, Sendable, CaseIterable {
    case am, pm

    var title: LocalizedStringResource {
        switch self {
        case .am: "AM"
        case .pm: "PM"
        }
    }
}

nonisolated enum AnalogClockTimePickerLogic {
    static let hoursOnFace = 12
    static let hoursInDay = 24
    static let minutesInHour = 60
    static let degreesPerHour = 30.0
    static let degreesPerMinute = 6.0
    /// How far from the center the outer and inner rings of numbers sit, as a fraction of the radius.
    static let outerRing = 0.8
    static let innerRing = 0.52

    /// Degrees clockwise from twelve o'clock, from 0 up to 360, of a point measured from the
    /// center with y growing downward.
    static func angle(x: Double, y: Double) -> Double {
        let degrees = atan2(x, -y) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }

    /// The number of the ring nearest to `angle`, from 1 to 12, with 12 at the top.
    static func ringHour(at angle: Double) -> Int {
        let slot = Int((angle / degreesPerHour).rounded()) % hoursOnFace
        return slot == 0 ? hoursOnFace : slot
    }

    /// The minute nearest to `angle`, a multiple of `step` from 0 to 59, or 0 when twelve is nearer.
    static func minute(at angle: Double, step: Int) -> Int {
        let step = min(max(step, 1), minutesInHour)
        let value = angle / degreesPerMinute
        let nearest = Int((value / Double(step)).rounded()) * step
        let isNearerTwelve = Double(minutesInHour) - value < abs(value - Double(nearest))
        return nearest >= minutesInHour || isNearerTwelve ? 0 : nearest
    }

    /// Whether a touch `distance` from the center is nearer the inner ring than the outer one.
    static func isInnerRing(distance: Double, radius: Double) -> Bool {
        radius > 0 && distance < radius * (outerRing + innerRing) / 2
    }

    /// The hour of the day for a number of the twenty-four-hour face: 1 to 12 outside, 13 to 23
    /// and midnight inside.
    static func hour(ringHour: Int, isInner: Bool) -> Int {
        let slot = ringHour % hoursOnFace
        if isInner { return slot == 0 ? 0 : slot + hoursOnFace }
        return slot == 0 ? hoursOnFace : slot
    }

    /// Whether `hour` is drawn on the inner ring of the twenty-four-hour face.
    static func isOnInnerRing(hour: Int) -> Bool {
        hour == 0 || hour > hoursOnFace
    }

    static func uses24Hours(_ cycle: Locale.HourCycle) -> Bool {
        cycle == .zeroToTwentyThree || cycle == .oneToTwentyFour
    }

    /// The hour of the day, from 0 to 23, for an hour from 1 to 12 and its period.
    static func hour(twelveHour: Int, period: AnalogClockTimePickerPeriod) -> Int {
        twelveHour % hoursOnFace + (period == .pm ? hoursOnFace : 0)
    }

    static func twelveHour(of hour: Int) -> Int {
        let slot = hour % hoursOnFace
        return slot == 0 ? hoursOnFace : slot
    }

    static func period(of hour: Int) -> AnalogClockTimePickerPeriod {
        hour >= hoursOnFace ? .pm : .am
    }

    /// The same hour on the face, moved to `period`.
    static func hour(_ hour: Int, in period: AnalogClockTimePickerPeriod) -> Int {
        self.hour(twelveHour: twelveHour(of: hour), period: period)
    }

    static func handAngle(hour: Int) -> Double {
        Double(hour % hoursOnFace) * degreesPerHour
    }

    static func handAngle(minute: Int) -> Double {
        Double(minute % minutesInHour) * degreesPerMinute
    }

    /// The angle to animate to from `current` so the hand reaches `target` the short way round.
    static func turn(from current: Double, to target: Double) -> Double {
        var delta = (target - current).truncatingRemainder(dividingBy: 360)
        if delta > 180 { delta -= 360 }
        if delta <= -180 { delta += 360 }
        return current + delta
    }

    /// The next or previous hour, wrapping around the day.
    static func adjustedHour(_ hour: Int, forward: Bool) -> Int {
        (hour + (forward ? 1 : -1) + hoursInDay) % hoursInDay
    }

    /// The next or previous multiple of `step`, wrapping around the hour through 0.
    static func adjustedMinute(_ minute: Int, step: Int, forward: Bool) -> Int {
        let step = min(max(step, 1), minutesInHour)
        if forward {
            let next = (minute / step + 1) * step
            return next >= minutesInHour ? 0 : next
        }
        if minute <= 0 { return (minutesInHour - 1) / step * step }
        return minute % step == 0 ? minute - step : minute / step * step
    }
}

/// A time picker with a clock face: drag the hand to the hour, then to the minute.
///
/// The header shows the time; tap the hour or the minute to show its face. Releasing the hand
/// on an hour turns the face to the minutes, which snap to ``minuteStep``. When the locale of
/// the environment uses twelve hours, an AM and PM switch sits next to the time; when it uses
/// twenty-four, the face has an inner ring from 13 to 23 and midnight, written 00.
///
/// The face is never mirrored right to left, like a real clock. A haptic ticks at each value
/// the person picks, not when the bindings change from code.
/// VoiceOver reads the hour and the minute as two adjustable elements. With Reduce Motion on,
/// the hand jumps and the faces crossfade.
struct AnalogClockTimePicker: View {
    /// The hour picked, from 0 to 23.
    @Binding var hour: Int
    /// The minute picked, from 0 to 59. A value off the steps is shown as it is.
    @Binding var minute: Int
    /// The minutes the hand snaps to, from 1 to 60. The face always numbers every five.
    var minuteStep = 5
    /// The color of the hand, of the selected part of the time and of the period.
    var tint: Color = .accentColor

    @State private var mode = AnalogClockTimePickerMode.hour
    @State private var ownHour: Int?
    @State private var ownMinute: Int?
    @State private var pickCount = 0
    @Environment(\.locale) private var locale
    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private typealias Logic = AnalogClockTimePickerLogic
    private let cornerRadius = 14.0
    /// How far the touch area of AM and PM reaches past each chip, and toward the other one.
    private let touchOutset = 13.0
    private let touchInset = 3.0

    var body: some View {
        let uses24Hours = Logic.uses24Hours(locale.hourCycle)

        VStack(spacing: 24) {
            header(uses24Hours: uses24Hours)

            ZStack {
                AnalogClockTimePickerDial(mode: mode, hour: hour, minute: minute, minuteStep: minuteStep, uses24Hours: uses24Hours, tint: tint) { value in
                    if mode == .hour { setHour(value) } else { setMinute(value) }
                } onRelease: {
                    if mode == .hour { show(.minute) }
                }
                .id(mode)
                .transition(reduceMotion ? .opacity : .scale(scale: 0.85).combined(with: .opacity))
            }
            .frame(maxWidth: 300)
        }
        .sensoryFeedback(.selection, trigger: pickCount)
        .onChange(of: hour) { _, new in
            if new != ownHour { show(.hour) }
            ownHour = nil
        }
        .onChange(of: minute) { _, new in
            if new != ownMinute { show(.minute) }
            ownMinute = nil
        }
    }

    private func header(uses24Hours: Bool) -> some View {
        let hourText = uses24Hours
            ? hour.formatted(.number.precision(.integerLength(2)))
            : Logic.twelveHour(of: hour).formatted()

        return HStack(spacing: 16) {
            HStack(spacing: 6) {
                field(.hour, text: hourText)
                    .accessibilityLabel(Text("Hour"))
                    .accessibilityValue(Text(date, format: .dateTime.hour()))
                    .accessibilityAdjustableAction { direction in
                        setHour(Logic.adjustedHour(hour, forward: direction == .increment))
                    }
                Text(verbatim: ":")
                    .accessibilityHidden(true)
                field(.minute, text: minute.formatted(.number.precision(.integerLength(2))))
                    .accessibilityLabel(Text("Minute"))
                    .accessibilityValue(Text(minute.formatted()))
                    .accessibilityAdjustableAction { direction in
                        setMinute(Logic.adjustedMinute(minute, step: minuteStep, forward: direction == .increment))
                    }
            }
            .font(.system(.largeTitle, design: .rounded, weight: .semibold).monospacedDigit())
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(1)

            if !uses24Hours {
                periodSwitch
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func field(_ field: AnalogClockTimePickerMode, text: String) -> some View {
        let isSelected = mode == field

        return Button {
            show(field)
        } label: {
            Text(text)
                .contentTransition(reduceMotion ? .opacity : .numericText())
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .foregroundStyle(isSelected ? tint : .primary)
                .background(isSelected ? AnyShapeStyle(tint.opacity(0.16)) : AnyShapeStyle(.fill.tertiary), in: .rect(cornerRadius: cornerRadius))
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? nil : .snappy, value: text)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var periodSwitch: some View {
        let current = Logic.period(of: hour)

        return VStack(spacing: 6) {
            ForEach(AnalogClockTimePickerPeriod.allCases, id: \.self) { period in
                let isSelected = period == current
                let touch = EdgeInsets(top: period == .am ? touchOutset : touchInset, leading: touchOutset, bottom: period == .am ? touchInset : touchOutset, trailing: touchOutset)

                Button {
                    setHour(Logic.hour(hour, in: period))
                } label: {
                    Text(period.title)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .foregroundStyle(isSelected ? tint : .secondary)
                        .background(isSelected ? AnyShapeStyle(tint.opacity(0.16)) : AnyShapeStyle(.fill.quaternary), in: .rect(cornerRadius: cornerRadius / 2))
                        .padding(touch)
                        .contentShape(.rect)
                        .padding(EdgeInsets(top: -touch.top, leading: -touch.leading, bottom: -touch.bottom, trailing: -touch.trailing))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private var date: Date {
        calendar.date(from: DateComponents(hour: hour, minute: minute)) ?? .now
    }

    private func setHour(_ value: Int) {
        guard value != hour else { return }
        ownHour = value
        hour = value
        pickCount += 1
    }

    private func setMinute(_ value: Int) {
        guard value != minute else { return }
        ownMinute = value
        minute = value
        pickCount += 1
    }

    private func show(_ newMode: AnalogClockTimePickerMode) {
        guard newMode != mode else { return }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .snappy) { mode = newMode }
    }
}

private struct AnalogClockTimePickerLabel: Identifiable {
    var id: Int
    var text: String
    var angle: Double
    var isInner: Bool
}

private struct AnalogClockTimePickerDial: View {
    let mode: AnalogClockTimePickerMode
    let hour: Int
    let minute: Int
    let minuteStep: Int
    let uses24Hours: Bool
    let tint: Color
    let onPick: (Int) -> Void
    let onRelease: () -> Void

    @State private var handAngle: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private typealias Logic = AnalogClockTimePickerLogic
    private let knobFraction = 0.24

    init(mode: AnalogClockTimePickerMode, hour: Int, minute: Int, minuteStep: Int, uses24Hours: Bool, tint: Color, onPick: @escaping (Int) -> Void, onRelease: @escaping () -> Void) {
        self.mode = mode
        self.hour = hour
        self.minute = minute
        self.minuteStep = minuteStep
        self.uses24Hours = uses24Hours
        self.tint = tint
        self.onPick = onPick
        self.onRelease = onRelease
        _handAngle = State(initialValue: mode == .hour ? Logic.handAngle(hour: hour) : Logic.handAngle(minute: minute))
    }

    private var target: Double {
        mode == .hour ? Logic.handAngle(hour: hour) : Logic.handAngle(minute: minute)
    }

    private var isInner: Bool {
        mode == .hour && uses24Hours && Logic.isOnInnerRing(hour: hour)
    }

    var body: some View {
        GeometryReader { proxy in
            let radius = min(proxy.size.width, proxy.size.height) / 2
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let length = radius * (isInner ? Logic.innerRing : Logic.outerRing)
            let knob = radius * knobFraction

            ZStack {
                Circle()
                    .fill(.fill.tertiary)

                numbers(radius: radius)
                    .foregroundStyle(.primary)

                ZStack {
                    Capsule()
                        .fill(tint)
                        .frame(width: 2, height: length)
                        .offset(y: -length / 2)
                    Circle()
                        .fill(tint)
                        .frame(width: knob, height: knob)
                        .offset(y: -length)
                    Circle()
                        .fill(tint)
                        .frame(width: 8, height: 8)
                }
                .rotationEffect(.degrees(handAngle))

                numbers(radius: radius)
                    .foregroundStyle(AnalogClockTimePickerContrastingForeground(background: tint))
                    .mask {
                        Circle()
                            .frame(width: knob, height: knob)
                            .offset(y: -length)
                            .rotationEffect(.degrees(handAngle))
                    }
            }
            .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: isInner)
            .contentShape(.circle)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        pick(at: value.location, center: center, radius: radius)
                    }
                    .onEnded { _ in onRelease() }
            )
        }
        .aspectRatio(1, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
        .onChange(of: target) { _, new in
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
                handAngle = Logic.turn(from: handAngle, to: new)
            }
        }
        .accessibilityHidden(true)
    }

    private func numbers(radius: Double) -> some View {
        ZStack {
            ForEach(labels) { label in
                let distance = radius * (label.isInner ? Logic.innerRing : Logic.outerRing)
                let radians = label.angle * .pi / 180

                Text(label.text)
                    .font(label.isInner ? .footnote.weight(.medium) : .body.weight(.medium))
                    .monospacedDigit()
                    .offset(x: sin(radians) * distance, y: -cos(radians) * distance)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private var labels: [AnalogClockTimePickerLabel] {
        if mode == .minute {
            return stride(from: 0, to: Logic.minutesInHour, by: 5).map {
                AnalogClockTimePickerLabel(id: $0, text: $0.formatted(.number.precision(.integerLength(2))), angle: Logic.handAngle(minute: $0), isInner: false)
            }
        }
        let outer = (1...Logic.hoursOnFace).map {
            AnalogClockTimePickerLabel(id: $0, text: $0.formatted(), angle: Logic.handAngle(hour: $0), isInner: false)
        }
        guard uses24Hours else { return outer }
        let inner = (1...Logic.hoursOnFace).map { slot in
            let hour = Logic.hour(ringHour: slot, isInner: true)
            return AnalogClockTimePickerLabel(id: hour + Logic.hoursInDay, text: hour.formatted(.number.precision(.integerLength(2))), angle: Logic.handAngle(hour: hour), isInner: true)
        }
        return outer + inner
    }

    private func pick(at location: CGPoint, center: CGPoint, radius: Double) {
        let x = location.x - center.x
        let y = location.y - center.y
        let angle = Logic.angle(x: x, y: y)

        switch mode {
        case .hour:
            let ring = Logic.ringHour(at: angle)
            onPick(uses24Hours
                ? Logic.hour(ringHour: ring, isInner: Logic.isInnerRing(distance: hypot(x, y), radius: radius))
                : Logic.hour(twelveHour: ring, period: Logic.period(of: hour)))
        case .minute:
            onPick(Logic.minute(at: angle, step: minuteStep))
        }
    }
}

nonisolated struct AnalogClockTimePickerContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct AnalogClockTimePickerDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var hour = 6
    @State private var minute = 30
    @State private var isOn = true
    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let times = [(7, 30), (7, 45), (7, 15), (6, 15), (6, 30)]

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Wake up")
                        .font(.title2.bold())
                    Text("Weekdays")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle(isOn: $isOn) { Text("Alarm") }
                    .labelsHidden()
            }

            AnalogClockTimePicker(hour: $hour, minute: $minute, tint: .orange)
                .disabled(!isOn)
                .compositingGroup()
                .opacity(isOn ? 1 : 0.45)

            Label {
                Text(isOn ? "Rings at \(ringTime, format: .dateTime.hour().minute())" : "Alarm off")
            } icon: {
                Image(systemName: isOn ? "alarm.fill" : "alarm")
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
        }
        .padding(24)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 28))
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .tint(.orange)
        .animation(reduceMotion ? nil : .snappy, value: isOn)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            var index = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                (hour, minute) = times[index]
                index = (index + 1) % times.count
            }
        }
    }

    private var ringTime: Date {
        calendar.date(from: DateComponents(hour: hour, minute: minute)) ?? .now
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
    AnalogClockTimePickerDemo()
}
