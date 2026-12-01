// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// What a flight is doing, as the status pill of ``FlightProgressArc`` shows it.
nonisolated enum FlightProgressArcStatus: Hashable, Sendable {
    /// Flying to schedule.
    case onTime
    /// Running late by a number of minutes.
    case delayed(minutes: Int)
    /// On the ground at its destination.
    case landed

    /// The text of the pill, which VoiceOver also reads.
    var title: LocalizedStringResource {
        switch self {
        case .onTime: "On time"
        case .delayed(let minutes): "Delayed \(minutes) min"
        case .landed: "Landed"
        }
    }

    var color: Color {
        switch self {
        case .onTime: .green
        case .delayed: .orange
        case .landed: .blue
        }
    }
}

nonisolated enum FlightProgressArcLogic {
    /// A fraction of the trip kept between 0 and 1, with 0 for one that is not a number.
    static func clamped(_ fraction: Double) -> Double {
        guard fraction.isFinite else { return 0 }
        return min(max(fraction, 0), 1)
    }

    /// Where the plane is in `rect` at a fraction of the trip.
    ///
    /// The arc is part of a circle that starts at the bottom left corner, touches the top in the
    /// middle and ends at the bottom right, so equal fractions cover equal lengths of it. A rect
    /// taller than half its width gives a half circle, and a flat one a straight line. A null rect,
    /// left by an inset wider than the space, gives the origin.
    static func point(at fraction: Double, in rect: CGRect) -> CGPoint {
        guard !rect.isNull, !rect.isInfinite else { return .zero }
        let fraction = clamped(fraction)
        guard let arc = arc(in: rect) else {
            return CGPoint(x: rect.minX + rect.width * fraction, y: rect.maxY)
        }
        let turn = arc.halfAngle * (2 * fraction - 1)
        return CGPoint(x: arc.center.x + arc.radius * sin(turn), y: arc.center.y - arc.radius * cos(turn))
    }

    /// The heading of the plane at a fraction of the trip: the tangent of the arc, negative while
    /// it climbs, because the y axis points down.
    static func angle(at fraction: Double, in rect: CGRect) -> Angle {
        guard let arc = arc(in: rect) else { return .zero }
        return .radians(arc.halfAngle * (2 * clamped(fraction) - 1))
    }

    private static func arc(in rect: CGRect) -> (center: CGPoint, radius: Double, halfAngle: Double)? {
        let halfWidth = Double(rect.width) / 2
        let rise = min(Double(rect.height), halfWidth)
        guard rise.isFinite, rise > 0 else { return nil }
        let radius = (halfWidth * halfWidth + rise * rise) / (2 * rise)
        let center = CGPoint(x: rect.midX, y: rect.maxY - rise + radius)
        return (center, radius, asin(min(halfWidth / radius, 1)))
    }

    /// How much of the flight is done at `now`: 0 before departure and 1 from arrival on.
    static func progress(now: Date, departure: Date, arrival: Date) -> Double {
        guard arrival > departure else { return now >= arrival ? 1 : 0 }
        return clamped(now.timeIntervalSince(departure) / arrival.timeIntervalSince(departure))
    }

    /// The flight time still to go at a fraction of the trip, in seconds.
    static func timeLeft(progress: Double, departure: Date, arrival: Date) -> TimeInterval {
        (1 - clamped(progress)) * max(arrival.timeIntervalSince(departure), 0)
    }

    /// The time left in hours and minutes, rounded up to the minute, like `1h 25m`, or `nil` once
    /// none is left.
    static func timeLeftText(
        _ seconds: TimeInterval,
        width: Duration.UnitsFormatStyle.UnitWidth = .narrow,
        locale: Locale = .autoupdatingCurrent
    ) -> String? {
        guard seconds.isFinite, seconds > 0 else { return nil }
        let minutes = Int((seconds / 60).rounded(.up))
        return Duration.seconds(minutes * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: width).locale(locale))
    }
}

