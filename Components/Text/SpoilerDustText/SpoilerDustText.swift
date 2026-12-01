// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// Text hidden under moving dust that scatters from the touch to reveal it.
///
/// The dust fills the rectangle of each line of the real text, so it follows the text over as
/// many lines as it wraps, in either layout direction. A tap reveals the text, and another hides
/// it again; changing `isRevealed` from code does the same, from the last touch or the middle. With
/// Reduce Motion on, the dust stands still and crossfades with the text. VoiceOver reads it as a
/// hidden spoiler with an action to reveal it, and then reads the text.
struct SpoilerDustText: View {
    /// The text to hide, on as many lines as it needs.
    let text: String
    /// Whether the text shows. A tap flips it.
    @Binding var isRevealed: Bool
    /// How many specks cover each square point of text, from 0 to 1.
    ///
    /// A long text draws 3,000 specks at most, spread more thinly over its lines.
    var density = 0.35
    /// The color of the dust. Without one, the dust takes the foreground style of the text.
    var color: Color?

    @State private var origin: CGPoint?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let touchPadding: CGFloat = 13

    var body: some View {
        Text(text)
            .opacity(isRevealed ? 1 : 0)
            .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                GeometryReader { proxy in
                    SpoilerDustTextField(
                        lines: lines(of: layouts, in: proxy),
                        progress: isRevealed ? 1 : 0,
                        isRevealed: isRevealed,
                        origin: origin ?? CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2),
                        density: density,
                        color: color,
                        moves: !reduceMotion
                    )
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.35) : .easeOut(duration: 0.9), value: isRevealed)
            .padding(touchPadding)
            .contentShape(.rect)
            .onTapGesture(coordinateSpace: .local) { location in
                origin = CGPoint(x: location.x - touchPadding, y: location.y - touchPadding)
                isRevealed.toggle()
            }
            .padding(-touchPadding)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(isRevealed ? Text(text) : Text("Hidden spoiler"))
            .accessibilityAddTraits(isRevealed ? [] : .isButton)
            .accessibilityAction { toggleForAssistiveTechnology() }
            .accessibilityAction(named: isRevealed ? Text("Hide spoiler") : Text("Reveal spoiler")) {
                toggleForAssistiveTechnology()
            }
    }

    private func lines(of layouts: Text.LayoutKey.Value, in proxy: GeometryProxy) -> [CGRect] {
        layouts.flatMap { anchored in
            let origin = proxy[anchored.origin]
            return anchored.layout.map { $0.typographicBounds.rect.offsetBy(dx: origin.x, dy: origin.y) }
        }
    }

    private func toggleForAssistiveTechnology() {
        origin = nil
        isRevealed.toggle()
        if isRevealed {
            AccessibilityNotification.Announcement(text).post()
        }
    }
}

// MARK: - Dust

private struct SpoilerDustTextField: View, Animatable {
    var lines: [CGRect]
    nonisolated var progress: Double
    var isRevealed: Bool
    var origin: CGPoint
    var density: Double
    var color: Color?
    var moves: Bool

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        if progress < 1 {
            if moves {
                TimelineView(.animation(paused: isRevealed)) { timeline in
                    canvas(time: timeline.date.timeIntervalSinceReferenceDate)
                }
            } else {
                canvas(time: 0)
            }
        }
    }

    private func canvas(time: Double) -> some View {
        let lines = lines
        let progress = progress
        let origin = origin
        let density = density
        let moves = moves
        let shading = color.map { GraphicsContext.Shading.color($0) } ?? .foreground
        let margin = SpoilerDustTextLogic.maximumScatter
        let buckets = 4

        return Canvas { context, _ in
            context.translateBy(x: margin, y: margin)
            var paths = Array(repeating: Path(), count: buckets)

            let counts = SpoilerDustTextLogic.speckCounts(in: lines, density: density)
            for (line, rect) in lines.enumerated() {
                for index in 0..<counts[line] {
                    let speck = SpoilerDustTextSpeck(line: line, index: index)
                    var point = speck.position(in: rect, at: time)
                    var alpha = speck.brightness(at: time)

                    if moves {
                        alpha *= SpoilerDustTextLogic.fade(distance: point.distance(to: origin), progress: progress)
                        point = SpoilerDustTextLogic.scattered(point, from: origin, progress: progress, speck: speck)
                    } else {
                        alpha *= 1 - progress
                    }
                    guard alpha > 0.02 else { continue }

                    let radius = speck.diameter / 2
                    let bucket = min(Int(alpha * Double(buckets)), buckets - 1)
                    paths[bucket].addEllipse(in: CGRect(x: point.x - radius, y: point.y - radius, width: speck.diameter, height: speck.diameter))
                }
            }

            for (bucket, path) in paths.enumerated() {
                var layer = context
                layer.opacity = (Double(bucket) + 0.5) / Double(buckets)
                layer.fill(path, with: shading)
            }
        }
        .padding(-margin)
    }
}

