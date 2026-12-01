// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum InteractiveDotGridBackgroundLogic {
    /// The largest push, as a share of the radius, that keeps neighbouring dots in order through the press overshoot.
    static let pushShare = 0.25
    /// How fast the ring of a tap travels, in points per second.
    static let ringSpeed = 620.0
    /// How long the ring of a tap lasts, in seconds.
    static let ringLifetime = 1.1
    private static let ringWidth = 38.0
    private static let tapSlop = 10.0

    /// How strongly a touch acts on a dot at `distance`: 1 under the finger, easing to 0 at `radius`.
    static func influence(distance: Double, radius: Double) -> Double {
        guard radius.isFinite, radius > 0, distance < radius else { return 0 }
        let progress = max(distance, 0) / radius
        return 1 - progress * progress * (3 - 2 * progress)
    }

    /// How far a touch moves a dot away from it, in points.
    ///
    /// The push is zero under the finger and at `radius` and beyond, and peaks at `strength` halfway, so the
    /// grid opens like a lens instead of flinging the dot under the finger.
    static func push(of dot: CGPoint, from touch: CGPoint, radius: Double, strength: Double) -> CGSize {
        let dx = dot.x - touch.x
        let dy = dot.y - touch.y
        let distance = hypot(dx, dy)
        guard radius.isFinite, radius > 0, distance > 0, distance < radius else { return .zero }
        let amount = strength * sin(.pi * distance / radius)
        return CGSize(width: dx / distance * amount, height: dy / distance * amount)
    }

    /// The strength of a touch a time in seconds after the finger lifts: 1, then 0 after a small overshoot.
    static func release(after seconds: Double) -> Double {
        guard seconds > 0 else { return 1 }
        return exp(-seconds * 6) * cos(seconds * 12)
    }

    /// The points that act on the grid and how strongly: the finger, or else the pointer, then each point let go.
    ///
    /// A point let go springs back with ``release(after:)`` over the seconds since it was let go, alongside
    /// the finger that may already be down elsewhere. With Reduce Motion the finger acts at full strength and
    /// a point let go stops acting at once.
    ///
    /// - Parameters:
    ///   - touch: The finger, and the seconds since it came down.
    ///   - pointer: The pointer, which acts only while no finger is down.
    ///   - released: Each point let go, and the seconds since.
    ///   - reduceMotion: Whether Reduce Motion is on.
    static func fingers(
        touch: (point: CGPoint, seconds: Double)?,
        pointer: CGPoint?,
        released: [(point: CGPoint, seconds: Double)],
        reduceMotion: Bool
    ) -> [(point: CGPoint, strength: Double)] {
        var fingers: [(point: CGPoint, strength: Double)] = []
        if let touch {
            fingers.append((touch.point, reduceMotion ? 1 : 1 - release(after: touch.seconds)))
        } else if let pointer {
            fingers.append((pointer, 1))
        }
        guard !reduceMotion else { return fingers }
        return fingers + released.map { ($0.point, release(after: $0.seconds)) }
    }

    /// How strongly the ring of a tap acts at `distance` from the tap, `age` seconds after it, from 0 to 1.
    static func ring(distance: Double, age: Double) -> Double {
        guard age >= 0, age < ringLifetime else { return 0 }
        let gap = (distance - age * ringSpeed) / ringWidth
        return exp(-gap * gap) * (1 - age / ringLifetime)
    }

    /// Whether a touch that moved by `translation` before lifting counts as a tap.
    static func isTap(translation: CGSize) -> Bool {
        hypot(translation.width, translation.height) < tapSlop
    }

    /// The first dot and the number of columns and rows of a grid centered on `size` that covers it.
    static func grid(in size: CGSize, spacing: Double) -> (origin: CGPoint, columns: Int, rows: Int)? {
        guard spacing.isFinite, spacing > 0 else { return nil }
        let columns = Int(size.width / spacing) + 2
        let rows = Int(size.height / spacing) + 2
        let origin = CGPoint(
            x: (size.width - Double(columns - 1) * spacing) / 2,
            y: (size.height - Double(rows - 1) * spacing) / 2
        )
        return (origin, columns, rows)
    }
}

/// A grid of dots that makes way for the finger and ripples where it taps.
///
/// Dots near the touch are pushed aside, grow and take the accent color, then spring back when the finger
/// lifts. A tap sends a ring outward, and at rest a slow wave of light crosses the grid. Unlike most
/// backgrounds it takes touches, so place it behind content that lets them through.
///
/// With Reduce Motion on, the grid stays still and the dots under the finger only change color. It is
/// hidden from VoiceOver.
struct InteractiveDotGridBackground: View {
    /// The color of the dots at rest.
    var color: Color = .secondary
    /// The color the dots take near the finger and in the ring of a tap.
    var accent: Color = .accentColor
    /// The distance between neighbouring dots, in points. Zero or less draws nothing.
    var spacing: Double = 26
    /// The diameter of a dot at rest, in points.
    var dotSize: Double = 3.5
    /// How far the touch reaches, in points.
    var radius: Double = 130
    /// A point that acts like a finger while none is down, such as one moved by code, or `nil` for none.
    ///
    /// It is measured from the top left corner of the view, like the touch, so it is not mirrored in a
    /// right-to-left layout. When it becomes `nil`, or a finger comes down, the dots around it spring back
    /// as they do when a finger lifts.
    var pointer: UnitPoint? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var touch: CGPoint?
    @State private var lastTouch: CGPoint?
    @State private var touchDate = Date.distantPast
    @State private var lastPointer: UnitPoint?
    @State private var pointerDate = Date.distantPast
    @State private var ripples: [Ripple] = []
    @GestureState private var isTouching = false

    private struct Ripple {
        var center: CGPoint
        var date: Date
    }

