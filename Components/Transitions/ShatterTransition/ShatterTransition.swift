// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// One triangle of a view broken by ``ShatterTransition``, and the way it flies off.
nonisolated struct ShatterTransitionShard: Equatable {
    /// The three corners, in points of the view.
    var vertices: [CGPoint]
    /// The direction it flies in, as a vector of length 1.
    var direction: CGVector
    /// The share of the force it takes, from 0.55 to 1.
    var speed: Double
    /// The turn it has made by the end, in radians.
    var spin: Double
    /// The share of the transition it waits before it moves, so the far shards leave last.
    var delay: Double

    var center: CGPoint {
        ShatterTransitionLogic.center(of: vertices)
    }

    var area: Double {
        let (a, b, c) = (vertices[0], vertices[1], vertices[2])
        return abs((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)) / 2
    }

    var path: Path {
        Path { $0.addLines(vertices); $0.closeSubpath() }
    }

    /// How far along its own flight it is, from 0 to 1, at a progress of the transition.
    func flight(progress: Double) -> Double {
        let clamped = min(max(progress, 0), 1)
        return min(max((clamped - delay) / (1 - delay), 0), 1)
    }

    /// How far it has moved from its place, pushed by `force` and pulled down by `gravity`, both in points.
    func offset(progress: Double, force: Double, gravity: Double) -> CGSize {
        let time = flight(progress: progress)
        let push = force * speed * time
        return CGSize(width: direction.dx * push, height: direction.dy * push + gravity * time * time)
    }

    func rotation(progress: Double) -> Double {
        spin * flight(progress: progress)
    }

    func opacity(progress: Double) -> Double {
        let time = flight(progress: progress)
        return 1 - time * time
    }
}

nonisolated enum ShatterTransitionLogic {
    /// How far a corner of the grid may stray, as a share of a cell. Under a quarter keeps every cell convex,
    /// so both of its diagonals cut it into two triangles that do not overlap.
    static let jitter = 0.2
    /// The wait of the shard farthest from the origin, as a share of the transition.
    static let farthestDelay = 0.3

    /// Cuts a rectangle into about `count` triangles: a grid whose inner corners stray, each cell split
    /// along one of its diagonals. The same seed gives the same shards.
    static func shards(count: Int, in size: CGSize, origin: CGPoint, seed: UInt64) -> [ShatterTransitionShard] {
        guard size.width > 0, size.height > 0 else { return [] }
        let cells = max(count / 2, 1)
        let columns = max(Int((Double(cells) * size.width / size.height).squareRoot().rounded()), 1)
        let rows = max(Int((Double(cells) / Double(columns)).rounded()), 1)
        let cell = CGSize(width: size.width / Double(columns), height: size.height / Double(rows))
        var random = ShatterTransitionRandom(state: seed)

        var corners: [[CGPoint]] = []
        for row in 0...rows {
            var line: [CGPoint] = []
            for column in 0...columns {
                let dx = (1..<columns).contains(column) ? Double.random(in: -jitter...jitter, using: &random) : 0
                let dy = (1..<rows).contains(row) ? Double.random(in: -jitter...jitter, using: &random) : 0
                line.append(CGPoint(x: (Double(column) + dx) * cell.width, y: (Double(row) + dy) * cell.height))
            }
            corners.append(line)
        }

        let farthest = [CGPoint.zero, CGPoint(x: size.width, y: 0), CGPoint(x: 0, y: size.height), CGPoint(x: size.width, y: size.height)]
            .map { hypot($0.x - origin.x, $0.y - origin.y) }
            .max() ?? 1
        var shards: [ShatterTransitionShard] = []
        for row in 0..<rows {
            for column in 0..<columns {
                let a = corners[row][column], b = corners[row][column + 1]
                let c = corners[row + 1][column + 1], d = corners[row + 1][column]
                let triangles = Bool.random(using: &random) ? [[a, b, c], [a, c, d]] : [[a, b, d], [b, c, d]]
                for vertices in triangles {
                    shards.append(shard(vertices, origin: origin, farthest: farthest, random: &random))
                }
            }
        }
        return shards
    }

    static func center(of vertices: [CGPoint]) -> CGPoint {
        let count = Double(max(vertices.count, 1))
        return CGPoint(x: vertices.map(\.x).reduce(0, +) / count, y: vertices.map(\.y).reduce(0, +) / count)
    }

    private static func shard(_ vertices: [CGPoint], origin: CGPoint, farthest: Double, random: inout ShatterTransitionRandom) -> ShatterTransitionShard {
        let middle = center(of: vertices)
        let away = CGVector(dx: middle.x - origin.x, dy: middle.y - origin.y)
        let angle = atan2(away.dy, away.dx) + Double.random(in: -0.5...0.5, using: &random)
        return ShatterTransitionShard(
            vertices: vertices,
            direction: CGVector(dx: cos(angle), dy: sin(angle)),
            speed: Double.random(in: 0.55...1, using: &random),
            spin: Double.random(in: -2.5...2.5, using: &random),
            delay: farthestDelay * min(hypot(away.dx, away.dy) / max(farthest, 1), 1)
        )
    }
}