// MARK: - Logic

nonisolated struct SpoilerDustTextSpeck: Equatable, Sendable {
    let start: CGPoint
    let velocity: CGVector
    let twinkleOffset: Double
    let twinkleRate: Double
    let diameter: CGFloat
    let angle: Double
    let reach: Double

    /// The speck `index` of line `line`, the same on every run.
    init(line: Int, index: Int) {
        let seed = UInt64(truncatingIfNeeded: line) << 32 | UInt64(truncatingIfNeeded: index)
        var draw = 0
        func next() -> Double {
            defer { draw += 1 }
            return SpoilerDustTextLogic.unit(seed: seed, draw: draw)
        }
        func signed(_ value: Double) -> Double { next() < 0.5 ? -value : value }

        start = CGPoint(x: next(), y: next())
        velocity = CGVector(dx: signed(3 + 7 * next()), dy: signed(1.5 + 4 * next()))
        twinkleOffset = next() * 2 * .pi
        twinkleRate = 1.5 + 3 * next()
        diameter = 0.7 + 0.7 * next()
        angle = next() * 2 * .pi
        reach = 0.6 + 0.8 * next()
    }

    /// Where the speck is at `time`, in seconds: it drifts and bounces inside `rect`.
    func position(in rect: CGRect, at time: Double) -> CGPoint {
        CGPoint(
            x: rect.minX + rect.width * Self.bounce(start.x, speed: velocity.dx, across: rect.width, at: time),
            y: rect.minY + rect.height * Self.bounce(start.y, speed: velocity.dy, across: rect.height, at: time)
        )
    }

    /// How bright the speck twinkles at `time`, from 0.3 to 1.
    func brightness(at time: Double) -> Double {
        0.65 + 0.35 * sin(twinkleOffset + twinkleRate * time)
    }

    private static func bounce(_ start: Double, speed: Double, across length: Double, at time: Double) -> Double {
        guard length > 0 else { return 0 }
        let phase = start + speed * time / (2 * length)
        return abs(2 * (phase - phase.rounded(.down)) - 1)
    }
}

