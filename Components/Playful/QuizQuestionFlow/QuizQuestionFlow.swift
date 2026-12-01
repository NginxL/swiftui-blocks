// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A multiple-choice quiz that shows one question at a time and a score card at the end.
///
/// A progress bar with the number of the question sits above the question and its answers.
/// Choosing an answer locks them all, marks the right one in green and a wrong choice in red with
/// a small shake, and shows the explanation in a banner with a Continue button that slides to the
/// next question. After the last one a card shows the score in a ring, a line that depends on it
/// and a Restart button. VoiceOver announces whether the choice was right, with the explanation.
/// The answers scroll when the text is large, and the banner then follows them instead of
/// covering them. With Reduce Motion the questions crossfade and the wrong answer does not shake.
/// The progress bar, the ring and the buttons take the tint.
struct QuizQuestionFlow: View {
    /// The quiz: its questions, the one on screen and the score. Change it from outside to drive
    /// the quiz, or assign a new one to start another.
    @Binding var quiz: QuizQuestionFlowState

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var scrollPosition = ScrollPosition(edge: .top)

    private let cornerRadius: CGFloat = 16
    private let sectionSpacing: CGFloat = 20

    /// With large text a pinned banner would cover the answers, so it follows them instead.
    private var bannerScrolls: Bool { dynamicTypeSize.isAccessibilitySize }

