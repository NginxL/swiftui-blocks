// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum SunArcTrackerPhase: Sendable {
    case beforeSunrise, daylight, afterSunset
}

nonisolated enum SunArcTrackerLogic {
    /// How far down the drawing the horizon sits, from 0 at the top to 1 at the bottom.
    static let horizon = 0.68

    /// How far through `day` a time is, from 0 at its start to 1 at its end.
    static func fraction(of time: Date, in day: DateInterval) -> Double {
        guard day.duration > 0 else { return 0 }
        return min(max(time.timeIntervalSince(day.start) / day.duration, 0), 1)
    }

    /// The time at a fraction of `day`, from its start to its last minute.
    ///
    /// The end of the day is midnight of the next one, so it stops a minute short of it.
    static func time(at fraction: Double, in day: DateInterval) -> Date {
        guard fraction.isFinite else { return day.start }
        let last = max(day.duration - 60, 0)
        return day.start.addingTimeInterval(min(max(fraction, 0) * day.duration, last))
    }

    /// Whether the sun is up at a time. Sunrise counts as day and sunset as night.
    static func phase(of time: Date, sunrise: Date, sunset: Date) -> SunArcTrackerPhase {
        if time < sunrise { return .beforeSunrise }
        return time < sunset ? .daylight : .afterSunset
    }

    /// The daylight still to come at a time: all of it before sunrise, none after sunset.
    static func daylightLeft(at time: Date, sunrise: Date, sunset: Date) -> TimeInterval {
        max(sunset.timeIntervalSince(max(time, sunrise)), 0)
    }

    /// How high the sun is at a fraction of the day, from 1 at noon to -1 in the middle of the night.
    ///
    /// It is 0 at `sunrise` and `sunset`, both fractions of the same day. The night runs from
    /// sunset past midnight to sunrise, so the curve meets itself at the two edges of the day. A
    /// sunset at or before sunrise leaves the whole day below the horizon.
    static func height(at fraction: Double, sunrise: Double, sunset: Double) -> Double {
        guard fraction.isFinite, sunrise.isFinite, sunset.isFinite else { return 0 }
        let fraction = min(max(fraction, 0), 1)
        let sunrise = min(max(sunrise, 0), 1)
        let sunset = min(max(sunset, 0), 1)
        guard sunset > sunrise else { return -sin(.pi * fraction) }

        if fraction >= sunrise, fraction <= sunset {
            return sin(.pi * (fraction - sunrise) / (sunset - sunrise))
        }
        let night = 1 - (sunset - sunrise)
        let intoNight = fraction > sunset ? fraction - sunset : fraction + 1 - sunset
        return -sin(.pi * intoNight / night)
    }

    /// The height of the horizon line in `rect`.
    static func horizonY(in rect: CGRect) -> CGFloat {
        rect.minY + rect.height * horizon
    }

    /// Where the sun is drawn in `rect` at a fraction of the day: noon touches the top, the middle
    /// of the night the bottom.
    static func point(at fraction: Double, sunrise: Double, sunset: Double, in rect: CGRect) -> CGPoint {
        let height = self.height(at: fraction, sunrise: sunrise, sunset: sunset)
        let horizonY = horizonY(in: rect)
        let reach = height >= 0 ? horizonY - rect.minY : rect.maxY - horizonY
        let x = rect.minX + rect.width * min(max(fraction.isFinite ? fraction : 0, 0), 1)
        return CGPoint(x: x, y: horizonY - CGFloat(height) * reach)
    }

    /// The fraction of the day under a touch at `x` in `rect`: the inverse of ``point(at:sunrise:sunset:in:)``.
    static func fraction(atX x: CGFloat, in rect: CGRect) -> Double {
        guard rect.width > 0, x.isFinite else { return 0 }
        return min(max(Double((x - rect.minX) / rect.width), 0), 1)
    }

    /// Whether a drag that has moved by `translation` scrubs the time: only one that is mostly
    /// sideways, so a vertical one is left to an enclosing scroll view.
    static func isScrub(_ translation: CGSize) -> Bool {
        abs(translation.width) > abs(translation.height)
    }
}