/// SplitMix64: small, and the same numbers for the same seed on every device.
private nonisolated struct ShatterTransitionRandom: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}

/// A transition that breaks a view into glass-like shards that fly off, spin and fall, and fade as they go.
/// When the view is inserted the same plays backwards and the shards fly together. Use it as
/// `.transition(.shatter)`, and pace it with the animation you give the change.
///
/// The view is drawn once into a `Canvas` and again clipped to each triangle, so the shards add no
/// views to the hierarchy. While it plays, the real view stays in place, invisible. VoiceOver finds
/// the view until the change and not after it; the shards are hidden from it. A `Canvas` draws what
/// SwiftUI draws itself: a view backed by UIKit, such as a map, shows a placeholder.
///
/// With Reduce Motion on, the view fades instead.
///
/// - Important: The shards draw a separate copy of the view, made when the transition starts. Its
///   own `@State` starts again from its initial value, and its `onAppear` and `task` run again, each
///   time the view shatters or flies together. Keep state and side effects outside the view being
///   shattered, and pass them in, so the shards show what was on screen and nothing runs twice.
struct ShatterTransition: Transition {
    /// About how many triangles the view breaks into. It is rounded to fill a grid, and takes at least 2.
    var shards: Int = 48
    /// How far the fastest shard flies, in points, before gravity bends its path.
    var force: Double = 240
    /// How far every shard falls by the end, in points.
    var gravity: Double = 480
    /// The point the shards fly away from, in the unit space of the view. It follows the direction of
    /// reading: `.leading` is the right edge in a right-to-left layout.
    var origin: UnitPoint = .center

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(
            ShatterTransitionEffect(progress: phase.isIdentity ? 0 : 1, shards: shards, force: force, gravity: gravity, origin: origin)
        )
    }
}

extension Transition where Self == ShatterTransition {
    static var shatter: ShatterTransition { ShatterTransition() }

    /// A shatter with its own number of shards, force, gravity and origin.
    ///
    /// - Parameters:
    ///   - shards: About how many triangles the view breaks into.
    ///   - force: How far the fastest shard flies, in points.
    ///   - gravity: How far every shard falls by the end, in points.
    ///   - origin: The point the shards fly away from, in the unit space of the view.
    static func shatter(shards: Int = 48, force: Double = 240, gravity: Double = 480, origin: UnitPoint = .center) -> ShatterTransition {
        ShatterTransition(shards: shards, force: force, gravity: gravity, origin: origin)
    }
}