/// A flight card with a plane that flies along a dotted arc between two airport codes.
///
/// The plane sits at the share of the trip that is done, turned along the arc, and the part behind
/// it is drawn solid. Under the arc are the departure and arrival times, and under them the time
/// left and a status pill. Changing ``progress`` glides the plane along the arc; with Reduce Motion
/// it jumps. Right to left, the flight leaves from the right and the plane faces left. At
/// accessibility text sizes the codes, the times and the footer stack. VoiceOver reads the card as
/// one sentence, like "From HBT to MSB, 62% done, 1 hour, 18 minutes left, On time."
struct FlightProgressArc: View {
    /// The code of the airport the flight leaves from, like `HBT`, shown on the leading side.
    let origin: String
    /// The code of the airport the flight lands at, shown on the trailing side.
    let destination: String
    /// When the flight leaves.
    let departure: Date
    /// When the flight lands. For a delayed flight, pass the new time.
    let arrival: Date
    /// How much of the trip is done, from 0 to 1, or `nil` to work it out from ``departure``,
    /// ``arrival`` and the clock, once a second.
    ///
    /// The time left is the share of the flight time still to go, so before departure it is the
    /// whole flight.
    var progress: Double? = nil
    /// What the pill says about the flight.
    var status: FlightProgressArcStatus = .onTime
    /// The color of the plane and of the part of the arc already flown.
    var tint: Color = .blue

    @ScaledMetric(relativeTo: .title3) private var planeSize: CGFloat = 20
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let arcHeight: CGFloat = 76
    private let dotRadius: CGFloat = 4
    private let cardBackground = Color(uiColor: .secondarySystemGroupedBackground)
    private static let clock = Date.FormatStyle.dateTime.hour().minute()

    private var halo: CGFloat {
        min(planeSize, 32) * 1.6
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let fraction = FlightProgressArcLogic.clamped(
                progress ?? FlightProgressArcLogic.progress(now: context.date, departure: departure, arrival: arrival)
            )
            let left = FlightProgressArcLogic.timeLeft(progress: fraction, departure: departure, arrival: arrival)

            VStack(alignment: .leading, spacing: 16) {
                arc(fraction)
                endpoints
                Divider()
                footer(left)
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.8), value: fraction)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(summary(fraction, left))
        }
        .padding(20)
        .background(cardBackground, in: .rect(cornerRadius: 24))
    }

    // MARK: - Arc

    private func arc(_ fraction: Double) -> some View {
        let inset = halo / 2

        return ZStack {
            FlightProgressArcPath(inset: inset)
                .stroke(Color.secondary.opacity(0.6), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [0.1, 7]))

            FlightProgressArcPath(inset: inset)
                .trim(from: 0, to: fraction)
                .stroke(tint, style: StrokeStyle(lineWidth: 3, lineCap: .round))

            FlightProgressArcDot(fraction: 0, inset: inset, radius: dotRadius)
                .fill(tint)
            FlightProgressArcDot(fraction: 1, inset: inset, radius: dotRadius)
                .stroke(Color.secondary, lineWidth: 2)

            Image(systemName: "airplane")
                .font(.system(size: min(planeSize, 32), weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: halo, height: halo)
                .background(cardBackground, in: .circle)
                .modifier(FlightProgressArcPlacement(fraction: fraction, inset: inset))
        }
        .frame(height: arcHeight + halo / 2)
        .environment(\.layoutDirection, .leftToRight)
        .flipsForRightToLeftLayoutDirection(true)
    }

    // MARK: - Times

    private var endpoints: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))

        return layout {
            endpoint(origin, title: "Departure", time: departure, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            endpoint(destination, title: "Arrival", time: arrival, alignment: isStacked ? .leading : .trailing)
                .frame(maxWidth: .infinity, alignment: isStacked ? .leading : .trailing)
        }
    }

    private func endpoint(_ code: String, title: LocalizedStringResource, time: Date, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(code)
                .font(.system(.title, design: .rounded, weight: .bold))
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(time, format: Self.clock)
                .font(.headline)
                .monospacedDigit()
        }
    }

    // MARK: - Footer

    private func footer(_ left: TimeInterval) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                timeLeft(left)
                Spacer(minLength: 0)
                pill
            }

            VStack(alignment: .leading, spacing: 10) {
                timeLeft(left)
                pill
            }
        }
    }

    private func timeLeft(_ left: TimeInterval) -> some View {
        Label {
            if let text = FlightProgressArcLogic.timeLeftText(left) {
                Text("\(text) left")
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
            } else {
                Text("Arrived")
            }
        } icon: {
            Image(systemName: "clock")
        }
        .font(.subheadline.weight(.medium))
    }

    private var pill: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(status.color)
                .frame(width: dotRadius * 2, height: dotRadius * 2)
            Text(status.title)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(status.color.opacity(0.16), in: .capsule)
    }

    private func summary(_ fraction: Double, _ left: TimeInterval) -> Text {
        let done = fraction.formatted(.percent.precision(.fractionLength(0)))
        let remaining = FlightProgressArcLogic.timeLeftText(left, width: .wide).map { Text("\($0) left") } ?? Text("Arrived")
        return Text("From \(origin) to \(destination), \(done) done, \(remaining), \(Text(status.title)).")
    }
}