/// A sunrise to sunset arc with the sun where `time` puts it, like the one in a weather app.
///
/// The arc fills in bright up to the sun, and before sunrise and after sunset the sun carries on
/// below the horizon on a dimmer path. Under it are the times of sunrise and sunset, the daylight
/// left and the length of the day. Drag along the arc to move the sun through the day.
///
/// Change `time` inside `withAnimation` and the sun glides along the arc. With Reduce Motion it
/// jumps. The arc reads from left to right in every language, like a clock. VoiceOver reads the
/// time, sunrise, sunset and the daylight left, and swiping up or down moves the time by a quarter
/// of an hour.
struct SunArcTracker: View {
    /// When the sun rises. Its day, in the environment's calendar, is the day the arc shows.
    let sunrise: Date
    /// When the sun sets, later the same day. A sunset at or before sunrise leaves the sun below the
    /// horizon all day.
    let sunset: Date
    /// The moment the sun marks. The tracker writes it, inside the day, while someone drags.
    @Binding var time: Date
    /// What VoiceOver calls the tracker.
    var label: LocalizedStringResource = "Daylight"

    private let inset: CGFloat = 14
    private let lineWidth: CGFloat = 3
    private let sunRadius: CGFloat = 9
    private let scrubStep: TimeInterval = 15 * 60

    @State private var size = CGSize.zero
    @Environment(\.calendar) private var calendar
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let day = calendar.dateInterval(of: .day, for: sunrise) ?? DateInterval(start: sunrise, duration: 24 * 3600)
        let left = SunArcTrackerLogic.daylightLeft(at: time, sunrise: sunrise, sunset: sunset)

