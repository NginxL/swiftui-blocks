// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// Dice that tumble in 3D across a felt tray and land on random values.
///
/// Tapping the tray or the roll button throws every die; each one is a cube of six faces with
/// their pips, turning and bouncing until the face of its value is in front. The total rolls up
/// once they land, the phone taps, VoiceOver announces the result ("4 and 2, total 6") and the
/// roll joins the list of last rolls. A stepper sets one to four dice. With Reduce Motion the
/// faces crossfade to the result without turning or bouncing.
struct DiceRoller: View {
    /// The dice, their history and the generator they are drawn from. Call
    /// ``DiceRollerGame/roll()`` on it to throw the dice from outside.
    @Binding var game: DiceRollerGame
    /// The text of the button that throws the dice.
    var rollTitle: LocalizedStringResource = "Roll"
    /// The color of the dice. The pips take white or black from it.
    var dieColor: Color = .white
    /// The color of the felt in the tray.
    var feltColor = Color(red: 0.05, green: 0.42, blue: 0.27)

    @State private var angles: [DiceRollerAngles] = []
    @State private var fades = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .headline) private var chip = 26.0

    private let largeEdge: CGFloat = 58
    private let tumble = 1.05
    private let stagger = 0.12
    private let fade = 0.35

    var body: some View {
        VStack(spacing: 18) {
            tray

            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                : AnyLayout(HStackLayout(spacing: 16))
            layout {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Total")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(game.settledTotal, format: .number)
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(game.settledTotal)))
                        .animation(reduceMotion ? nil : .snappy, value: game.settledTotal)
                }
                .accessibilityElement(children: .combine)

                Spacer(minLength: 0)

                Stepper(value: $game.count, in: DiceRollerGame.counts) {
                    Text("Dice: \(game.count)")
                        .font(.headline)
                }
                .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: false)
                .disabled(game.isRolling)
            }

            Button(action: roll) {
                Text(rollTitle)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            history
        }
        .animation(reduceMotion ? nil : .snappy, value: game.count)
        .animation(reduceMotion ? nil : .snappy, value: game.history.first?.id)
        .sensoryFeedback(.impact(weight: .heavy), trigger: game.isRolling) { wasRolling, isRolling in
            wasRolling && !isRolling
        }
        .onChange(of: game.rolls) { throwDice() }
        .onChange(of: game.dice) {
            if !game.isRolling { syncAngles() }
        }
        .onAppear {
            if game.isRolling { game.land() }
            syncAngles()
        }
    }

    private var edge: CGFloat {
        game.count > 3 ? largeEdge * 0.8 : largeEdge
    }

    private var tray: some View {
        Button(action: roll) {
            HStack(spacing: edge * 0.6) {
                ForEach(game.dice.indices, id: \.self) { index in
                    die(at: index)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, minHeight: largeEdge * 3.6)
            .background {
                RoundedRectangle(cornerRadius: 28)
                    .fill(RadialGradient(colors: [feltColor.mix(with: .white, by: 0.12), feltColor.mix(with: .black, by: 0.35)], center: .center, startRadius: 0, endRadius: 220)
                        .shadow(.inner(color: .black.opacity(0.55), radius: 14)))
                    .overlay {
                        RoundedRectangle(cornerRadius: 28)
                            .strokeBorder(LinearGradient(colors: [Color(red: 0.55, green: 0.34, blue: 0.18), Color(red: 0.3, green: 0.17, blue: 0.08)], startPoint: .top, endPoint: .bottom), lineWidth: 9)
                    }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Dice")
        .accessibilityValue(game.isRolling ? Text("Rolling") : Text(verbatim: DiceRollerLogic.announcement(of: game.values)))
        .accessibilityHint("Rolls the dice")
    }

    private func die(at index: Int) -> some View {
        let edge = edge
        let bounces = !reduceMotion

        return DiceRollerCube(angles: angle(at: index), edge: edge, color: dieColor)
            .id(fades)
            .transition(.opacity)
            .keyframeAnimator(initialValue: CGFloat.zero, trigger: bounces ? game.rolls : 0) { content, lift in
                content
                    .offset(y: -lift)
                    .scaleEffect(1 + lift / 110)
                    .background {
                        Ellipse()
                            .fill(.black.opacity(0.4 - lift / 150))
                            .frame(width: edge * (1.25 - lift / 110), height: edge * 0.32)
                            .blur(radius: 4 + lift / 5)
                            .offset(y: edge * 0.72)
                    }
            } keyframes: { _ in
                CubicKeyframe(34, duration: 0.3)
                CubicKeyframe(0, duration: 0.32)
                CubicKeyframe(10, duration: 0.14)
                CubicKeyframe(0, duration: 0.14)
                CubicKeyframe(3, duration: 0.07)
                CubicKeyframe(0, duration: 0.07)
            }
            .frame(width: edge, height: edge)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Last rolls")
                .font(.headline)

            if game.history.isEmpty {
                Text("No rolls yet")
                    .foregroundStyle(.secondary)
                    .transition(.identity)
            }

            ForEach(game.history) { roll in
                HStack(spacing: 6) {
                    ForEach(roll.values.indices, id: \.self) { index in
                        DiceRollerFace(value: roll.values[index], color: dieColor)
                            .frame(width: chip, height: chip)
                            .overlay {
                                RoundedRectangle(cornerRadius: chip * DiceRollerFace.roundness)
                                    .strokeBorder(.separator)
                            }
                    }
                    .environment(\.layoutDirection, .leftToRight)

                    Spacer(minLength: 8)

                    Text(roll.total, format: .number)
                        .font(.headline.monospacedDigit())
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: DiceRollerLogic.announcement(of: roll.values)))
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func angle(at index: Int) -> DiceRollerAngles {
        let die = game.dice[index]
        guard angles.indices.contains(index), game.isRolling || DiceRollerLogic.frontValue(at: angles[index]) == die.value else {
            return DiceRollerLogic.restingAngles(for: die.value, twist: die.twist)
        }
        return angles[index]
    }

    private func syncAngles() {
        angles = game.dice.indices.map(angle(at:))
    }

    private func roll() {
        game.roll()
    }

    private func throwDice() {
        guard game.isRolling else { return }
        let roll = game.rolls
        let targets = game.dice.indices.map { index in
            DiceRollerLogic.angles(
                bringing: game.dice[index].value,
                from: angles.indices.contains(index) ? angles[index] : DiceRollerLogic.restingAngles(for: game.dice[index].value),
                turns: reduceMotion ? (0, 0) : (2, index.isMultiple(of: 2) ? 1 : -1),
                twist: game.dice[index].twist
            )
        }

        guard !reduceMotion else {
            withAnimation(.easeInOut(duration: fade)) {
                fades += 1
                angles = targets
            }
            Task {
                try? await Task.sleep(for: .seconds(fade))
                land(roll)
            }
            return
        }

        angles = targets.indices.map { angles.indices.contains($0) ? angles[$0] : targets[$0] }
        for index in targets.indices {
            withAnimation(.timingCurve(0.2, 0.7, 0.3, 1, duration: tumble + stagger * Double(index))) {
                angles[index] = targets[index]
            } completion: {
                if index == targets.count - 1 { land(roll) }
            }
        }
    }

    private func land(_ roll: Int) {
        guard roll == game.rolls, game.isRolling else { return }
        game.land()
        AccessibilityNotification.Announcement(DiceRollerLogic.announcement(of: game.values)).post()
    }
}

/// A die as a cube: its six faces placed in 3D by `angles`, and only those turned to the camera
/// drawn, over a smaller square-cornered cube that fills the gaps where rounded corners meet.
/// `Animatable` redraws it for every frame of a tumble.
private struct DiceRollerCube: View, Animatable {
    var angles: DiceRollerAngles
    let edge: CGFloat
    let color: Color

    nonisolated var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { AnimatablePair(angles.x, AnimatablePair(angles.y, angles.z)) }
        set { angles = DiceRollerAngles(x: newValue.first, y: newValue.second.first, z: newValue.second.second) }
    }

    var body: some View {
        let core = edge * (1 - DiceRollerFace.roundness)
        ZStack {
            ForEach(DiceRollerLogic.faces, id: \.self) { value in
                if let transform = DiceRollerLogic.projection(of: value, angles: angles, edge: core) {
                    Rectangle()
                        .fill(color)
                        .overlay(.black.opacity(DiceRollerLogic.shade(of: value, angles: angles)))
                        .frame(width: core, height: core)
                        .projectionEffect(transform)
                }
            }
            ForEach(DiceRollerLogic.faces, id: \.self) { value in
                if let transform = DiceRollerLogic.projection(of: value, angles: angles, edge: edge) {
                    DiceRollerFace(value: value, color: color)
                        .overlay {
                            RoundedRectangle(cornerRadius: edge * DiceRollerFace.roundness)
                                .fill(.black.opacity(DiceRollerLogic.shade(of: value, angles: angles)))
                        }
                        .frame(width: edge, height: edge)
                        .projectionEffect(transform)
                }
            }
        }
        .frame(width: edge, height: edge)
    }
}

/// One flat face of a die with its pips.
private struct DiceRollerFace: View {
    static let roundness: CGFloat = 0.16

    let value: Int
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: side * Self.roundness)
                    .fill(color)
                ForEach(Array(DiceRollerLogic.pips(for: value).enumerated()), id: \.offset) { _, pip in
                    Circle()
                        .fill(DiceRollerContrastingForeground(background: color))
                        .frame(width: side * 0.19, height: side * 0.19)
                        .position(x: pip.x * side, y: pip.y * side)
                }
            }
        }
    }
}