nonisolated enum SpoilerDustTextLogic {
    static let maximumSpecks = 3000
    private static let maximumDelay = 0.35
    private static let delayDistance = 240.0
    private static let minimumPush = 16.0
    private static let extraPush = 44.0
    private static let pushFalloff = 50.0
    private static let maximumReach = 1.4

    /// The farthest a speck travels from its line when it scatters, in points.
    static let maximumScatter = (minimumPush + extraPush) * maximumReach

    /// The `draw`-th number of a SplitMix64 stream that starts at `seed`.
    static func random(seed: UInt64, draw: Int = 0) -> UInt64 {
        var z = seed &+ (UInt64(truncatingIfNeeded: draw) &+ 1) &* 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// The `draw`-th number of the stream from `seed`, from 0 up to 1.
    static func unit(seed: UInt64, draw: Int) -> Double {
        Double(random(seed: seed, draw: draw) >> 11) / Double(UInt64(1) << 53)
    }

    /// How many specks cover each of `lines` at `density` specks per square point.
    ///
    /// Past `maximumSpecks` in all, every line gets fewer in proportion to its area.
    static func speckCounts(in lines: [CGRect], density: Double) -> [Int] {
        guard density.isFinite, density > 0 else { return lines.map { _ in 0 } }
        let wanted = lines.map { Double(max($0.width, 0) * max($0.height, 0)) * min(density, 1) }
        let scale = min(1, Double(maximumSpecks) / max(wanted.reduce(0, +), 1))
        return wanted.map { Int($0 * scale) }
    }

    /// How far the scatter has gone at `distance` points from the touch, from 0 to 1.
    ///
    /// Specks near the touch leave first, so the reveal spreads out from the finger.
    static func localProgress(distance: Double, progress: Double) -> Double {
        let delay = maximumDelay * min(max(distance, 0) / delayDistance, 1)
        return min(max((progress - delay) / (1 - maximumDelay), 0), 1)
    }

    /// How many points a speck at `distance` from the touch has moved at `progress`, from 0 to 1.
    static func scatterOffset(distance: Double, progress: Double) -> Double {
        let local = localProgress(distance: distance, progress: progress)
        let eased = 1 - (1 - local) * (1 - local)
        return eased * (minimumPush + extraPush * pushFalloff / (pushFalloff + max(distance, 0)))
    }

    /// How much of a speck at `distance` from the touch still shows at `progress`.
    static func fade(distance: Double, progress: Double) -> Double {
        1 - localProgress(distance: distance, progress: progress)
    }

    /// Where `point` has gone at `progress`, pushed away from `origin`.
    static func scattered(_ point: CGPoint, from origin: CGPoint, progress: Double, speck: SpoilerDustTextSpeck) -> CGPoint {
        let distance = point.distance(to: origin)
        let away = distance > 0.5 ? atan2(point.y - origin.y, point.x - origin.x) : speck.angle
        let heading = away + (speck.angle - .pi) / 4
        let offset = scatterOffset(distance: distance, progress: progress) * speck.reach
        return CGPoint(x: point.x + cos(heading) * offset, y: point.y + sin(heading) * offset)
    }
}

private extension CGPoint {
    nonisolated func distance(to other: CGPoint) -> Double {
        hypot(x - other.x, y - other.y)
    }
}

// MARK: - Demo

struct SpoilerDustTextDemo: View {
    @State private var firstRevealed = false
    @State private var secondRevealed = false

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @ScaledMetric(relativeTo: .headline) private var avatarSize = 40.0

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(spacing: 10) {
                    Text("Today 9:41")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)

                    bubble(isMine: false) {
                        Text("Finished the last episode at two in the morning.")
                    }
                    bubble(isMine: false) {
                        Text("Okay, the twist:")
                        SpoilerDustText(text: "The lighthouse keeper was the narrator the whole time.", isRevealed: $firstRevealed)
                    }
                    bubble(isMine: true) {
                        Text("I'm only on episode four. Tell me nothing!")
                    }
                    bubble(isMine: true) {
                        Text("My guess, for the record:")
                        SpoilerDustText(text: "The twin sister sent every letter.", isRevealed: $secondRevealed)
                    }
                    bubble(isMine: false) {
                        Text("Tap the dust when you're ready.")
                    }
                }
                .padding(16)
            }
            .scrollBounceBehavior(.basedOnSize)

            composer
        }
        .background(Color(.systemBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(firstRevealed ? 1.5 : 1.9))
                guard !Task.isCancelled, isAutoPlaying else { return }
                firstRevealed.toggle()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "book.closed.fill")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: avatarSize, height: avatarSize)
                .background(.orange.gradient, in: .circle)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Series Club")
                    .font(.headline)
                Text("Noor, Theo and you")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Divider() }
    }

    private var composer: some View {
        HStack(spacing: 10) {
            Text("Message")
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .overlay { Capsule().strokeBorder(.quaternary) }
            Image(systemName: "arrow.up.circle.fill")
                .font(.title)
                .foregroundStyle(.blue)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .accessibilityHidden(true)
    }

    private func bubble(isMine: Bool, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            content()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .foregroundStyle(isMine ? .white : .primary)
        .background(isMine ? AnyShapeStyle(.blue) : AnyShapeStyle(Color(.secondarySystemFill)), in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .contain)
        .frame(maxWidth: 300, alignment: isMine ? .trailing : .leading)
        .frame(maxWidth: .infinity, alignment: isMine ? .trailing : .leading)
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
    SpoilerDustTextDemo()
}