        VStack(spacing: 18) {
            arc(day: day)
                .aspectRatio(2, contentMode: .fit)
            details(left: left)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text("\(time, format: Self.clock). Sunrise \(sunrise, format: Self.clock), sunset \(sunset, format: Self.clock). \(Self.length(left, width: .wide)) of daylight left."))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: move(by: scrubStep, in: day)
            case .decrement: move(by: -scrubStep, in: day)
            @unknown default: break
            }
        }
    }

    private func move(by seconds: TimeInterval, in day: DateInterval) {
        time = SunArcTrackerLogic.time(at: SunArcTrackerLogic.fraction(of: time + seconds, in: day), in: day)
    }

    private func arc(day: DateInterval) -> some View {
        let rise = SunArcTrackerLogic.fraction(of: sunrise, in: day)
        let set = SunArcTrackerLogic.fraction(of: sunset, in: day)
        let now = SunArcTrackerLogic.fraction(of: time, in: day)
        let travelled = min(max(now, rise), max(set, rise))
        let isUp = SunArcTrackerLogic.phase(of: time, sunrise: sunrise, sunset: sunset) == .daylight
        let dimmed = Color.secondary.opacity(0.35)
        let night = StrokeStyle(lineWidth: lineWidth / 2, lineCap: .round, dash: [2, 5])
        let glow = LinearGradient(colors: [.orange, .yellow], startPoint: .leading, endPoint: .trailing)

        return ZStack {
            SunArcTrackerHorizon(inset: inset)
                .stroke(Color.secondary.opacity(0.5), lineWidth: 1)

            SunArcTrackerCurve(sunrise: rise, sunset: set, from: rise, to: travelled, inset: inset, isClosed: true)
                .fill(LinearGradient(colors: [.yellow.opacity(0.3), .yellow.opacity(0)], startPoint: .top, endPoint: .bottom))

            SunArcTrackerCurve(sunrise: rise, sunset: set, from: 0, to: rise, inset: inset)
                .stroke(dimmed, style: night)
            SunArcTrackerCurve(sunrise: rise, sunset: set, from: set, to: 1, inset: inset)
                .stroke(dimmed, style: night)

            SunArcTrackerCurve(sunrise: rise, sunset: set, from: rise, to: set, inset: inset)
                .stroke(dimmed, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))

            SunArcTrackerCurve(sunrise: rise, sunset: set, from: rise, to: travelled, inset: inset)
                .stroke(glow, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))

            SunArcTrackerSun(sunrise: rise, sunset: set, fraction: now, inset: inset, radius: sunRadius * 2)
                .fill(Color.yellow.opacity(isUp ? 0.35 : 0))
                .blur(radius: sunRadius / 2)

            SunArcTrackerSun(sunrise: rise, sunset: set, fraction: now, inset: inset, radius: sunRadius)
                .fill(isUp ? Color.yellow : Color.orange.opacity(0.45))
                .shadow(color: .orange.opacity(isUp ? 0.9 : 0), radius: sunRadius)
        }
        .transaction { if reduceMotion { $0.animation = nil } }
        .contentShape(.rect)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .gesture(SunArcTrackerScrubGesture { scrub(toX: $0, in: day) })
        .onTapGesture(coordinateSpace: .local) { scrub(toX: $0.x, in: day) }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func scrub(toX x: CGFloat, in day: DateInterval) {
        let area = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset)
        time = SunArcTrackerLogic.time(at: SunArcTrackerLogic.fraction(atX: x, in: area), in: day)
    }

    private func details(left: TimeInterval) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        let isStacked = dynamicTypeSize.isAccessibilitySize

        return layout {
            event("Sunrise", systemImage: "sunrise.fill", at: sunrise)
                .frame(maxWidth: isStacked ? .infinity : nil, alignment: .leading)

            VStack(alignment: isStacked ? .leading : .center, spacing: 2) {
                Text("Daylight left")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(Self.length(left))
                    .font(.headline)
                    .contentTransition(.numericText())
                Text("Day length \(Self.length(sunset.timeIntervalSince(sunrise)))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(isStacked ? .leading : .center)
            .frame(maxWidth: .infinity, alignment: isStacked ? .leading : .center)
            .environment(\.layoutDirection, layoutDirection)

            event("Sunset", systemImage: "sunset.fill", at: sunset)
                .frame(maxWidth: isStacked ? .infinity : nil, alignment: isStacked ? .leading : .trailing)
        }
        .monospacedDigit()
        // In a row, sunrise stays under the left end of the arc and sunset under the right.
        .environment(\.layoutDirection, isStacked ? layoutDirection : .leftToRight)
    }

    private func event(_ title: LocalizedStringResource, systemImage: String, at date: Date) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage)
                    .symbolRenderingMode(.multicolor)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(date, format: Self.clock)
                .font(.headline)
        }
        .environment(\.layoutDirection, layoutDirection)
    }

    private static let clock = Date.FormatStyle.dateTime.hour().minute()

    private static func length(_ seconds: TimeInterval, width: Duration.UnitsFormatStyle.UnitWidth = .narrow) -> String {
        Duration.seconds(max(seconds, 0)).formatted(.units(allowed: [.hours, .minutes], width: width))
    }
}

/// A pan that only begins when it moves sideways, so a vertical one scrolls an enclosing scroll
/// view: a SwiftUI `DragGesture` on the arc would take the touch from it.
private struct SunArcTrackerScrubGesture: UIGestureRecognizerRepresentable {
    let onChange: (CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        guard recognizer.state == .began || recognizer.state == .changed else { return }
        onChange(context.converter.localLocation.x)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let moved = pan.translation(in: pan.view)
            return SunArcTrackerLogic.isScrub(CGSize(width: moved.x, height: moved.y))
        }
    }
}

