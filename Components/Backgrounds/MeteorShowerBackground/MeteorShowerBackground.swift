// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A dark sky crossed by meteors: bright heads with fading tails that fall at an angle, forever.
///
/// Every meteor has its own speed, tail length and pause between flights, all drawn from
/// ``seed``, so the same seed always gives the same shower. They are all drawn in one
/// `Canvas`, so even the maximum of 200 stays cheap. With Reduce Motion on, it shows a still
/// sky with a few faint streaks. The direction is measured on the screen and does not flip in
/// right-to-left layouts. It is decoration: hidden from VoiceOver and never takes a touch.
struct MeteorShowerBackground: View {
    /// How many meteors share the sky, from 0 to 200.
    var count: Int = 24
    /// How far the meteors lean from falling straight down.
    ///
    /// Positive angles drift toward the left edge of the screen, negative ones toward the right,
    /// and 90 degrees crosses it from right to left.
    var angle: Angle = .degrees(35)
    /// The color of the heads and of the tails that fade behind them.
    var color: Color = .white
    /// The range each meteor's speed is picked from, in points per second.
    var speeds: ClosedRange<Double> = 250...550
    /// The number the meteors are generated from. Change it for a different shower.
    var seed: UInt64 = 1
    /// The color of the sky behind the meteors. Pass `.clear` to show them over your own background.
    var background: Color = Color(red: 0.03, green: 0.04, blue: 0.12)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let meteors = MeteorShowerBackgroundLogic.meteors(count: count, seed: seed, speeds: speeds)
        let angle = angle
        let color = color
        let reduceMotion = reduceMotion

        TimelineView(.animation(paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate

                for (index, meteor) in meteors.enumerated() {
                    if reduceMotion {
                        guard index < Self.stillCount else { break }
                        let progress = 0.3 + meteor.phase * 0.4
                        let streak = MeteorShowerBackgroundLogic.streak(of: meteor, progress: progress, in: size, angle: angle)
                        Self.draw(streak, color: color.opacity(0.35), in: context)
                    } else if let progress = MeteorShowerBackgroundLogic.progress(of: meteor, at: time, in: size, angle: angle) {
                        let streak = MeteorShowerBackgroundLogic.streak(of: meteor, progress: progress, in: size, angle: angle)
                        Self.draw(streak, color: color, in: context)
                    }
                }
            }
        }
        .background(background)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static let stillCount = 8
    private static let lineWidth: CGFloat = 1.8
    private static let headRadius: CGFloat = 2
    private static let glowRadius: CGFloat = 6

    private static func draw(_ streak: MeteorShowerBackgroundStreak, color: Color, in context: GraphicsContext) {
        var tail = Path()
        tail.move(to: streak.tail)
        tail.addLine(to: streak.head)
        context.stroke(
            tail,
            with: .linearGradient(Gradient(colors: [color.opacity(0), color]), startPoint: streak.tail, endPoint: streak.head),
            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
        )
        context.fill(
            circle(at: streak.head, radius: glowRadius),
            with: .radialGradient(Gradient(colors: [color.opacity(0.5), color.opacity(0)]), center: streak.head, startRadius: 0, endRadius: glowRadius)
        )
        context.fill(circle(at: streak.head, radius: headRadius), with: .color(color))
    }