/// `Animatable`, so the `Canvas` gets every step of the transition.
private struct ShatterTransitionEffect: ViewModifier, Animatable {
    var progress: Double
    let shards: Int
    let force: Double
    let gravity: Double
    let origin: UnitPoint

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let isBroken = progress > 0 && !reduceMotion
        content
            .opacity(reduceMotion ? 1 - min(max(progress, 0), 1) : isBroken ? 0 : 1)
            .overlay {
                if isBroken {
                    pieces(of: content)
                }
            }
    }

    private func pieces(of content: Content) -> some View {
        let progress = progress, count = shards, force = force, gravity = gravity
        let origin = layoutDirection == .rightToLeft ? UnitPoint(x: 1 - origin.x, y: origin.y) : origin
        return GeometryReader { proxy in
            let size = proxy.size
            // A Canvas clips to its frame, so it reaches past the view as far as a shard can fly.
            let reach = abs(force) + hypot(size.width, size.height) / Double(max(count / 2, 1)).squareRoot()
            Canvas { context, _ in
                guard let symbol = context.resolveSymbol(id: 0) else { return }
                context.translateBy(x: reach, y: reach + max(-gravity, 0))
                let point = CGPoint(x: origin.x * size.width, y: origin.y * size.height)
                for shard in ShatterTransitionLogic.shards(count: count, in: size, origin: point, seed: 1) {
                    let opacity = shard.opacity(progress: progress)
                    guard opacity > 0 else { continue }
                    let offset = shard.offset(progress: progress, force: force, gravity: gravity)
                    var piece = context
                    piece.opacity = opacity
                    piece.translateBy(x: shard.center.x + offset.width, y: shard.center.y + offset.height)
                    piece.rotate(by: .radians(shard.rotation(progress: progress)))
                    piece.translateBy(x: -shard.center.x, y: -shard.center.y)
                    piece.clip(to: shard.path)
                    piece.draw(symbol, at: CGPoint(x: size.width / 2, y: size.height / 2))
                }
            } symbols: {
                content
                    .frame(width: size.width, height: size.height)
                    .tag(0)
            }
            .padding(EdgeInsets(top: -reach - max(-gravity, 0), leading: -reach, bottom: -reach - max(gravity, 0), trailing: -reach))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Demo

struct ShatterTransitionDemo: View {
    @State private var isShown = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true

    var body: some View {
        VStack(spacing: 40) {
            card
                .hidden()
                .overlay {
                    if isShown {
                        card
                            .transition(.shatter)
                    }
                }
                .zIndex(1)

            Button(isShown ? "Shatter" : "Restore", action: toggle)
                .font(.headline)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(.indigo)
                .animation(nil, value: isShown)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying, !reduceMotion else { return }
                toggle()
            }
        }
    }

    private func toggle() {
        withAnimation(isShown ? .linear(duration: 1.2) : .easeOut(duration: 0.9)) {
            isShown.toggle()
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Label("Lumen", systemImage: "sparkles")
                    .font(.title2.weight(.bold))
                Spacer()
                Image(systemName: "wave.3.forward")
                    .font(.title3.weight(.semibold))
                    .accessibilityHidden(true)
            }

            RoundedRectangle(cornerRadius: 7)
                .fill(LinearGradient(colors: [.yellow.opacity(0.9), .orange.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 46, height: 34)
                .accessibilityHidden(true)

            Text("•••• •••• •••• 4821")
                .font(.title3.monospaced().weight(.medium))
                .accessibilityLabel("Card ending in 4821")

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom) {
                    field("CARDHOLDER", value: "Alex Rivera", alignment: .leading)
                    Spacer()
                    field("VALID THRU", value: "08/29", alignment: .trailing)
                }
                VStack(alignment: .leading, spacing: 12) {
                    field("CARDHOLDER", value: "Alex Rivera", alignment: .leading)
                    field("VALID THRU", value: "08/29", alignment: .leading)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(24)
        .background(
            LinearGradient(colors: [.teal, .indigo, .purple], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: .rect(cornerRadius: 26)
        )
        .accessibilityElement(children: .combine)
    }

    private func field(_ title: LocalizedStringKey, value: String, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .opacity(0.7)
            Text(value)
                .font(.subheadline.weight(.semibold).monospacedDigit())
        }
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
    ShatterTransitionDemo()
}
