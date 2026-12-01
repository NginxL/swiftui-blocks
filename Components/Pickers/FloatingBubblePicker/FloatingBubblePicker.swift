// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A multi-select picker of floating bubbles, with a footer that counts the choices and offers to continue.
///
/// The bubbles drift gently and never overlap: a small simulation pulls them to
/// the center, keeps them apart and damps their speed. Tapping a bubble selects
/// it, and it grows, fills with its color and shows a checkmark while its
/// neighbours move aside. VoiceOver reads the bubbles as a plain list in the
/// order of `options`, each a button with its selected state.
///
/// With Reduce Motion on, the bubbles are arranged once, with room for each to
/// grow, and stay still. Larger text makes the bubbles and their labels larger,
/// until the largest chosen bubble would take 70 % of the width, and the field
/// asks for the height they need.
///
/// - Important: Place the picker in a `ScrollView`. Its field never takes less
///   than the height its bubbles need, which can be more than a screen at large
///   text sizes and, with Reduce Motion, even at the default size; outside a
///   scroll view it overflows and hides the footer.
struct FloatingBubblePicker: View {
    /// The choices, one bubble each, drawn in this order for VoiceOver.
    let options: [FloatingBubblePickerOption]
    /// The identifiers of the chosen options. Each tap adds or removes one.
    @Binding var selection: Set<String>
    /// How many options must be chosen before Continue is enabled.
    var minimumSelection = 1
    /// The title of the button in the footer.
    var continueTitle: LocalizedStringResource = "Continue"
    /// What Continue does, once enough options are chosen.
    var onContinue: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var count: Int {
        options.filter { selection.contains($0.id) }.count
    }

    var body: some View {
        VStack(spacing: 16) {
            FloatingBubblePickerField(options: options, selection: $selection)
            footer
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    @ViewBuilder
    private var footer: some View {
        let remaining = FloatingBubblePickerLogic.remaining(count: count, minimum: minimumSelection)

        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 12) {
                summary(remaining: remaining)
                continueButton(remaining: remaining)
            }
        } else {
            HStack(spacing: 12) {
                summary(remaining: remaining)
                Spacer(minLength: 0)
                continueButton(remaining: remaining)
            }
        }
    }