    private static func circle(at center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}

/// One meteor of the shower, with its values picked from the seed.
nonisolated struct MeteorShowerBackgroundMeteor: Equatable, Sendable {
    /// Where it crosses the sky, from 0 at one side to 1 at the other.
    var lane: Double
    /// Points per second.
    var speed: Double
    /// The length of its tail, in points.
    var length: Double
    /// Seconds it waits out of sight before each flight.
    var delay: Double
    /// Where in its cycle it starts, from 0 to 1, so the meteors do not fall together.
    var phase: Double
}

/// The two ends of a meteor on the canvas.
nonisolated struct MeteorShowerBackgroundStreak: Equatable, Sendable {
    var head: CGPoint
    var tail: CGPoint
}

nonisolated enum MeteorShowerBackgroundLogic {
    static let maximumCount = 200
    static let minimumSpeed = 1.0
    static let lengths: ClosedRange<Double> = 70...200
    static let delays: ClosedRange<Double> = 0...1.5
    /// Keeps the glow of the head out of sight when a flight starts and ends.
    private static let margin = 8.0

    static func meteors(count: Int, seed: UInt64, speeds: ClosedRange<Double>) -> [MeteorShowerBackgroundMeteor] {
        let lower = speeds.lowerBound.isFinite ? max(speeds.lowerBound, minimumSpeed) : minimumSpeed
        let upper = speeds.upperBound.isFinite ? max(speeds.upperBound, lower) : lower
        var generator = SeededGenerator(state: seed)

        return (0..<min(max(count, 0), maximumCount)).map { _ in
            MeteorShowerBackgroundMeteor(
                lane: Double.random(in: 0..<1, using: &generator),
                speed: Double.random(in: lower...upper, using: &generator),
                length: Double.random(in: lengths, using: &generator),
                delay: Double.random(in: delays, using: &generator),
                phase: Double.random(in: 0..<1, using: &generator)
            )
        }
    }

    /// The distance from where the meteor enters, out of sight, to where its whole tail has left.
    static func travel(of meteor: MeteorShowerBackgroundMeteor, in size: CGSize, angle: Angle) -> Double {
        2 * (halfExtents(of: size, angle: angle).along + margin) + meteor.length
    }

    /// Seconds between the start of one flight and the start of the next.
    static func period(of meteor: MeteorShowerBackgroundMeteor, in size: CGSize, angle: Angle) -> Double {
        travel(of: meteor, in: size, angle: angle) / meteor.speed + meteor.delay
    }

    /// How far along its flight the meteor is at a time, from 0 to 1, or `nil` while it waits.
    static func progress(of meteor: MeteorShowerBackgroundMeteor, at time: Double, in size: CGSize, angle: Angle) -> Double? {
        guard size.width > 0, size.height > 0 else { return nil }
        let period = period(of: meteor, in: size, angle: angle)
        var local = (time + meteor.phase * period).truncatingRemainder(dividingBy: period)
        if local < 0 { local += period }
        guard local >= meteor.delay else { return nil }
        return min((local - meteor.delay) * meteor.speed / travel(of: meteor, in: size, angle: angle), 1)
    }

    static func streak(of meteor: MeteorShowerBackgroundMeteor, progress: Double, in size: CGSize, angle: Angle) -> MeteorShowerBackgroundStreak {
        let direction = CGVector(dx: -sin(angle.radians), dy: cos(angle.radians))
        let extents = halfExtents(of: size, angle: angle)
        let along = -(extents.along + margin) + progress * travel(of: meteor, in: size, angle: angle)
        let across = (meteor.lane * 2 - 1) * extents.across
        let head = CGPoint(
            x: size.width / 2 + direction.dy * across + direction.dx * along,
            y: size.height / 2 - direction.dx * across + direction.dy * along
        )
        let tail = CGPoint(x: head.x - direction.dx * meteor.length, y: head.y - direction.dy * meteor.length)
        return MeteorShowerBackgroundStreak(head: head, tail: tail)
    }

    /// Half the size of the canvas measured along the flight and across it.
    private static func halfExtents(of size: CGSize, angle: Angle) -> (along: Double, across: Double) {
        let sine = abs(sin(angle.radians))
        let cosine = abs(cos(angle.radians))
        return (
            along: (sine * size.width + cosine * size.height) / 2,
            across: (cosine * size.width + sine * size.height) / 2
        )
    }

    /// SplitMix64: a small generator whose sequence depends only on its seed.
    private struct SeededGenerator: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var value = state
            value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
            value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
            return value ^ (value >> 31)
        }
    }
}

// MARK: - Demo

struct MeteorShowerBackgroundDemo: View {
    @State private var isReminderSet = false

    var body: some View {
        ZStack {
            MeteorShowerBackground()

            ViewThatFits(in: .vertical) {
                content
                ScrollView { content }
            }
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }

    private var content: some View {
        VStack(spacing: 32) {
            VStack(spacing: 10) {
                Text("Peak tonight")
                    .font(.footnote.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.7))
                Text("Shooting Stars")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                Text("Up to 60 meteors an hour, best seen after midnight.")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.75))
            }
            .multilineTextAlignment(.center)

            VStack(spacing: 16) {
                row("Best time", value: "2 AM to dawn", systemImage: "clock")
                Divider()
                row("Moon", value: "Thin crescent", systemImage: "moon")
                Divider()
                row("Sky", value: "Clear", systemImage: "cloud.moon")

                Button {
                    isReminderSet.toggle()
                } label: {
                    Label(
                        isReminderSet ? "Reminder Set" : "Remind Me",
                        systemImage: isReminderSet ? "bell.fill" : "bell"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(.indigo)
                .padding(.top, 8)
            }
            .padding(20)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 24))
        }
        .padding(24)
        .frame(maxWidth: 480)
    }

    private func row(_ title: LocalizedStringKey, value: LocalizedStringKey, systemImage: String) -> some View {
        LabeledContent {
            Text(value)
        } label: {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    MeteorShowerBackgroundDemo()
}
