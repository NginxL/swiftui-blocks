// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// The turn of each hand in degrees, clockwise from twelve o'clock.
nonisolated struct AnalogClockFaceAngles: Equatable, Sendable {
    var hour: Double
    var minute: Double
    var second: Double
}

nonisolated enum AnalogClockFaceLogic {
    private static let secondsPerTurn = 12.0 * 60 * 60

    /// Where the three hands point at `date` on a clock set to `timeZone`.
    ///
    /// A sweeping second hand follows the fraction of the second; a ticking one waits for the
    /// whole second, and the other two hands move with it.
    static func angles(at date: Date, in timeZone: TimeZone, sweeping: Bool) -> AnalogClockFaceAngles {
        let local = date.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: date))
        let remainder = local.truncatingRemainder(dividingBy: secondsPerTurn)
        let exact = remainder < 0 ? remainder + secondsPerTurn : remainder
        let seconds = sweeping ? exact : exact.rounded(.down)
        return AnalogClockFaceAngles(
            hour: seconds / secondsPerTurn * 360,
            minute: (seconds / 10).truncatingRemainder(dividingBy: 360),
            second: (seconds * 6).truncatingRemainder(dividingBy: 360)
        )
    }
}

/// The look of an ``AnalogClockFace``.
nonisolated enum AnalogClockFaceStyle: CaseIterable, Sendable {
    /// Thin hands and plain numerals on a face that follows light and dark mode.
    case minimal
    /// A station clock: a white face, bold ticks, and a red second hand that ends in a disc.
    case railway
    /// Light hands and numerals on a black face, in light mode too.
    case dark
}

/// A live analog clock with hour, minute and second hands over a face with ticks and numerals.
///
/// It sizes itself to a square that fits the space it gets, and draws every frame from the
/// clock of the device, so it needs no state. The face never mirrors in a right-to-left layout.
/// With Reduce Motion on, the second hand ticks once a second instead of sweeping. VoiceOver reads
/// it as the time, in hours and minutes.
struct AnalogClockFace: View {
    /// The time zone whose time the hands show. The one of the device by default.
    var timeZone: TimeZone = .current
    /// The look of the face and the hands.
    var style: AnalogClockFaceStyle = .minimal

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let timeZone = timeZone
        let look = AnalogClockFaceLook(style: style)
        let sweeping = !reduceMotion

