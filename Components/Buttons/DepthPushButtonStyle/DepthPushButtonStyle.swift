// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A button style with physical depth: the face sits on a darker edge of its
/// own color and travels down onto it while pressed, like a key.
///
/// The button keeps its size while pressed, so the layout around it does not
/// move. Disabled, it sits flat and dimmed. With Reduce Motion on, a press
/// darkens the face instead of moving it.
struct DepthPushButtonStyle: ButtonStyle {
    /// The color of the face. The edge is a darker shade of it, and the label takes white or black from it.
    ///
    /// Leave it `nil` to draw with the tint, as `.tint(_:)` sets it. A style
    /// cannot read the tint as a color, so the label on it is always white:
    /// pass a light color here to get a black label.
    var color: Color?
    /// How far the face stands above the edge, and travels when pressed, in points.
    var depth: CGFloat = 6
    /// The radius of the corners, in points. Half the height or more draws a capsule, or a circle on a square label.
    var cornerRadius: CGFloat = 16
    /// Holds the face down as if pressed, for a key that stays down while its option is chosen.
    var isHeldDown = false

    func makeBody(configuration: Configuration) -> some View {
        DepthPushButtonStyleBody(
            configuration: configuration,
            color: color,
            depth: depth,
            cornerRadius: cornerRadius,
            isHeldDown: isHeldDown
        )
    }
}

extension ButtonStyle where Self == DepthPushButtonStyle {
    static var depthPush: DepthPushButtonStyle { DepthPushButtonStyle() }
}

nonisolated enum DepthPushButtonStyleLogic {
    /// The fraction of each channel the edge keeps from the face.
    static let edgeShade: Float = 0.7

    /// The color of the edge under a face of `color`: the same hue, darker, with the same opacity.
    static func edge(of color: Color.Resolved) -> Color.Resolved {
        Color.Resolved(
            colorSpace: .sRGB,
            red: color.red * edgeShade,
            green: color.green * edgeShade,
            blue: color.blue * edgeShade,
            opacity: color.opacity
        )
    }

    /// How far the face moves down from its resting place, in points.
    static func travel(depth: CGFloat, isDown: Bool, isEnabled: Bool, reduceMotion: Bool) -> CGFloat {
        let depth = max(0, depth)
        if !isEnabled { return depth }
        return isDown && !reduceMotion ? depth : 0
    }
}

private struct DepthPushButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    let color: Color?
    let depth: CGFloat
    let cornerRadius: CGFloat
    let isHeldDown: Bool

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let isDown = configuration.isPressed || isHeldDown
        let edge = max(0, depth)
        let travel = DepthPushButtonStyleLogic.travel(depth: depth, isDown: isDown, isEnabled: isEnabled, reduceMotion: reduceMotion)

        configuration.label
            .font(.headline)
            .foregroundStyle(labelStyle)
            .padding(16)
            .background(faceStyle, in: shape)
            .brightness(reduceMotion && isDown && isEnabled ? -0.12 : 0)
            .offset(y: travel)
            .padding(.bottom, edge)
            .background {
                edgeShape(shape)
                    .padding(.top, edge)
                    .shadow(color: .black.opacity(isEnabled ? 0.18 : 0), radius: 3, y: 2)
            }
            .compositingGroup()
            .opacity(isEnabled ? 1 : 0.45)
            .contentShape(shape)
            .animation(animation(isDown: isDown), value: isDown)
            .animation(reduceMotion ? nil : .snappy, value: isEnabled)
    }

    private var faceStyle: AnyShapeStyle {
        color.map { AnyShapeStyle($0.gradient) } ?? AnyShapeStyle(.tint)
    }

    private var labelStyle: AnyShapeStyle {
        color.map { AnyShapeStyle(DepthPushButtonStyleContrastingForeground(background: $0)) } ?? AnyShapeStyle(.white)
    }

    @ViewBuilder
    private func edgeShape(_ shape: RoundedRectangle) -> some View {
        if let color {
            shape.fill(DepthPushButtonStyleEdge(face: color))
        } else {
            shape.fill(.tint)
                .overlay(shape.fill(.black.opacity(Double(1 - DepthPushButtonStyleLogic.edgeShade))))
        }
    }

    private func animation(isDown: Bool) -> Animation {
        if reduceMotion { return .easeOut(duration: 0.15) }
        return isDown ? .easeOut(duration: 0.07) : .spring(duration: 0.4, bounce: 0.55)
    }
}