nonisolated struct SunArcTrackerCurve: Shape {
    var sunrise: Double
    var sunset: Double
    var from: Double
    var to: Double
    var inset: CGFloat
    /// Closes the stretch down to the horizon, to fill the sky under it.
    var isClosed = false

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(from, to) }
        set { (from, to) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let area = rect.insetBy(dx: inset, dy: inset)
        var path = Path()
        guard to > from, area.width > 0 else { return path }

        let count = max(Int((to - from) * 200), 2)
        let points = (0...count).map { index in
            SunArcTrackerLogic.point(at: from + (to - from) * Double(index) / Double(count), sunrise: sunrise, sunset: sunset, in: area)
        }
        path.addLines(points)
        if isClosed, let first = points.first, let last = points.last {
            let horizonY = SunArcTrackerLogic.horizonY(in: area)
            path.addLine(to: CGPoint(x: last.x, y: horizonY))
            path.addLine(to: CGPoint(x: first.x, y: horizonY))
            path.closeSubpath()
        }
        return path
    }
}

nonisolated struct SunArcTrackerSun: Shape {
    var sunrise: Double
    var sunset: Double
    var fraction: Double
    var inset: CGFloat
    var radius: CGFloat

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let center = SunArcTrackerLogic.point(at: fraction, sunrise: sunrise, sunset: sunset, in: rect.insetBy(dx: inset, dy: inset))
        return Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}

nonisolated struct SunArcTrackerHorizon: Shape {
    var inset: CGFloat

    func path(in rect: CGRect) -> Path {
        let y = SunArcTrackerLogic.horizonY(in: rect.insetBy(dx: inset, dy: inset))
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: y))
        path.addLine(to: CGPoint(x: rect.maxX, y: y))
        return path
    }
}

// MARK: - Demo

struct SunArcTrackerDemo: View {
    private static let today = Calendar.current.startOfDay(for: .now)
    private let sunrise = Self.at(hour: 7, minute: 12)
    private let sunset = Self.at(hour: 18, minute: 47)

    @State private var time = Self.at(hour: 3, minute: 30)
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ViewThatFits(in: .vertical) {
            tile
            ScrollView { tile }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task(id: reduceMotion) {
            guard !reduceMotion else {
                time = Self.at(hour: 14, minute: 20)
                return
            }
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(0.6))
                guard !Task.isCancelled, isAutoPlaying else { return }
                let next = time.addingTimeInterval(50 * 60)
                if Calendar.current.isDate(next, inSameDayAs: Self.today) {
                    withAnimation(.linear(duration: 0.6)) { time = next }
                } else {
                    time = Self.today
                }
            }
        }
    }

    private var tile: some View {
        let isUp = SunArcTrackerLogic.phase(of: time, sunrise: sunrise, sunset: sunset) == .daylight

        return VStack(alignment: .leading, spacing: 14) {
            Label("Sun", systemImage: "sun.horizon.fill")
                .font(.caption.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)

            Text(time, format: .dateTime.hour().minute())
                .font(.system(.largeTitle, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText())
                .accessibilityHidden(true)

            SunArcTracker(sunrise: sunrise, sunset: sunset, time: $time, label: "Sun in Harbor Town")

            Text("Drag along the arc to explore the day.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .background {
            ZStack {
                LinearGradient(colors: [Color(red: 0.05, green: 0.07, blue: 0.2), Color(red: 0.17, green: 0.2, blue: 0.4)], startPoint: .top, endPoint: .bottom)
                LinearGradient(colors: [Color(red: 0.1, green: 0.32, blue: 0.66), Color(red: 0.25, green: 0.5, blue: 0.8)], startPoint: .top, endPoint: .bottom)
                    .opacity(isUp ? 1 : 0)
            }
            .animation(.easeInOut(duration: 1.2), value: isUp)
        }
        .clipShape(.rect(cornerRadius: 28))
        .environment(\.colorScheme, .dark)
        .padding(16)
    }

    private static func at(hour: Int, minute: Int) -> Date {
        today.addingTimeInterval(TimeInterval(hour * 3600 + minute * 60))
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
    SunArcTrackerDemo()
}
