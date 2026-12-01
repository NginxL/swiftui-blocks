// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum MoodFlowerPickerLogic {
    /// The steps of the scale, from very unpleasant to very pleasant.
    static let steps = -3...3

    private static var lowest: Double { Double(steps.lowerBound) }
    private static var span: Double { Double(steps.upperBound - steps.lowerBound) }

    /// One color per step, in the order of `steps`.
    private static let palette = [
        MoodFlowerPickerColor(hue: 0.756, saturation: 0.62, brightness: 0.80),
        MoodFlowerPickerColor(hue: 0.717, saturation: 0.58, brightness: 0.86),
        MoodFlowerPickerColor(hue: 0.661, saturation: 0.52, brightness: 0.92),
        MoodFlowerPickerColor(hue: 0.594, saturation: 0.66, brightness: 0.95),
        MoodFlowerPickerColor(hue: 0.494, saturation: 0.62, brightness: 0.82),
        MoodFlowerPickerColor(hue: 0.128, saturation: 0.80, brightness: 0.99),
        MoodFlowerPickerColor(hue: 0.072, saturation: 0.82, brightness: 0.99),
    ]

    static func clamped(_ step: Int) -> Int {
        min(max(step, steps.lowerBound), steps.upperBound)
    }

    /// `position` kept inside the scale. A value that is not a number becomes neutral.
    static func clamped(position: Double) -> Double {
        guard position.isFinite else { return 0 }
        return min(max(position, lowest), lowest + span)
    }

    static func step(nearest position: Double) -> Int {
        Int(clamped(position: position).rounded())
    }

    /// The position at a fraction of the track, where 0 is its leading end.
    static func position(atFraction fraction: Double) -> Double {
        guard fraction.isFinite else { return 0 }
        return lowest + span * min(max(fraction, 0), 1)
    }

    static func fraction(of position: Double) -> Double {
        (clamped(position: position) - lowest) / span
    }

    static func title(forStep step: Int) -> LocalizedStringResource {
        switch clamped(step) {
        case -3: "Very Unpleasant"
        case -2: "Unpleasant"
        case -1: "Slightly Unpleasant"
        case 0: "Neutral"
        case 1: "Slightly Pleasant"
        case 2: "Pleasant"
        default: "Very Pleasant"
        }
    }

    /// The outline for a position, which changes linearly from a tight star to an open blossom.
    static func form(at position: Double) -> MoodFlowerPickerForm {
        let pleasantness = fraction(of: position)
        return MoodFlowerPickerForm(
            petals: 6 + 6 * pleasantness,
            depth: 0.5 - 0.2 * pleasantness,
            roundness: pleasantness,
            openness: 0.68 + 0.32 * pleasantness
        )
    }

    /// The color for a position, blended between the colors of the two steps around it.
    static func color(at position: Double) -> MoodFlowerPickerColor {
        let offset = clamped(position: position) - lowest
        let index = min(Int(offset), palette.count - 2)
        return palette[index].mixed(with: palette[index + 1], by: offset - Double(index))
    }
}

/// The parameters of the radial function that draws the flower.
nonisolated struct MoodFlowerPickerForm: Equatable {
    /// How many petals go around. Between two whole numbers the petals spread out from the top
    /// and the one at the bottom splits in two, so the outline stays the same on both sides.
    var petals: Double
    /// How far a valley between petals sits below a tip, as a fraction of the tip's radius.
    var depth: Double
    /// From 0, petals with straight sides and a sharp tip, to 1, round petals.
    var roundness: Double
    /// The radius of a tip, as a fraction of half the shorter side.
    var openness: Double

    /// The distance from the center at an angle in radians, measured clockwise from the top.
    ///
    /// - Parameters:
    ///   - angle: The angle in radians, measured clockwise from the top.
    ///   - offsetByHalfPetal: Whether a valley sits at the top instead of a tip, for petals drawn
    ///     between the tips of another flower.
    func radius(atAngle angle: Double, offsetByHalfPetal: Bool = false) -> Double {
        let fromTop = abs(angle.remainder(dividingBy: 2 * .pi))
        return openness * (1 - depth + depth * petal(at: fromTop, phase: offsetByHalfPetal ? 0 : 0.5))
    }

    /// The height of a petal, from 0 in a valley to 1 at a tip.
    private func petal(at angle: Double, phase: Double) -> Double {
        let turn = petals * (angle / (2 * .pi)) + phase
        let distance = abs(2 * (turn - turn.rounded(.down)) - 1)
        let spike = (1 - distance) * (1 - distance)
        let round = (1 - distance * distance).squareRoot()
        return spike + (round - spike) * roundness
    }
}