    private var slide: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        )
    }

    var body: some View {
        ZStack {
            if let question = quiz.currentQuestion {
                VStack(spacing: sectionSpacing) {
                    header

                    ZStack {
                        ScrollView {
                            VStack(spacing: sectionSpacing) {
                                questionView(question)

                                if bannerScrolls, let isRight = quiz.isChoiceRight {
                                    banner(question, isRight: isRight)
                                        .transition(.opacity)
                                }
                            }
                            .padding(.bottom, 8)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .scrollPosition($scrollPosition)
                        .task(id: quiz.phase) {
                            guard bannerScrolls, quiz.isChoiceRight != nil else { return }
                            // The banner has no size until the next layout pass, so the bottom edge is still the old one.
                            try? await Task.sleep(for: .seconds(0.1))
                            guard !Task.isCancelled else { return }
                            withAnimation(reduceMotion ? nil : .smooth) { scrollPosition.scrollTo(edge: .bottom) }
                        }
                        .id(quiz.index)
                        .transition(slide)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 12) {
                    if !bannerScrolls, let isRight = quiz.isChoiceRight {
                        banner(question, isRight: isRight)
                            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .transition(.opacity)
            } else {
                QuizQuestionFlowResult(score: quiz.score, total: quiz.questions.count, rating: quiz.rating) {
                    quiz.restart()
                }
                .transition(reduceMotion ? .opacity : .scale(scale: 0.9).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : .smooth(duration: 0.45), value: quiz.index)
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : .snappy, value: quiz.phase)
        .sensoryFeedback(trigger: quiz.phase) { _, _ in
            quiz.isChoiceRight.map { $0 ? .success : .error }
        }
        .onChange(of: quiz.phase) {
            announce()
            if quiz.phase == .answering {
                scrollPosition.scrollTo(edge: .top)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Question \(quiz.index + 1) of \(quiz.questions.count)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                Label {
                    Text(quiz.score, format: .number)
                        .contentTransition(.numericText(value: Double(quiz.score)))
                } icon: {
                    Image(systemName: "star.fill")
                        .foregroundStyle(.tint)
                }
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Score"))
                .accessibilityValue(Text(quiz.score, format: .number))
            }

            ProgressView(value: quiz.progress)
                .accessibilityLabel(Text("Progress"))
        }
    }

    private func questionView(_ question: QuizQuestionFlowQuestion) -> some View {
        VStack(alignment: .leading, spacing: sectionSpacing) {
            Text(question.prompt)
                .font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 12) {
                ForEach(question.answers.indices, id: \.self) { index in
                    answerButton(question, index: index)
                }
            }
        }
    }

    private func answerButton(_ question: QuizQuestionFlowQuestion, index: Int) -> some View {
        let mark = mark(for: index, in: question)
        let shakes = mark == .wrong && !reduceMotion

        return Button {
            _ = quiz.choose(index)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: mark.symbol)
                    .font(.title3)
                    .foregroundStyle(mark.color)
                    .accessibilityHidden(true)

                Text(question.answers[index])
                    .font(.body.weight(.medium))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
            .contentShape(.rect(cornerRadius: cornerRadius))
        }
        .buttonStyle(QuizQuestionFlowAnswerStyle(mark: mark, cornerRadius: cornerRadius))
        .disabled(quiz.phase != .answering)
        .accessibilityValue(mark.accessibilityValue)
        .keyframeAnimator(initialValue: 0.0, trigger: quiz.phase) { content, offset in
            content.offset(x: shakes ? offset : 0)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-9, duration: 0.07)
                CubicKeyframe(8, duration: 0.08)
                CubicKeyframe(-5, duration: 0.08)
                CubicKeyframe(2, duration: 0.07)
                CubicKeyframe(0, duration: 0.06)
            }
        }
    }

    private func banner(_ question: QuizQuestionFlowQuestion, isRight: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text(isRight ? "Correct!" : "Not quite")
            } icon: {
                Image(systemName: isRight ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(isRight ? .green : .red)
            }
            .font(.headline)

            Text(question.explanation)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                quiz.proceed()
            } label: {
                Text(quiz.isLastQuestion ? "See results" : "Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((isRight ? Color.green : Color.red).opacity(0.12), in: .rect(cornerRadius: cornerRadius))
        .background(.regularMaterial, in: .rect(cornerRadius: cornerRadius))
    }

    private func mark(for index: Int, in question: QuizQuestionFlowQuestion) -> QuizQuestionFlowAnswerMark {
        guard case .revealed(let choice) = quiz.phase else { return .open }
        if index == question.correctAnswer { return .right }
        return index == choice ? .wrong : .dimmed
    }

    private func announce() {
        guard let question = quiz.currentQuestion, let isRight = quiz.isChoiceRight else { return }
        let explanation = String(localized: question.explanation)
        let message = if isRight {
            String(localized: "Correct. \(explanation)")
        } else {
            String(localized: "Wrong. The answer is \(String(localized: question.answers[question.correctAnswer])). \(explanation)")
        }
        AccessibilityNotification.Announcement(message).post()
    }
}

/// How an answer looks: open to choose, or revealed as right, wrong or neither.
private enum QuizQuestionFlowAnswerMark {
    case open, right, wrong, dimmed

    var symbol: String {
        switch self {
        case .open, .dimmed: "circle"
        case .right: "checkmark.circle.fill"
        case .wrong: "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .open, .dimmed: .secondary
        case .right: .green
        case .wrong: .red
        }
    }

    var accessibilityValue: Text {
        switch self {
        case .open, .dimmed: Text(verbatim: "")
        case .right: Text("Right answer")
        case .wrong: Text("Your answer, wrong")
        }
    }
}

private struct QuizQuestionFlowAnswerStyle: ButtonStyle {
    let mark: QuizQuestionFlowAnswerMark
    let cornerRadius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)

        configuration.label
            .background(fill(pressed: configuration.isPressed), in: shape)
            .overlay {
                shape.strokeBorder(mark.color, lineWidth: mark == .right || mark == .wrong ? 2 : 0)
            }
            .opacity(mark == .dimmed ? 0.5 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }

    private func fill(pressed: Bool) -> AnyShapeStyle {
        switch mark {
        case .right: AnyShapeStyle(.green.opacity(0.15))
        case .wrong: AnyShapeStyle(.red.opacity(0.15))
        case .open, .dimmed: pressed ? AnyShapeStyle(.fill.secondary) : AnyShapeStyle(.fill.tertiary)
        }
    }
}

private struct QuizQuestionFlowResult: View {
    let score: Int
    let total: Int
    let rating: QuizQuestionFlowRating
    let restart: () -> Void

    @State private var shownFraction = 0.0
    @ScaledMetric private var ringSize: CGFloat = 150
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let ringWidth: CGFloat = 14