    private func summary(remaining: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(count) selected")
                .font(.headline)
                .contentTransition(.numericText(value: Double(count)))
            Group {
                if remaining > 0 {
                    Text("Choose \(remaining) more")
                } else {
                    Text("Ready when you are")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .animation(reduceMotion ? nil : .snappy, value: count)
    }

    private func continueButton(remaining: Int) -> some View {
        Button(action: onContinue) {
            Text(continueTitle)
                .font(.headline)
                .padding(.horizontal, 8)
                .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .disabled(remaining > 0)
    }
}

/// One choice of a ``FloatingBubblePicker``.
nonisolated struct FloatingBubblePickerOption: Identifiable {
    /// The identity of the option, stored in the selection.
    let id: String
    /// The label inside the bubble, also read by VoiceOver.
    let title: LocalizedStringResource
    /// The symbol above the label, or `nil` for text alone. A checkmark replaces it while the option is chosen.
    var systemImage: String?
    /// The fill of the bubble while it is chosen, and its tint before. The label takes white or black from it.
    var color: Color = .accentColor
    /// The size of the bubble against the others, from 0.6 to 1.6. Give a long label a larger bubble.
    var scale: CGFloat = 1
}

// MARK: - Logic

nonisolated enum FloatingBubblePickerLogic {
    static let selectedGrowth: CGFloat = 1.3
    static let density: CGFloat = 0.5

    static func radius(base: CGFloat, scale: CGFloat, isSelected: Bool) -> CGFloat {
        base * min(max(scale, 0.6), 1.6) * (isSelected ? selectedGrowth : 1)
    }

    /// The factor that shrinks the circles until they cover no more than `density` of the field.
    static func fittingScale(for radii: [CGFloat], in size: CGSize) -> CGFloat {
        let area = radii.reduce(0) { $0 + .pi * $1 * $1 }
        guard size.width > 0, size.height > 0, area > 0 else { return 1 }
        return min(1, (size.width * size.height * density / area).squareRoot())
    }

    static let widestShare: CGFloat = 0.7

    /// The height a field of this width needs for these circles to cover `density` of it without shrinking.
    static func minimumHeight(for radii: [CGFloat], width: CGFloat) -> CGFloat {
        guard width > 0 else { return 0 }
        return radii.reduce(0) { $0 + .pi * $1 * $1 } / (width * density)
    }

    /// The factor that shrinks the circles until the largest is no wider than `widestShare` of the field.
    static func widthScale(for radii: [CGFloat], width: CGFloat) -> CGFloat {
        guard let largest = radii.max(), largest > 0, width > 0 else { return 1 }
        return min(1, width * widestShare / (2 * largest))
    }

    static func toggling(_ id: String, in selection: Set<String>) -> Set<String> {
        var result = selection
        if result.remove(id) == nil { result.insert(id) }
        return result
    }

    static func remaining(count: Int, minimum: Int) -> Int {
        max(0, minimum - count)
    }
}

/// Circles pulled to the center of a field, kept apart and inside it, and slowed by damping.
nonisolated struct FloatingBubblePickerSimulation {
    private(set) var positions: [CGPoint] = []
    private(set) var radii: [CGFloat] = []
    private var velocities: [CGVector] = []
    private var size: CGSize = .zero

    private let gap: CGFloat = 6
    private let attraction: CGFloat = 4
    private let damping: CGFloat = 3
    private let drift: CGFloat = 14
    private let growthRate: CGFloat = 9
    private let passes = 6

    /// Moves every circle `dt` seconds forward, easing each radius toward its target.
    ///
    /// `time` only phases the gentle drift. A new number of circles starts again
    /// from a spiral, and a new size scales the positions into it.
    mutating func step(by dt: Double, at time: Double, radii targets: [CGFloat], in size: CGSize, drifts: Bool) {
        guard size.width > 0, size.height > 0 else { return }
        resync(radii: targets, in: size)
        let dt = CGFloat(min(dt, 1.0 / 30.0))
        guard dt > 0 else { return }

        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let shortHalf = min(size.width, size.height) / 2
        let pullX = attraction * shortHalf / center.x
        let pullY = attraction * shortHalf / center.y
        let easing = min(1, growthRate * dt)
        let decay = exp(-damping * dt)
        var next = positions

        for index in positions.indices {
            radii[index] += (targets[index] - radii[index]) * easing
            var velocity = velocities[index]
            velocity.dx -= pullX * (positions[index].x - center.x) * dt
            velocity.dy -= pullY * (positions[index].y - center.y) * dt
            if drifts {
                let phase = Double(index) * 2.4
                velocity.dx += drift * cos(time * 0.7 + phase) * dt
                velocity.dy += drift * sin(time * 0.9 + phase * 1.7) * dt
            }
            velocity.dx *= decay
            velocity.dy *= decay
            next[index].x += velocity.dx * dt
            next[index].y += velocity.dy * dt
        }

        resolve(&next)
        for index in positions.indices {
            velocities[index] = CGVector(dx: (next[index].x - positions[index].x) / dt, dy: (next[index].y - positions[index].y) / dt)
        }
        positions = next
    }

    /// Arranges the circles at rest, with these radii, without drift.
    mutating func settle(radii targets: [CGFloat], in size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        resync(radii: targets, in: size)
        radii = targets
        for _ in 0..<240 {
            step(by: 1.0 / 60.0, at: 0, radii: targets, in: size, drifts: false)
        }
        velocities = Array(repeating: .zero, count: positions.count)
    }

    private mutating func resync(radii targets: [CGFloat], in size: CGSize) {
        if targets.count != positions.count {
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let spacing = (targets.max() ?? 0) * 0.9
            positions = targets.indices.map { index in
                let angle = Double(index) * 2.39996
                let distance = spacing * CGFloat(Double(index) + 0.5).squareRoot()
                return CGPoint(x: center.x + distance * cos(angle), y: center.y + distance * sin(angle))
            }
            velocities = Array(repeating: .zero, count: targets.count)
            radii = targets
        } else if self.size != size, self.size.width > 0, self.size.height > 0 {
            positions = positions.map {
                CGPoint(x: $0.x * size.width / self.size.width, y: $0.y * size.height / self.size.height)
            }
        }
        self.size = size
    }

    private func resolve(_ points: inout [CGPoint]) {
        for _ in 0..<passes {
            for i in points.indices {
                for j in points.indices where j > i {
                    var dx = points[j].x - points[i].x
                    var dy = points[j].y - points[i].y
                    var distance = (dx * dx + dy * dy).squareRoot()
                    let minimum = radii[i] + radii[j] + gap
                    guard distance < minimum else { continue }
                    if distance < 0.001 {
                        dx = cos(Double(i + j))
                        dy = sin(Double(i + j))
                        distance = 0
                    } else {
                        dx /= distance
                        dy /= distance
                    }
                    let overlap = minimum - distance
                    let share = radii[j] * radii[j] / (radii[i] * radii[i] + radii[j] * radii[j])
                    points[i].x -= dx * overlap * share
                    points[i].y -= dy * overlap * share
                    points[j].x += dx * overlap * (1 - share)
                    points[j].y += dy * overlap * (1 - share)
                }
            }
            for index in points.indices {
                points[index].x = clamp(points[index].x, radii[index], size.width - radii[index])
                points[index].y = clamp(points[index].y, radii[index], size.height - radii[index])
            }
        }
    }

    private func clamp(_ value: CGFloat, _ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
        lower > upper ? (lower + upper) / 2 : min(max(value, lower), upper)
    }
}

// MARK: - Field

private struct FloatingBubblePickerField: View {
    let options: [FloatingBubblePickerOption]
    @Binding var selection: Set<String>

    @State private var simulation = FloatingBubblePickerSimulation()
    @State private var size: CGSize = .zero
    @ScaledMetric(relativeTo: .subheadline) private var baseRadius: CGFloat = 46
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var widthBase: CGFloat {
        let widest = options.map {
            FloatingBubblePickerLogic.radius(base: baseRadius, scale: $0.scale, isSelected: true)
        }
        return baseRadius * FloatingBubblePickerLogic.widthScale(for: widest, width: size.width)
    }

    private var minimumHeight: CGFloat {
        let resting = options.map {
            FloatingBubblePickerLogic.radius(base: widthBase, scale: $0.scale, isSelected: reduceMotion)
        }
        return FloatingBubblePickerLogic.minimumHeight(for: resting, width: size.width)
    }

    private var fit: CGFloat {
        let radii = options.map {
            FloatingBubblePickerLogic.radius(base: widthBase, scale: $0.scale, isSelected: reduceMotion || selection.contains($0.id))
        }
        return FloatingBubblePickerLogic.fittingScale(for: radii, in: size)
    }

    private var targetRadii: [CGFloat] {
        let base = widthBase * fit
        return options.map {
            FloatingBubblePickerLogic.radius(base: base, scale: $0.scale, isSelected: selection.contains($0.id))
        }
    }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let radii = reduceMotion ? targetRadii : simulation.radii
            ZStack {
                ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                    if index < simulation.positions.count, index < radii.count {
                        bubble(option, radius: radii[index])
                            .position(simulation.positions[index])
                            .accessibilitySortPriority(Double(options.count - index))
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: minimumHeight, maxHeight: .infinity)
            .onChange(of: context.date) { old, new in
                guard !reduceMotion else { return }
                simulation.step(
                    by: new.timeIntervalSince(old),
                    at: new.timeIntervalSinceReferenceDate,
                    radii: targetRadii,
                    in: size,
                    drifts: true
                )
            }
        }
        .accessibilityElement(children: .contain)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { newSize in
            size = newSize
            arrange()
        }
        .onChange(of: reduceMotion) { arrange() }
        .onChange(of: options.map(\.id)) { arrange() }
        .onChange(of: baseRadius) { arrange() }
    }

    private func arrange() {
        let base = widthBase * fit
        let radii = options.map {
            FloatingBubblePickerLogic.radius(base: base, scale: $0.scale, isSelected: reduceMotion || selection.contains($0.id))
        }
        simulation.settle(radii: radii, in: size)
    }

    private func bubble(_ option: FloatingBubblePickerOption, radius: CGFloat) -> some View {
        let isSelected = selection.contains(option.id)
        let symbol = isSelected ? "checkmark" : option.systemImage
        let toggle = { selection = FloatingBubblePickerLogic.toggling(option.id, in: selection) }
        let contrasting = FloatingBubblePickerContrastingForeground(background: option.color)

        return Button(action: toggle) {
            VStack(spacing: 2) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: radius * 0.36, weight: .semibold))
                        .foregroundStyle(isSelected ? AnyShapeStyle(contrasting) : AnyShapeStyle(option.color))
                        .contentTransition(.symbolEffect(.replace))
                }
                Text(option.title)
                    .font(.system(size: radius * 0.3, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(contrasting) : AnyShapeStyle(.primary))
            .padding(radius * 0.18)
            .frame(width: radius * 2, height: radius * 2)
            .background {
                Circle()
                    .fill(isSelected ? AnyShapeStyle(option.color.gradient) : AnyShapeStyle(option.color.opacity(0.16)))
                    .overlay {
                        Circle().strokeBorder(option.color.opacity(isSelected ? 0 : 0.45), lineWidth: 1.5)
                    }
                    .shadow(color: option.color.opacity(isSelected ? 0.4 : 0), radius: 10, y: 4)
            }
            .padding(max(0, 22 - radius))
            .contentShape(.circle)
            .padding(-max(0, 22 - radius))
            .animation(reduceMotion ? nil : .snappy, value: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Button(action: toggle) { Text(option.title) }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }
}

/// White or black, whichever reads better on the color of a chosen bubble.
nonisolated struct FloatingBubblePickerContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct FloatingBubblePickerDemo: View {
    @State private var selection: Set<String> = []
    @State private var isSaved = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true

    private static let topics: [FloatingBubblePickerOption] = [
        .init(id: "travel", title: "Travel", systemImage: "airplane", color: .teal),
        .init(id: "music", title: "Music", systemImage: "music.note", color: .pink, scale: 1.1),
        .init(id: "cooking", title: "Cooking", systemImage: "fork.knife", color: .orange),
        .init(id: "photography", title: "Photography", systemImage: "camera.fill", color: .indigo, scale: 1.2),
        .init(id: "hiking", title: "Hiking", systemImage: "figure.hiking", color: .green, scale: 0.95),
        .init(id: "gaming", title: "Gaming", systemImage: "gamecontroller.fill", color: .purple),
        .init(id: "books", title: "Books", systemImage: "book.fill", color: .brown, scale: 0.9),
        .init(id: "film", title: "Film", systemImage: "film", color: .red, scale: 0.85),
        .init(id: "science", title: "Science", systemImage: "atom", color: .blue, scale: 1.05),
        .init(id: "art", title: "Art", systemImage: "paintpalette.fill", color: .mint, scale: 0.85),
        .init(id: "fitness", title: "Fitness", systemImage: "dumbbell.fill", color: .cyan, scale: 0.95),
        .init(id: "gardening", title: "Gardening", systemImage: "leaf.fill", color: .green, scale: 1.15),
        .init(id: "pets", title: "Pets", systemImage: "pawprint.fill", color: .yellow, scale: 0.85),
        .init(id: "fashion", title: "Fashion", systemImage: "tshirt.fill", color: .pink, scale: 1),
        .init(id: "tech", title: "Tech", systemImage: "cpu", color: .gray, scale: 0.9),
    ]

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content
                    .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background {
            LinearGradient(colors: [.indigo.opacity(0.12), .clear], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        }
        .onChange(of: selection) { isSaved = false }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            let picks = ["music", "science"]
            var next = 0
            while isAutoPlaying, !reduceMotion || next < picks.count {
                try? await Task.sleep(for: .seconds(1.2))
                guard !Task.isCancelled, isAutoPlaying else { return }
                selection = FloatingBubblePickerLogic.toggling(picks[next % picks.count], in: selection)
                next += 1
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text("What are you into?")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                Group {
                    if isSaved {
                        Text("Saved. Your feed now follows what you picked.")
                    } else {
                        Text("Pick at least three topics to tune your feed.")
                    }
                }
                .font(.body)
                .foregroundStyle(.secondary)
            }

            FloatingBubblePicker(options: Self.topics, selection: $selection, minimumSelection: 3) {
                isSaved = true
            }
        }
        .padding(20)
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
    FloatingBubblePickerDemo()
}