nonisolated struct MoodFlowerPickerColor: Equatable {
    var hue: Double
    var saturation: Double
    var brightness: Double

    var color: Color { Color(hue: hue, saturation: saturation, brightness: brightness) }

    /// A paler version for the heart of the flower.
    var pale: Color { Color(hue: hue, saturation: saturation * 0.35, brightness: min(brightness + 0.1, 1)) }

    /// A deeper version for the petals behind.
    var deep: Color { Color(hue: hue, saturation: min(saturation * 1.1, 1), brightness: brightness * 0.8) }

    /// The color `amount` of the way to `other`. Across a long stretch of hue it fades a little
    /// on the way, so the blend from teal to yellow passes through a soft green instead of a vivid one.
    func mixed(with other: Self, by amount: Double) -> Self {
        let fade = abs(other.hue - hue) * amount * (1 - amount) * 2.5
        return Self(
            hue: hue + (other.hue - hue) * amount,
            saturation: saturation + (other.saturation - saturation) * amount - fade,
            brightness: brightness + (other.brightness - brightness) * amount
        )
    }
}

/// The outline of a flower for a mood, centered and as large as the shorter side allows.
///
/// From very unpleasant to very pleasant it morphs from a tight star with six sharp points to an
/// open blossom with twelve round petals. Changing `position` inside an animation morphs it.
nonisolated struct MoodFlowerPickerShape: Shape {
    /// The mood, from -3 for very unpleasant to 3 for very pleasant. Values in between blend the
    /// forms of the steps around them.
    var position: Double
    /// Whether the petals sit half a petal around, between the tips of the flower at the same
    /// position.
    var offsetByHalfPetal = false

    private static let sampleCount = 540

    var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let form = MoodFlowerPickerLogic.form(at: position)
        let scale = min(rect.width, rect.height) / 2
        guard scale > 0 else { return Path() }

        var path = Path()
        for index in 0..<Self.sampleCount {
            let angle = 2 * Double.pi * Double(index) / Double(Self.sampleCount)
            let radius = form.radius(atAngle: angle, offsetByHalfPetal: offsetByHalfPetal) * scale
            let point = CGPoint(x: rect.midX + radius * sin(angle), y: rect.midY - radius * cos(angle))
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}

/// A mood picker where a flower shows the feeling: a slider of seven steps morphs it from a tight,
/// spiky violet form into a round, open orange blossom, and the name of the feeling follows below.
///
/// The flower breathes and turns slowly. With Reduce Motion on it stays still, and only morphs as
/// the value changes. The slider follows the layout direction, and VoiceOver reads the whole picker
/// as one adjustable element whose value is the name of the feeling.
struct MoodFlowerPicker: View {
    /// The step picked, from -3 for very unpleasant through 0 for neutral to 3 for very pleasant.
    /// A value outside that range is drawn at its nearest end.
    @Binding var value: Int
    /// The name VoiceOver reads for the picker.
    var label: LocalizedStringResource

    private let thumbSize: CGFloat = 28
    private let trackHeight: CGFloat = 10
    private let breathPeriod = 4.5
    private let degreesPerSecond = 6.0

    @State private var position: Double
    @State private var width: CGFloat = 0
    @GestureState private var isDragging = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    /// Creates a mood picker.
    ///
    /// - Parameters:
    ///   - value: The step picked, from -3 to 3.
    ///   - label: The name VoiceOver reads for the picker.
    init(value: Binding<Int>, label: LocalizedStringResource = "Mood") {
        _value = value
        self.label = label
        _position = State(initialValue: Double(MoodFlowerPickerLogic.clamped(value.wrappedValue)))
    }

    private var travel: CGFloat { max(width - thumbSize, 0) }

    private var settle: Animation {
        reduceMotion ? .easeInOut(duration: 0.3) : .spring(duration: 0.6, bounce: 0.2)
    }

    var body: some View {
        VStack(spacing: 28) {
            flower
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 300)

            Text(MoodFlowerPickerLogic.title(forStep: value))
                .font(.title.bold())
                .multilineTextAlignment(.center)

            slider
        }
        .sensoryFeedback(trigger: value) { _, _ in isDragging ? .selection : nil }
        .onChange(of: value) { _, step in
            guard !isDragging else { return }
            withAnimation(settle) { position = Double(MoodFlowerPickerLogic.clamped(step)) }
        }
        .onChange(of: isDragging) { _, dragging in
            guard !dragging else { return }
            withAnimation(settle) { position = Double(MoodFlowerPickerLogic.clamped(value)) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(MoodFlowerPickerLogic.title(forStep: value)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = MoodFlowerPickerLogic.clamped(value + 1)
            case .decrement: value = MoodFlowerPickerLogic.clamped(value - 1)
            @unknown default: break
            }
        }
    }

    private var flower: some View {
        let position = position
        let reduceMotion = reduceMotion
        let breathPeriod = breathPeriod
        let degreesPerSecond = degreesPerSecond

        return TimelineView(.animation(paused: reduceMotion)) { timeline in
            let seconds = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            let breath = sin(seconds * 2 * .pi / breathPeriod) * 0.035
            let turn = seconds.truncatingRemainder(dividingBy: 360 / degreesPerSecond) * degreesPerSecond

            MoodFlowerPickerBloom(position: position)
                .scaleEffect(1 + breath)
                .rotationEffect(.degrees(turn))
        }
        .accessibilityHidden(true)
    }

    private var slider: some View {
        let fraction = MoodFlowerPickerLogic.fraction(of: position)

        return VStack(spacing: 6) {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(LinearGradient(colors: MoodFlowerPickerLogic.steps.map { MoodFlowerPickerLogic.color(at: Double($0)).color }, startPoint: .leading, endPoint: .trailing))
                    .frame(height: trackHeight)

                HStack(spacing: 0) {
                    ForEach(MoodFlowerPickerLogic.steps, id: \.self) { step in
                        Circle()
                            .fill(.white.opacity(0.75))
                            .frame(width: 4, height: 4)
                        if step < MoodFlowerPickerLogic.steps.upperBound { Spacer(minLength: 0) }
                    }
                }
                .padding(.horizontal, thumbSize / 2 - 2)

                Circle()
                    .fill(.white)
                    .overlay(Circle().fill(MoodFlowerPickerLogic.color(at: position).color).padding(7))
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
                    .frame(width: thumbSize, height: thumbSize)
                    .offset(x: CGFloat(fraction) * travel)
            }
            .frame(height: 44)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .contentShape(.rect)
            .gesture(drag)

            ViewThatFits(in: .horizontal) {
                HStack {
                    endLabels
                }
                VStack(alignment: .leading, spacing: 2) {
                    endLabels
                }
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var endLabels: some View {
        Text(MoodFlowerPickerLogic.title(forStep: MoodFlowerPickerLogic.steps.lowerBound))
            .frame(maxWidth: .infinity, alignment: .leading)
        Text(MoodFlowerPickerLogic.title(forStep: MoodFlowerPickerLogic.steps.upperBound))
            .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isDragging) { _, dragging, _ in dragging = true }
            .onChanged { drag in
                guard travel > 0 else { return }
                // The track is mirrored in a right-to-left layout and the touch is not.
                let x = layoutDirection == .rightToLeft ? width - drag.location.x : drag.location.x
                let moved = MoodFlowerPickerLogic.position(atFraction: Double((x - thumbSize / 2) / travel))
                withAnimation(abs(moved - position) > 0.5 ? .snappy(duration: 0.25) : nil) { position = moved }

                let step = MoodFlowerPickerLogic.step(nearest: moved)
                if step != value { value = step }
            }
    }
}

/// The flower, its glow and its colors, all redrawn from the same animated position so the color
/// travels through the palette instead of fading straight to the next one.
private struct MoodFlowerPickerBloom: View, Animatable {
    var position: Double

    nonisolated var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        let form = MoodFlowerPickerLogic.form(at: position)
        let color = MoodFlowerPickerLogic.color(at: position)

        ZStack {
            Circle()
                .fill(color.color)
                .opacity(0.55)
                .blur(radius: 48)
                .scaleEffect(0.5 + 0.4 * form.openness)

            MoodFlowerPickerShape(position: position, offsetByHalfPetal: true)
                .fill(color.deep)

            MoodFlowerPickerShape(position: position)
                .fill(EllipticalGradient(colors: [color.pale, color.color], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
                .scaleEffect(0.84)
                .shadow(color: color.color.opacity(0.4), radius: 12)

            Circle()
                .fill(color.pale.opacity(0.85))
                .scaleEffect(0.14 + 0.06 * form.openness)
                .blur(radius: 2)
        }
    }
}

// MARK: - Demo

struct MoodFlowerPickerDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var mood = 0
    @State private var isSaved = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                Text("Daily Mood")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                Text("How have you felt overall today?")
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 24)

            Spacer(minLength: 16)

            MoodFlowerPicker(value: $mood, label: "Mood today")

            Spacer(minLength: 16)

            Button {
                isAutoPlaying = false
                isSaved = true
            } label: {
                Label(isSaved ? "Saved" : "Next", systemImage: isSaved ? "checkmark" : "arrow.forward")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .foregroundStyle(Color(.systemBackground))
                    .background(Color.primary, in: .capsule)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .padding(.bottom, 8)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .animation(.snappy, value: isSaved)
        .task(id: isSaved) {
            guard isSaved else { return }
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled else { return }
            isSaved = false
        }
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            var direction = -1

            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(0.7))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if !MoodFlowerPickerLogic.steps.contains(mood + direction) { direction = -direction }
                mood += direction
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
    MoodFlowerPickerDemo()
}