/// Turns about the three axes of a die, in degrees: first `x`, then `y`, then `z`.
nonisolated struct DiceRollerAngles: Equatable, Sendable {
    var x: Double
    var y: Double
    var z: Double
}

/// One die: the value it shows and a small turn about the camera axis, so the dice do not land in
/// a perfect row.
nonisolated struct DiceRollerDie: Equatable, Sendable {
    /// From 1 to 6.
    let value: Int
    /// Degrees about the camera axis, within ``DiceRollerLogic/maximumTwist``.
    let twist: Double
}

/// The geometry of a die, without any view. Points are in screen space: x to the right, y down
/// and z toward the camera.
nonisolated enum DiceRollerLogic {
    /// The values on the faces of a die.
    static let faces = 1...6
    /// The largest twist of a landed die about the camera axis, in degrees.
    static let maximumTwist = 14.0
    private static let normals: [SIMD3<Double>] = [[0, 0, 1], [0, -1, 0], [1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, 0, -1]]
    private static let restingTurns: [(x: Double, y: Double)] = [(0, 0), (-90, 0), (0, -90), (0, 90), (90, 0), (0, 180)]
    private static let cameraDistance = 4.0
    private static let near = 0.27
    private static let far = 0.73
    private static let cameraTilt = DiceRollerAngles(x: -24, y: -22, z: 0)
    private static let light = SIMD3<Double>(-0.28, -0.5, 0.85)

    /// The direction a face looks when the die is at rest. Opposite faces add up to seven.
    static func normal(of value: Int) -> SIMD3<Double> {
        normals[faces.contains(value) ? value - 1 : 0]
    }

    /// The value whose face is in front at `angles`, or `nil` while no face is square to the camera.
    static func frontValue(at angles: DiceRollerAngles) -> Int? {
        faces.first { rotated(normal(of: $0), by: angles).z > 0.999 }
    }

    /// The turns that bring the face of `value` to the front, then `twist` about the camera axis.
    static func restingAngles(for value: Int, twist: Double = 0) -> DiceRollerAngles {
        let turn = restingTurns[faces.contains(value) ? value - 1 : 0]
        return DiceRollerAngles(x: turn.x, y: turn.y, z: twist)
    }

    /// The angles a tumble ends on: the resting angles of `value`, at least `turns` whole turns
    /// away from `current` on x and y (backward when negative), and the nearest `twist` on z.
    static func angles(bringing value: Int, from current: DiceRollerAngles, turns: (x: Int, y: Int), twist: Double) -> DiceRollerAngles {
        let rest = restingAngles(for: value, twist: twist)
        return DiceRollerAngles(
            x: turned(from: current.x, to: rest.x, turns: turns.x),
            y: turned(from: current.y, to: rest.y, turns: turns.y),
            z: rest.z + 360 * ((current.z - rest.z) / 360).rounded()
        )
    }

    /// The angle that matches `target` on a circle and lies `turns` whole turns past `current`,
    /// or beyond it in the same direction.
    static func turned(from current: Double, to target: Double, turns: Int) -> Double {
        let goal = (current + 360 * Double(turns) - target) / 360
        return target + 360 * (turns >= 0 ? goal.rounded(.up) : goal.rounded(.down))
    }

    /// `vector` turned by `angles`, first about x, then y, then z.
    static func rotated(_ vector: SIMD3<Double>, by angles: DiceRollerAngles) -> SIMD3<Double> {
        let (sx, cx) = (sin(angles.x * .pi / 180), cos(angles.x * .pi / 180))
        let (sy, cy) = (sin(angles.y * .pi / 180), cos(angles.y * .pi / 180))
        let (sz, cz) = (sin(angles.z * .pi / 180), cos(angles.z * .pi / 180))
        var p = SIMD3(vector.x, vector.y * cx - vector.z * sx, vector.y * sx + vector.z * cx)
        p = SIMD3(p.x * cy + p.z * sy, p.y, -p.x * sy + p.z * cy)
        return SIMD3(p.x * cz - p.y * sz, p.x * sz + p.y * cz, p.z)
    }

    /// A vector of the face of `value`, turned with the die and then by the camera's `tilt`.
    private static func placed(_ vector: SIMD3<Double>, on value: Int, angles: DiceRollerAngles, tilt: DiceRollerAngles) -> SIMD3<Double> {
        let rest = restingAngles(for: value)
        let onFace = rotated(rotated(vector, by: DiceRollerAngles(x: 0, y: -rest.y, z: 0)), by: DiceRollerAngles(x: -rest.x, y: 0, z: 0))
        return rotated(rotated(onFace, by: angles), by: tilt)
    }

    /// The transform that draws an `edge` by `edge` face of `value` where it sits on the cube, in
    /// perspective, or `nil` when the face is turned away from the camera.
    static func projection(of value: Int, angles: DiceRollerAngles, edge: Double, tilt: DiceRollerAngles = cameraTilt) -> ProjectionTransform? {
        let half = edge / 2
        let distance = edge * cameraDistance
        let across = placed(SIMD3(1, 0, 0), on: value, angles: angles, tilt: tilt)
        let down = placed(SIMD3(0, 1, 0), on: value, angles: angles, tilt: tilt)
        let normal = placed(SIMD3(0, 0, 1), on: value, angles: angles, tilt: tilt)
        let center = normal * half
        guard (normal * (SIMD3(0, 0, distance) - center)).sum() > 1e-6 else { return nil }

        let origin = center - (across + down) * half
        var transform = ProjectionTransform()
        transform.m13 = -across.z / distance
        transform.m23 = -down.z / distance
        transform.m33 = 1 - origin.z / distance
        transform.m11 = half * transform.m13 + across.x
        transform.m12 = half * transform.m13 + across.y
        transform.m21 = half * transform.m23 + down.x
        transform.m22 = half * transform.m23 + down.y
        transform.m31 = half * transform.m33 + origin.x
        transform.m32 = half * transform.m33 + origin.y
        return transform
    }

    /// How dark the face of `value` is drawn, from 0 when it faces the light.
    static func shade(of value: Int, angles: DiceRollerAngles) -> Double {
        let normal = placed(SIMD3(0, 0, 1), on: value, angles: angles, tilt: cameraTilt)
        let facing = (normal * light).sum() / (light * light).sum().squareRoot()
        return (1 - max(facing, 0)) * 0.38
    }

    /// Where the pips of `value` sit on a face, from 0 to 1 on each side.
    static func pips(for value: Int) -> [CGPoint] {
        let center = CGPoint(x: 0.5, y: 0.5)
        let diagonal = [CGPoint(x: near, y: near), CGPoint(x: far, y: far)]
        let corners = diagonal + [CGPoint(x: far, y: near), CGPoint(x: near, y: far)]
        switch value {
        case 1: return [center]
        case 2: return diagonal
        case 3: return diagonal + [center]
        case 4: return corners
        case 5: return corners + [center]
        case 6: return corners + [CGPoint(x: near, y: 0.5), CGPoint(x: far, y: 0.5)]
        default: return []
        }
    }

    /// `count` dice with random values and twists.
    static func draw(_ count: Int, using generator: inout some RandomNumberGenerator) -> [DiceRollerDie] {
        (0..<max(count, 0)).map { _ in
            DiceRollerDie(value: Int.random(in: faces, using: &generator), twist: Double.random(in: -maximumTwist...maximumTwist, using: &generator))
        }
    }

    /// What VoiceOver reads for a roll: "4 and 2, total 6", or the value alone for one die. The
    /// list follows the conventions of `locale`.
    static func announcement(of values: [Int], locale: Locale = .autoupdatingCurrent) -> String {
        let list = values.map { $0.formatted(.number.locale(locale)) }.formatted(.list(type: .and).locale(locale))
        guard values.count > 1 else { return list }
        return String(localized: "\(list), total \(values.reduce(0, +))")
    }
}