/// `Animatable`, so the plane follows the arc while the fraction animates instead of cutting
/// straight across it.
private struct FlightProgressArcPlacement: ViewModifier, Animatable {
    var fraction: Double
    let inset: CGFloat

    nonisolated var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func body(content: Content) -> some View {
        GeometryReader { proxy in
            let area = CGRect(origin: .zero, size: proxy.size).insetBy(dx: inset, dy: inset)

            content
                .rotationEffect(FlightProgressArcLogic.angle(at: fraction, in: area))
                .position(FlightProgressArcLogic.point(at: fraction, in: area))
        }
    }
}

nonisolated struct FlightProgressArcPath: Shape {
    var inset: CGFloat

    func path(in rect: CGRect) -> Path {
        let area = rect.insetBy(dx: inset, dy: inset)
        let count = 120
        var path = Path()
        path.addLines((0...count).map { FlightProgressArcLogic.point(at: Double($0) / Double(count), in: area) })
        return path
    }
}

nonisolated struct FlightProgressArcDot: Shape {
    var fraction: Double
    var inset: CGFloat
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = FlightProgressArcLogic.point(at: fraction, in: rect.insetBy(dx: inset, dy: inset))
        return Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}

// MARK: - Demo

struct FlightProgressArcDemo: View {
    private static let today = Calendar.current.startOfDay(for: .now)
    private let departure = today.addingTimeInterval(9 * 3600 + 10 * 60)
    private let arrival = today.addingTimeInterval(12 * 3600 + 35 * 60)

    @State private var progress = 0.1
    @State private var status = FlightProgressArcStatus.onTime
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task(id: reduceMotion) {
            guard !reduceMotion else {
                progress = 0.62
                status = .onTime
                return
            }
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(progress >= 1 ? 2 : 0.6))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if progress >= 1 {
                    var restart = Transaction()
                    restart.disablesAnimations = true
                    withTransaction(restart) {
                        progress = 0.1
                        status = .onTime
                    }
                } else {
                    progress = min(progress + 0.15, 1)
                    if progress >= 1 { status = .landed }
                }
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Flight HB 482")
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)
                Text("Harbor Town to Mistral Bay")
                    .font(.title2.bold())
            }

            FlightProgressArc(
                origin: "HBT",
                destination: "MSB",
                departure: departure,
                arrival: arrival,
                progress: progress,
                status: status,
                tint: .indigo
            )

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { details }
                VStack(spacing: 12) { details }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var details: some View {
        detail("Terminal", value: "2", systemImage: "building.2")
        detail("Gate", value: "B12", systemImage: "door.left.hand.open")
        detail("Seat", value: "14C", systemImage: "carseat.right")
    }

    private func detail(_ title: LocalizedStringResource, value: String, systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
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
    FlightProgressArcDemo()
}
