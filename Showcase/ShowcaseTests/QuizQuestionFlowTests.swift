// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct QuizQuestionFlowTests {
    private static let questions: [QuizQuestionFlowQuestion] = [
        QuizQuestionFlowQuestion("First?", answers: ["A", "B", "C", "D"], correctAnswer: 2, explanation: "C."),
        QuizQuestionFlowQuestion("Second?", answers: ["A", "B", "C", "D"], correctAnswer: 0, explanation: "A."),
        QuizQuestionFlowQuestion("Third?", answers: ["A", "B", "C", "D"], correctAnswer: 3, explanation: "D."),
    ]

    @Test func startsAnsweringTheFirstQuestion() {
        let quiz = QuizQuestionFlowState(questions: Self.questions)

        #expect(quiz.phase == .answering)
        #expect(quiz.index == 0)
        #expect(quiz.score == 0)
        #expect(quiz.progress == 0)
        #expect(quiz.currentQuestion == Self.questions[0])
    }

    @Test func aRightChoiceRevealsAndScores() {
        var quiz = QuizQuestionFlowState(questions: Self.questions)

        #expect(quiz.choose(2) == true)
        #expect(quiz.phase == .revealed(choice: 2))
        #expect(quiz.score == 1)
        #expect(quiz.progress == 1.0 / 3)
    }

    @Test func aWrongChoiceRevealsWithoutScoring() {
        var quiz = QuizQuestionFlowState(questions: Self.questions)

        #expect(quiz.choose(1) == false)
        #expect(quiz.phase == .revealed(choice: 1))
        #expect(quiz.score == 0)
    }

    @Test func aRevealedAnswerCannotChange() {
        var quiz = QuizQuestionFlowState(questions: Self.questions)
        _ = quiz.choose(1)

        #expect(quiz.choose(2) == nil)
        #expect(quiz.phase == .revealed(choice: 1))
        #expect(quiz.score == 0)
    }

    @Test func ignoresAChoiceOutOfRange() {
        var quiz = QuizQuestionFlowState(questions: Self.questions)

        #expect(quiz.choose(4) == nil)
        #expect(quiz.choose(-1) == nil)
        #expect(quiz.phase == .answering)
    }

    @Test func continuingWhileAnsweringDoesNothing() {
        var quiz = QuizQuestionFlowState(questions: Self.questions)

        quiz.proceed()

        #expect(quiz.phase == .answering)
        #expect(quiz.index == 0)
    }

    @Test func continuingMovesToTheNextQuestion() {
        var quiz = QuizQuestionFlowState(questions: Self.questions)
        _ = quiz.choose(2)

        quiz.proceed()

        #expect(quiz.phase == .answering)
        #expect(quiz.index == 1)
        #expect(quiz.currentQuestion == Self.questions[1])
    }

    @Test func continuingAfterTheLastQuestionFinishes() {
        var quiz = QuizQuestionFlowState(questions: Self.questions)
        for question in Self.questions {
            _ = quiz.choose(question.correctAnswer)
            quiz.proceed()
        }

        #expect(quiz.phase == .finished)
        #expect(quiz.score == 3)
        #expect(quiz.progress == 1)
        #expect(quiz.currentQuestion == nil)
        #expect(quiz.choose(0) == nil)
        #expect(quiz.score == 3)
    }

    @Test func restartingClearsTheScore() {
        var quiz = QuizQuestionFlowState(questions: Self.questions)
        _ = quiz.choose(2)
        quiz.proceed()
        _ = quiz.choose(0)

        quiz.restart()

        #expect(quiz == QuizQuestionFlowState(questions: Self.questions))
    }

    @Test func anEmptyQuizIsFinishedWithNoProgressToDivide() {
        var quiz = QuizQuestionFlowState(questions: [])

        #expect(quiz.phase == .finished)
        #expect(quiz.progress == 1)
        #expect(quiz.rating == .tryAgain)
        #expect(quiz.choose(0) == nil)
    }

    @Test(arguments: [
        (5, 5, QuizQuestionFlowRating.perfect),
        (4, 5, .great),
        (7, 10, .great),
        (2, 5, .good),
        (1, 5, .tryAgain),
        (0, 5, .tryAgain),
    ])
    func ratesTheScore(score: Int, total: Int, rating: QuizQuestionFlowRating) {
        #expect(QuizQuestionFlowRating(score: score, total: total) == rating)
    }
}