    private static let restingOpacity = 0.45
    private static let wavelength = 640.0
    private static let wavePeriod = 5.0
    private static let ringPush = 14.0

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            Canvas { context, size in
                draw(in: context, size: size, now: timeline.date)
            }
        }
        .contentShape(.rect)
        .gesture(drag)
        .onChange(of: isTouching) { _, isTouching in
            guard !isTouching, let touch else { return }
            lift(at: touch)
        }
        .onChange(of: pointer) { old, new in
            guard new == nil, touch == nil, let old else { return }
            letGo(of: old)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, state, _ in state = true }
            .onChanged { value in
                if touch == nil {
                    touchDate = .now
                    if let pointer { letGo(of: pointer) }
                }
                touch = value.location
            }
            .onEnded { value in
                lift(at: value.location)
                guard InteractiveDotGridBackgroundLogic.isTap(translation: value.translation) else { return }
                ripples.removeAll { Date.now.timeIntervalSince($0.date) > InteractiveDotGridBackgroundLogic.ringLifetime }
                ripples.append(Ripple(center: value.location, date: .now))
            }
    }

    private func lift(at location: CGPoint) {
        touch = nil
        lastTouch = location
        touchDate = .now
    }

    private func letGo(of pointer: UnitPoint) {
        lastPointer = pointer
        pointerDate = .now
    }

    private func fingers(in size: CGSize, now: Date) -> [(point: CGPoint, strength: Double)] {
        func point(_ unit: UnitPoint) -> CGPoint { CGPoint(x: unit.x * size.width, y: unit.y * size.height) }
        let elapsed = now.timeIntervalSince(touchDate)
        var released: [(point: CGPoint, seconds: Double)] = []
        if let lastPointer {
            released.append((point(lastPointer), now.timeIntervalSince(pointerDate)))
        }
        if let lastTouch, touch == nil {
            released.append((lastTouch, elapsed))
        }
        return InteractiveDotGridBackgroundLogic.fingers(
            touch: touch.map { ($0, elapsed) },
            pointer: pointer.map(point),
            released: released,
            reduceMotion: reduceMotion
        )
    }

    private func draw(in context: GraphicsContext, size: CGSize, now: Date) {
        guard let grid = InteractiveDotGridBackgroundLogic.grid(in: size, spacing: spacing) else { return }
        let fingers = fingers(in: size, now: now)
        let time = now.timeIntervalSinceReferenceDate
        let strength = radius * InteractiveDotGridBackgroundLogic.pushShare
        let rings = reduceMotion ? [] : ripples

        for row in 0..<grid.rows {
            for column in 0..<grid.columns {
                let home = CGPoint(x: grid.origin.x + Double(column) * spacing, y: grid.origin.y + Double(row) * spacing)
                var position = home
                var glow = 0.0

                for finger in fingers {
                    let distance = hypot(home.x - finger.point.x, home.y - finger.point.y)
                    glow = max(glow, InteractiveDotGridBackgroundLogic.influence(distance: distance, radius: radius) * max(finger.strength, 0))
                    if !reduceMotion {
                        let push = InteractiveDotGridBackgroundLogic.push(of: home, from: finger.point, radius: radius, strength: strength)
                        position.x += push.width * finger.strength
                        position.y += push.height * finger.strength
                    }
                }

                for ripple in rings {
                    let dx = home.x - ripple.center.x
                    let dy = home.y - ripple.center.y
                    let distance = hypot(dx, dy)
                    let amount = InteractiveDotGridBackgroundLogic.ring(distance: distance, age: now.timeIntervalSince(ripple.date))
                    guard amount > 0.01, distance > 0 else { continue }
                    position.x += dx / distance * amount * Self.ringPush
                    position.y += dy / distance * amount * Self.ringPush
                    glow = max(glow, amount)
                }

                let wave = reduceMotion ? 0 : pow(0.5 + 0.5 * cos(((home.x + home.y) / Self.wavelength - time / Self.wavePeriod) * 2 * .pi), 6)
                let diameter = dotSize * (1 + wave * 0.3 + (reduceMotion ? 0 : glow * 1.1))
                let dot = Path(ellipseIn: CGRect(
                    x: position.x - diameter / 2,
                    y: position.y - diameter / 2,
                    width: diameter,
                    height: diameter
                ))

                context.fill(dot, with: .color(color.opacity(Self.restingOpacity + wave * (1 - Self.restingOpacity))))
                if glow > 0.01 {
                    context.fill(dot, with: .color(accent.opacity(min(glow * 1.4, 1))))
                }
            }
        }
    }
}

// MARK: - Demo

struct InteractiveDotGridBackgroundDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()

            TimelineView(.animation(paused: !isAutoPlaying || reduceMotion)) { timeline in
                InteractiveDotGridBackground(
                    accent: .indigo,
                    pointer: isAutoPlaying && !reduceMotion ? figureEight(at: timeline.date) : nil
                )
            }

            VStack(spacing: 8) {
                Image(systemName: "circle.grid.3x3.fill")
                    .font(.title)
                    .foregroundStyle(.indigo)
                    .accessibilityHidden(true)
                Text("Dot Grid")
                    .font(.system(.title, design: .rounded, weight: .bold))
                Text("Drag to push the dots aside. Tap to send a ripple.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .background(.regularMaterial, in: .rect(cornerRadius: 24))
            .padding(.horizontal, 40)
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.top, 72)
            .allowsHitTesting(false)
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
    }

    private func figureEight(at date: Date) -> UnitPoint {
        let angle = date.timeIntervalSinceReferenceDate / 4 * 2 * .pi
        return UnitPoint(x: 0.5 + 0.3 * sin(angle), y: 0.58 + 0.12 * sin(angle * 2))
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
    InteractiveDotGridBackgroundDemo()
}