    var body: some View {
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }
        }
        .onAppear {
            let fraction = total > 0 ? Double(score) / Double(total) : 0
            if reduceMotion {
                shownFraction = fraction
            } else {
                withAnimation(.smooth(duration: 1).delay(0.25)) { shownFraction = fraction }
            }
        }
    }

    private var card: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .stroke(.fill.tertiary, lineWidth: ringWidth)

                Circle()
                    .trim(from: 0, to: shownFraction)
                    .stroke(.tint, style: StrokeStyle(lineWidth: ringWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 2) {
                    Text(score, format: .number)
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("of \(total)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: ringSize, height: ringSize)
            .padding(ringWidth / 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Score"))
            .accessibilityValue(Text("\(score) of \(total)"))

            Text(rating.title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: restart) {
                Label("Restart", systemImage: "arrow.counterclockwise")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(.background.secondary, in: .rect(cornerRadius: 28))
        .frame(maxHeight: .infinity)
    }
}

/// One question of a ``QuizQuestionFlow``: its text, its answers and which one is right.
nonisolated struct QuizQuestionFlowQuestion: Equatable, Sendable {
    /// The question.
    let prompt: LocalizedStringResource
    /// The answers, in the order they are shown. Four fit best.
    let answers: [LocalizedStringResource]
    /// The position of the right answer in ``answers``.
    ///
    /// It must be a valid index of ``answers``, so a question has at least one answer.
    let correctAnswer: Int
    /// One line, shown once the question is answered, that says why the right answer is right.
    let explanation: LocalizedStringResource

    /// Creates a question.
    ///
    /// - Parameters:
    ///   - prompt: The question.
    ///   - answers: The answers, in the order they are shown.
    ///   - correctAnswer: The position of the right answer in `answers`, which must be a valid index
    ///     of it.
    ///   - explanation: Why the right answer is right, shown once the question is answered.
    init(_ prompt: LocalizedStringResource, answers: [LocalizedStringResource], correctAnswer: Int, explanation: LocalizedStringResource) {
        precondition(answers.indices.contains(correctAnswer), "correctAnswer must index answers")
        self.prompt = prompt
        self.answers = answers
        self.correctAnswer = correctAnswer
        self.explanation = explanation
    }
}

/// The state of a quiz and its rules, without any view.
nonisolated struct QuizQuestionFlowState: Equatable, Sendable {
    /// Where the quiz stands.
    enum Phase: Equatable, Sendable {
        /// The current question waits for an answer.
        case answering
        /// The current question was answered with the answer at `choice`, which can no longer change.
        case revealed(choice: Int)
        /// Every question is answered.
        case finished
    }

    /// The questions, in order.
    let questions: [QuizQuestionFlowQuestion]
    /// The position of the current question in ``questions``.
    private(set) var index = 0
    /// Where the quiz stands.
    private(set) var phase: Phase
    /// How many questions were answered right.
    private(set) var score = 0

    /// Creates a quiz that starts at its first question. A quiz with no questions starts finished.
    init(questions: [QuizQuestionFlowQuestion]) {
        self.questions = questions
        phase = questions.isEmpty ? .finished : .answering
    }

    /// The question on screen, or `nil` once the quiz is finished.
    var currentQuestion: QuizQuestionFlowQuestion? {
        phase == .finished ? nil : questions[index]
    }

    /// Whether the current question is the last one.
    var isLastQuestion: Bool { index == questions.count - 1 }

    /// Whether the revealed choice is right, or `nil` while answering and once finished.
    var isChoiceRight: Bool? {
        guard case .revealed(let choice) = phase else { return nil }
        return choice == questions[index].correctAnswer
    }

    /// How much of the quiz is answered, from 0 to 1.
    var progress: Double {
        guard !questions.isEmpty else { return 1 }
        return switch phase {
        case .answering: Double(index) / Double(questions.count)
        case .revealed: Double(index + 1) / Double(questions.count)
        case .finished: 1
        }
    }

    /// What the score is worth.
    var rating: QuizQuestionFlowRating {
        QuizQuestionFlowRating(score: score, total: questions.count)
    }

    /// Answers the current question and returns whether the answer is right, or `nil` when it is
    /// ignored: the question is already answered, the quiz is finished or there is no such answer.
    mutating func choose(_ answer: Int) -> Bool? {
        guard phase == .answering, questions[index].answers.indices.contains(answer) else { return nil }
        phase = .revealed(choice: answer)
        let isRight = answer == questions[index].correctAnswer
        if isRight { score += 1 }
        return isRight
    }

    /// Moves past an answered question to the next one, or finishes after the last.
    mutating func proceed() {
        guard case .revealed = phase else { return }
        if isLastQuestion {
            phase = .finished
        } else {
            index += 1
            phase = .answering
        }
    }

    /// Starts again from the first question, with no score.
    mutating func restart() {
        self = Self(questions: questions)
    }
}

/// What a score is worth, for the line of the score card.
nonisolated enum QuizQuestionFlowRating: Equatable, Sendable {
    /// Every answer right.
    case perfect
    /// At least 70 percent right.
    case great
    /// At least 40 percent right.
    case good
    /// Less than that.
    case tryAgain

    /// Rates a score out of a total. A quiz with no questions rates as ``tryAgain``.
    init(score: Int, total: Int) {
        let fraction = total > 0 ? Double(score) / Double(total) : 0
        self = switch fraction {
        case 1...: .perfect
        case 0.7...: .great
        case 0.4...: .good
        default: .tryAgain
        }
    }

    /// The line the score card shows.
    var title: LocalizedStringResource {
        switch self {
        case .perfect: "A perfect score!"
        case .great: "Great job, nearly all right."
        case .good: "Not bad. Keep going."
        case .tryAgain: "Give it another try."
        }
    }
}

// MARK: - Demo

struct QuizQuestionFlowDemo: View {
    private static let questions = [
        QuizQuestionFlowQuestion(
            "Which tree keeps its needles all winter?",
            answers: ["Oak", "Maple", "Pine", "Birch"],
            correctAnswer: 2,
            explanation: "Pines are evergreens: they shed old needles a few at a time, never all at once."
        ),
        QuizQuestionFlowQuestion(
            "How do honeybees tell each other where the flowers are?",
            answers: ["By humming", "With a dance", "By changing color", "They don't"],
            correctAnswer: 1,
            explanation: "The waggle dance points the way to the flowers and says how far to fly."
        ),
        QuizQuestionFlowQuestion(
            "What makes leaves green?",
            answers: ["Chlorophyll", "Iron", "Rainwater", "Sand"],
            correctAnswer: 0,
            explanation: "Chlorophyll absorbs red and blue light and reflects the green."
        ),
        QuizQuestionFlowQuestion(
            "Which animal is the fastest on land?",
            answers: ["Lion", "Horse", "Cheetah", "Ostrich"],
            correctAnswer: 2,
            explanation: "A cheetah sprints at about 100 km/h, but only for a few seconds."
        ),
        QuizQuestionFlowQuestion(
            "How many legs does a spider have?",
            answers: ["Six", "Eight", "Ten", "Twelve"],
            correctAnswer: 1,
            explanation: "Spiders are arachnids, with eight legs. Insects have six."
        ),
    ]
    private static let autoPlayChoices = [2, 0, 0, 3, 1]

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var quiz = QuizQuestionFlowState(questions: questions)

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Label("Nature Quiz", systemImage: "leaf.fill")
                .font(.largeTitle.bold())
                .labelStyle(QuizQuestionFlowDemoTitleStyle())

            QuizQuestionFlow(quiz: $quiz)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            LinearGradient(colors: [.green.opacity(0.12), .clear], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        }
        .tint(.indigo)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(0.9))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if quiz.phase == .finished {
                    try? await Task.sleep(for: .seconds(1.6))
                    guard !Task.isCancelled, isAutoPlaying else { return }
                    quiz.restart()
                    continue
                }
                _ = quiz.choose(Self.autoPlayChoices[quiz.index % Self.autoPlayChoices.count])
                try? await Task.sleep(for: .seconds(1.8))
                guard !Task.isCancelled, isAutoPlaying else { return }
                quiz.proceed()
            }
        }
    }
}

private struct QuizQuestionFlowDemoTitleStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.icon
                .foregroundStyle(.green)
            configuration.title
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
    QuizQuestionFlowDemo()
}
