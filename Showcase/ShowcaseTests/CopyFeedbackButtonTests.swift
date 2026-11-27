// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct CopyFeedbackButtonTests {
    @Test func aCopyShowsTheConfirmation() {
        var feedback = CopyFeedbackButtonFeedback()

        feedback.copy()

        #expect(feedback.isConfirming)
    }

    @Test func theConfirmationEndsWhenTheLatestCopyExpires() {
        var feedback = CopyFeedbackButtonFeedback()
        feedback.copy()

        feedback.expire(feedback.copies)

        #expect(!feedback.isConfirming)
    }

    @Test func anEarlierCopyExpiringKeepsTheLaterConfirmation() {
        var feedback = CopyFeedbackButtonFeedback()
        feedback.copy()
        let first = feedback.copies
        feedback.copy()

        feedback.expire(first)

        #expect(feedback.isConfirming)
    }

    @Test func copyingAgainAfterTheConfirmationShowsItAgain() {
        var feedback = CopyFeedbackButtonFeedback()
        feedback.copy()
        feedback.expire(feedback.copies)

        feedback.copy()

        #expect(feedback.isConfirming)
        #expect(feedback.copies == 2)
    }
}
