// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum PendulumWaveLogic {
    /// How many swings the longest pendulum completes over one cycle. Each shorter one completes one more.
    static let baseSwings = 28
    /// The angle every pendulum is released from, in radians.
    static let amplitude = 0.45

    /// How many swings the pendulum at `index` completes over one cycle. A negative index counts as the first.
    static func swings(of index: Int) -> Int {
        baseSwings + max(index, 0)
    }

    /// The time one swing takes, in seconds, or 0 when the cycle is not a positive, finite length.
    static func period(of index: Int, cycle: Double) -> Double {
        guard cycle.isFinite, cycle > 0 else { return 0 }
        return cycle / Double(swings(of: index))
    }

    /// The length of the string as a fraction of the longest one, which follows the square of the period.
    static func length(of index: Int) -> Double {
        let ratio = Double(baseSwings) / Double(swings(of: index))
        return ratio * ratio
    }

    /// The angle from the vertical at `time` seconds after the release, in radians.
    ///
    /// The time is taken within the cycle first, so every pendulum is back at ``amplitude`` exactly when it
    /// ends. An invalid time or cycle rests at the release angle.
    static func angle(of index: Int, at time: Double, cycle: Double) -> Double {
        guard cycle.isFinite, cycle > 0, time.isFinite else { return amplitude }
        let progress = (time / cycle).truncatingRemainder(dividingBy: 1)
        return amplitude * cos(2 * .pi * progress * Double(swings(of: index)))
    }

    /// The moment shown with Reduce Motion on: early enough that each pendulum leads the next by a twelfth
    /// of a swing, which draws one clear wave.
    static func stillTime(cycle: Double) -> Double {
        cycle.isFinite && cycle > 0 ? cycle / 12 : 0
    }
}

/// A row of pendulums of increasing length that drift in and out of step, drawing waves before they line up again.
///
/// Every pendulum is released from the same angle. Each shorter one completes one more swing than the one
/// before over the cycle, so their angles come from a closed formula and all of them are back in line exactly
/// when it ends. The row is seen from the front and slightly above, so a pendulum swinging toward the viewer
/// comes down the screen and grows. Tapping restarts it.
///
/// The row keeps the shortest pendulum on the left in a right-to-left layout too, like any drawing.
///
/// VoiceOver reads it as one image, with an action that restarts it. With Reduce Motion on, it shows one still
/// frame of the wave, and neither the tap nor the action is there, because there is nothing to restart.
struct PendulumWave: View {
    /// How many pendulums hang in the row, from the shortest on the left to the longest. Fewer than one counts as one.
    var count = 15
    /// How long the pendulums take to line up again, in seconds.
    var cycle: Double = 30
    /// The colors of the bobs, spread across the row from left to right.
    var colors: [Color] = [.cyan, .blue, .purple, .pink]
    /// The color of the bar and the strings.
    var stringColor: Color = .primary.opacity(0.35)

    @State private var start = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// How far the view looks down on the row, in radians.
    private let tilt = 0.5

    var body: some View {
        let count = max(count, 1)
        let cycle = cycle
        let colors = colors
        let stringColor = stringColor
        let tilt = tilt
        let start = start
        let reduceMotion = reduceMotion

        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let time = reduceMotion ? PendulumWaveLogic.stillTime(cycle: cycle) : timeline.date.timeIntervalSince(start)

            Canvas { context, size in
                let radius = min(max(size.width / CGFloat(count) * 0.3, 3), 14)
                let margin = radius * 2
                let spacing = max(size.width - margin * 2, 0) / CGFloat(count)
                let pivotY = radius
                let longest = max(size.height - pivotY - margin * 1.3, 0)
                let bobFill = GraphicsContext.Shading.linearGradient(
                    Gradient(colors: colors.isEmpty ? [.white] : colors),
                    startPoint: CGPoint(x: margin + spacing / 2, y: 0),
                    endPoint: CGPoint(x: max(size.width - margin - spacing / 2, margin + spacing / 2 + 1), y: 0)
                )

                let bobs = (0..<count).map { index in
                    let length = longest * PendulumWaveLogic.length(of: index)
                    let angle = PendulumWaveLogic.angle(of: index, at: time, cycle: cycle)
                    let pivot = CGPoint(x: margin + spacing * (CGFloat(count - 1 - index) + 0.5), y: pivotY)
                    let drop = length * cos(angle) * cos(tilt) + length * sin(angle) * sin(tilt)
                    let nearness = sin(angle) / sin(PendulumWaveLogic.amplitude)
                    return (pivot: pivot, center: CGPoint(x: pivot.x, y: pivotY + drop), radius: radius * (1 + 0.2 * nearness))
                }

                var bar = Path()
                bar.move(to: CGPoint(x: radius, y: pivotY))
                bar.addLine(to: CGPoint(x: size.width - radius, y: pivotY))
                context.stroke(bar, with: .color(stringColor), style: StrokeStyle(lineWidth: 3, lineCap: .round))

                var strings = Path()
                var spheres = Path()
                var shines = Path()
                for bob in bobs {
                    strings.move(to: bob.pivot)
                    strings.addLine(to: bob.center)
                    spheres.addEllipse(in: CGRect(origin: bob.center, size: .zero).insetBy(dx: -bob.radius, dy: -bob.radius))
                    let shine = CGPoint(x: bob.center.x - bob.radius * 0.35, y: bob.center.y - bob.radius * 0.35)
                    shines.addEllipse(in: CGRect(origin: shine, size: .zero).insetBy(dx: -bob.radius * 0.3, dy: -bob.radius * 0.3))
                }
                context.stroke(strings, with: .color(stringColor), lineWidth: 1)

                context.drawLayer { glow in
                    glow.addFilter(.blur(radius: radius))
                    glow.opacity = 0.7
                    glow.fill(spheres, with: bobFill)
                }
                context.fill(spheres, with: bobFill)
                context.fill(shines, with: .color(.white.opacity(0.55)))
            }
        }
        .contentShape(.rect)
        .onTapGesture { if !reduceMotion { self.start = .now } }
        .accessibilityElement()
        .accessibilityLabel("Pendulum wave")
        .accessibilityAddTraits(.isImage)
        .accessibilityActions {
            if !reduceMotion {
                Button("Restart") { self.start = .now }
            }
        }
    }
}

// MARK: - Demo

struct PendulumWaveDemo: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.06, blue: 0.14), Color(red: 0.01, green: 0.01, blue: 0.04)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 28) {
                VStack(spacing: 6) {
                    Text("Pendulum Wave")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("Fifteen pendulums fall back in line every 30 seconds")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)

                PendulumWave(count: 15, cycle: 30)
                    .frame(maxHeight: 520)

                if !reduceMotion {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.counterclockwise")
                            .accessibilityHidden(true)
                        Text("Tap to restart")
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 24)
        }
        .environment(\.colorScheme, .dark)
    }
}

#Preview {
    PendulumWaveDemo()
}