/// A random number generator that gives the same numbers for the same seed (SplitMix64).
nonisolated struct DiceRollerSeededGenerator: RandomNumberGenerator, Equatable, Sendable {
    private var state: UInt64

    /// Creates a generator that always starts the same sequence for `seed`.
    init(seed: UInt64) {
        state = seed
    }

    /// Creates a generator with a random seed.
    init() {
        self.init(seed: UInt64.random(in: .min ... .max))
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// The dice of a ``DiceRoller``, their last rolls and the generator they come from, without any view.
nonisolated struct DiceRollerGame: Equatable, Sendable {
    /// A roll that landed.
    struct Roll: Identifiable, Equatable, Sendable {
        /// The number of the roll, from 1.
        let id: Int
        /// The values of the dice, from leading to trailing.
        let values: [Int]
        /// The sum of the values.
        var total: Int { values.reduce(0, +) }
    }

    /// How many dice there can be.
    static let counts = 1...4

    /// The dice, from leading to trailing. While rolling, the values they will land on.
    private(set) var dice: [DiceRollerDie]
    /// The rolls that landed, newest first.
    private(set) var history: [Roll] = []
    /// Whether the dice are in the air: between ``roll()`` and ``land()``.
    private(set) var isRolling = false
    /// How many times the dice were thrown.
    private(set) var rolls = 0
    /// The total of the dice as they last landed, which holds while they are in the air.
    private(set) var settledTotal = 0
    /// How many rolls ``history`` keeps.
    let historyLimit: Int
    private var generator: DiceRollerSeededGenerator

    /// Creates dice with random values.
    ///
    /// - Parameters:
    ///   - count: How many dice, from 1 to 4.
    ///   - historyLimit: How many landed rolls to keep.
    ///   - generator: Where the values come from. Pass a seed to roll the same dice every time.
    init(count: Int = 2, historyLimit: Int = 5, generator: DiceRollerSeededGenerator = .init()) {
        self.generator = generator
        self.historyLimit = max(historyLimit, 0)
        dice = []
        dice = DiceRollerLogic.draw(Self.clamped(count), using: &self.generator)
        settledTotal = total
    }

    /// How many dice there are, from 1 to 4. It does not change while they are in the air; a new
    /// die comes with a random value.
    var count: Int {
        get { dice.count }
        set {
            let count = Self.clamped(newValue)
            guard !isRolling, count != dice.count else { return }
            if count < dice.count {
                dice.removeLast(dice.count - count)
            } else {
                dice += DiceRollerLogic.draw(count - dice.count, using: &generator)
            }
            settledTotal = total
        }
    }

    /// The values of the dice, from leading to trailing.
    var values: [Int] { dice.map(\.value) }
    /// The sum of the values.
    var total: Int { values.reduce(0, +) }

    /// Throws the dice: draws their new values and keeps them in the air until ``land()``.
    ///
    /// - Returns: `false`, and nothing changes, when the dice are already in the air.
    @discardableResult
    mutating func roll() -> Bool {
        guard !isRolling else { return false }
        dice = DiceRollerLogic.draw(dice.count, using: &generator)
        rolls += 1
        isRolling = true
        return true
    }

    /// Lands the dice: updates the total and adds the roll to ``history``.
    mutating func land() {
        guard isRolling else { return }
        isRolling = false
        settledTotal = total
        history.insert(Roll(id: rolls, values: values), at: 0)
        history = Array(history.prefix(historyLimit))
    }

    private static func clamped(_ count: Int) -> Int {
        min(max(count, counts.lowerBound), counts.upperBound)
    }
}

/// White or black, whichever reads better on `background`.
nonisolated struct DiceRollerContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct DiceRollerDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var game = DiceRollerGame(count: 2, generator: DiceRollerSeededGenerator(seed: 24))

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Game Night")
                        .font(.largeTitle.bold())
                    Text("Tap the tray to roll")
                        .foregroundStyle(.secondary)
                }

                DiceRoller(game: $game)
            }
            .padding(20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(game.rolls == 0 ? 0.4 : 2.2))
                guard !Task.isCancelled, isAutoPlaying else { return }
                game.roll()
            }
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
    DiceRollerDemo()
}