        TimelineView(.animation(minimumInterval: sweeping ? nil : 0.25)) { context in
            let angles = AnalogClockFaceLogic.angles(at: context.date, in: timeZone, sweeping: sweeping)

            Canvas { graphics, size in
                look.draw(angles, in: &graphics, size: size)
            }
            .shadow(color: .black.opacity(0.14), radius: 6, y: 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(context.date, style: .time))
        }
        .aspectRatio(1, contentMode: .fit)
        .environment(\.timeZone, timeZone)
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// The colors and proportions of a style. Lengths and widths are shares of the radius.
nonisolated private struct AnalogClockFaceLook: Sendable {
    var face: Color
    var ink: Color
    var accent: Color
    var rim: Color
    var rimWidth: Double
    var hourTick: (length: Double, width: Double)
    var minuteTick: (length: Double, width: Double)
    var hourHand: (length: Double, width: Double)
    var minuteHand: (length: Double, width: Double)
    var secondHand: (length: Double, width: Double)
    var disc: Double
    var numeralSize: Double
    var numeralWeight: Font.Weight
    var rounded: Bool

    private let tail = 0.14
    private let gap = 0.05

    init(style: AnalogClockFaceStyle) {
        switch style {
        case .minimal:
            face = Color(.secondarySystemGroupedBackground)
            ink = .primary
            accent = .orange
            rim = .primary.opacity(0.12)
            rimWidth = 0.02
            hourTick = (0.08, 0.022)
            minuteTick = (0.035, 0.008)
            hourHand = (0.48, 0.055)
            minuteHand = (0.74, 0.038)
            secondHand = (0.84, 0.014)
            disc = 0
            numeralSize = 0.17
            numeralWeight = .regular
            rounded = true
        case .railway:
            face = .white
            ink = Color(white: 0.08)
            accent = Color(red: 0.86, green: 0.1, blue: 0.1)
            rim = Color(white: 0.22)
            rimWidth = 0.06
            hourTick = (0.2, 0.06)
            minuteTick = (0.07, 0.022)
            hourHand = (0.56, 0.1)
            minuteHand = (0.84, 0.075)
            secondHand = (0.6, 0.022)
            disc = 0.09
            numeralSize = 0.13
            numeralWeight = .bold
            rounded = false
        case .dark:
            face = Color(white: 0.08)
            ink = Color(white: 0.94)
            accent = .orange
            rim = Color(white: 0.28)
            rimWidth = 0.03
            hourTick = (0.07, 0.03)
            minuteTick = (0.03, 0.01)
            hourHand = (0.5, 0.07)
            minuteHand = (0.76, 0.05)
            secondHand = (0.85, 0.016)
            disc = 0
            numeralSize = 0.18
            numeralWeight = .medium
            rounded = true
        }
    }

    func draw(_ angles: AnalogClockFaceAngles, in context: inout GraphicsContext, size: CGSize) {
        let radius = min(size.width, size.height) / 2
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let dial = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        let edge = 1 - rimWidth - gap / 2

        context.fill(Circle().path(in: dial), with: .color(face))
        context.stroke(Circle().path(in: dial.insetBy(dx: radius * rimWidth / 2, dy: radius * rimWidth / 2)), with: .color(rim), lineWidth: radius * rimWidth)

        for tick in 0..<60 {
            let mark = tick % 5 == 0 ? hourTick : minuteTick
            bar(at: Double(tick) * 6, from: edge - mark.length, to: edge, width: mark.width, color: ink, radius: radius, center: center, in: context)
        }

        let numeralDistance = edge - hourTick.length - gap - numeralSize / 2
        for hour in 1...12 {
            let angle = Angle.degrees(Double(hour) * 30).radians
            var numeral = context.resolve(
                Text(hour, format: .number)
                    .font(.system(size: radius * numeralSize, weight: numeralWeight, design: rounded ? .rounded : .default))
            )
            numeral.shading = .color(ink)
            let point = CGPoint(x: center.x + sin(angle) * radius * numeralDistance, y: center.y - cos(angle) * radius * numeralDistance)
            context.draw(numeral, at: point)
        }

        var hands = context
        hands.addFilter(.shadow(color: .black.opacity(0.22), radius: radius * 0.02, y: radius * 0.012))
        bar(at: angles.hour, from: -tail, to: hourHand.length, width: hourHand.width, color: ink, radius: radius, center: center, in: hands)
        bar(at: angles.minute, from: -tail, to: minuteHand.length, width: minuteHand.width, color: ink, radius: radius, center: center, in: hands)
        bar(at: angles.second, from: -tail * 1.5, to: secondHand.length, width: secondHand.width, color: accent, radius: radius, center: center, in: hands)

        if disc > 0 {
            let angle = Angle.degrees(angles.second).radians
            let tip = CGPoint(x: center.x + sin(angle) * radius * secondHand.length, y: center.y - cos(angle) * radius * secondHand.length)
            hands.fill(Circle().path(in: CGRect(x: tip.x - radius * disc, y: tip.y - radius * disc, width: radius * disc * 2, height: radius * disc * 2)), with: .color(accent))
        }

        let cap = radius * max(secondHand.width * 2.5, 0.04)
        hands.fill(Circle().path(in: CGRect(x: center.x - cap, y: center.y - cap, width: cap * 2, height: cap * 2)), with: .color(accent))
    }

    private func bar(at degrees: Double, from start: Double, to end: Double, width: Double, color: Color, radius: Double, center: CGPoint, in context: GraphicsContext) {
        var context = context
        context.translateBy(x: center.x, y: center.y)
        context.rotate(by: .degrees(degrees))
        let rect = CGRect(x: -radius * width / 2, y: -radius * end, width: radius * width, height: radius * (end - start))
        let corner = rounded ? radius * width / 2 : radius * width * 0.15
        context.fill(RoundedRectangle(cornerRadius: corner).path(in: rect), with: .color(color))
    }
}

// MARK: - Demo

struct AnalogClockFaceDemo: View {
    private let cities: [(name: LocalizedStringResource, timeZone: TimeZone, style: AnalogClockFaceStyle)] = [
        ("London", TimeZone(identifier: "Europe/London") ?? .gmt, .railway),
        ("Tokyo", TimeZone(identifier: "Asia/Tokyo") ?? .gmt, .dark),
        ("New York", TimeZone(identifier: "America/New_York") ?? .gmt, .minimal),
    ]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }

    private var content: some View {
        VStack(spacing: 32) {
            VStack(spacing: 4) {
                Text("World Clock")
                    .font(.largeTitle.bold())
                Text(TimeZone.current.localizedName(for: .generic, locale: .current) ?? TimeZone.current.identifier)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)

            AnalogClockFace()
                .frame(maxWidth: 290)
                .padding(.horizontal, 32)

            TimelineView(.everyMinute) { context in
                let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))

                layout {
                    ForEach(cities.indices, id: \.self) { index in
                        city(cities[index], at: context.date)
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 24)
    }

    private func city(_ city: (name: LocalizedStringResource, timeZone: TimeZone, style: AnalogClockFaceStyle), at date: Date) -> some View {
        let time = Text(date, style: .time)
        let clock = AnalogClockFace(timeZone: city.timeZone, style: city.style)
        let labels = VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .center, spacing: 2) {
            Text(city.name)
                .font(.subheadline.weight(.semibold))
            time
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: 16) {
                    clock.frame(width: 72)
                    labels
                    Spacer(minLength: 0)
                }
            } else {
                VStack(spacing: 10) {
                    clock.frame(maxWidth: 84)
                    labels
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(city.name))
        .accessibilityValue(time)
        .environment(\.timeZone, city.timeZone)
    }
}

#Preview {
    AnalogClockFaceDemo()
}