/// The darker shade of `face` the edge of the button is drawn with.
nonisolated struct DepthPushButtonStyleEdge: ShapeStyle {
    let face: Color

    func resolve(in environment: EnvironmentValues) -> Color.Resolved {
        DepthPushButtonStyleLogic.edge(of: face.resolve(in: environment))
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct DepthPushButtonStyleContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

private struct DepthPushButtonStyleQuestion {
    let prompt: LocalizedStringResource
    let hint: LocalizedStringResource
    let answers: [LocalizedStringResource]
    let correct: Int
}

private enum DepthPushButtonStyleDemoKey: Equatable {
    case answer(Int), hint, next
}

struct DepthPushButtonStyleDemo: View {
    private let questions = [
        DepthPushButtonStyleQuestion(
            prompt: "Which planet is known as the Red Planet?",
            hint: "It is named after the Roman god of war.",
            answers: ["Mars", "Venus", "Jupiter", "Saturn"],
            correct: 0
        ),
        DepthPushButtonStyleQuestion(
            prompt: "How many legs does a spider have?",
            hint: "Twice as many as a cat.",
            answers: ["Six", "Eight", "Ten", "Twelve"],
            correct: 1
        ),
        DepthPushButtonStyleQuestion(
            prompt: "What do bees make?",
            hint: "It goes well on toast.",
            answers: ["Butter", "Silk", "Honey", "Jam"],
            correct: 2
        ),
    ]
    private let answerColors: [Color] = [.red, .blue, .yellow, .green]

    @State private var index = 0
    @State private var picked: Int?
    @State private var showsHint = false
    @State private var score = 0
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var autoPressed: DepthPushButtonStyleDemoKey?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var question: DepthPushButtonStyleQuestion { questions[index] }

    var body: some View {
        ScrollView {
            content
                .frame(maxWidth: .infinity, minHeight: 760)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(
            LinearGradient(colors: [.indigo.opacity(0.18), .orange.opacity(0.12)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
        .tint(.orange)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .onChange(of: isAutoPlaying) { autoPressed = nil }
        .task { await autoPlay() }
    }

    private var content: some View {
        VStack(spacing: 24) {
            header
            questionCard
            answerGrid
                .id(index)
            HStack(spacing: 16) {
                Button {
                    showsHint = true
                } label: {
                    Image(systemName: "lightbulb.fill")
                        .font(.title2)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(DepthPushButtonStyle(color: .purple, cornerRadius: 100, isHeldDown: autoPressed == .hint))
                .accessibilityLabel("Hint")

                Button {
                    next()
                } label: {
                    Label("Next", systemImage: "arrow.forward")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(DepthPushButtonStyle(depth: 8, isHeldDown: autoPressed == .next))
                .disabled(picked != question.correct)
            }
        }
        .padding(24)
    }

    private var header: some View {
        HStack {
            Text("Question \(index + 1) of \(questions.count)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Label("\(score)", systemImage: "star.fill")
                .font(.headline)
                .foregroundStyle(.orange)
                .contentTransition(.numericText())
                .accessibilityLabel("Score \(score)")
        }
    }

    private var questionCard: some View {
        VStack(spacing: 12) {
            Text(question.prompt)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Group {
                if picked == question.correct {
                    Text("Correct!")
                        .foregroundStyle(.green)
                } else if showsHint {
                    Text(question.hint)
                        .foregroundStyle(.secondary)
                } else if picked != nil {
                    Text("Not quite, try again.")
                        .foregroundStyle(.red)
                } else {
                    Text("Pick an answer.")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.subheadline.weight(.medium))
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 24, style: .continuous))
    }

    private var answerGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2)

        return LazyVGrid(columns: columns, spacing: 14) {
            ForEach(question.answers.indices, id: \.self) { answer in
                Button {
                    pick(answer)
                } label: {
                    Text(question.answers[answer])
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(DepthPushButtonStyle(color: answerColors[answer], isHeldDown: picked == answer))
                .accessibilityAddTraits(picked == answer ? .isSelected : [])
            }
        }
    }

    private func pick(_ answer: Int) {
        guard picked != question.correct else { return }
        picked = answer
        showsHint = false
        if answer == question.correct {
            withAnimation { score += 10 }
        }
    }

    private func next() {
        index = (index + 1) % questions.count
        picked = nil
        showsHint = false
    }

    private func autoPlay() async {
        var step = 0
        try? await Task.sleep(for: .seconds(0.4))
        while isAutoPlaying {
            let wrong = (question.correct + 1) % question.answers.count
            let key: DepthPushButtonStyleDemoKey = switch step % 4 {
            case 0: .hint
            case 1: .answer(wrong)
            case 2: .answer(question.correct)
            default: .next
            }
            switch key {
            case .answer(let answer):
                pick(answer)
            case .hint, .next:
                autoPressed = key
                try? await Task.sleep(for: .seconds(0.2))
                guard !Task.isCancelled, isAutoPlaying else { return }
                autoPressed = nil
                if key == .hint { showsHint = true } else { next() }
            }
            step += 1
            try? await Task.sleep(for: .seconds(0.75))
            guard !Task.isCancelled, isAutoPlaying else { return }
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
    DepthPushButtonStyleDemo()
}
