// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct PromptComposerBarTests {
    @Test func trimsSpacesAndNewLinesAroundThePrompt() {
        #expect(PromptComposerBarLogic.trimmed("  plan a trip \n\n") == "plan a trip")
    }

    @Test func cannotSendABlankPromptWithoutAttachments() {
        #expect(!PromptComposerBarLogic.canSend(text: "", attachmentCount: 0, isStreaming: false))
        #expect(!PromptComposerBarLogic.canSend(text: " \n ", attachmentCount: 0, isStreaming: false))
    }

    @Test func canSendTextOrAttachmentsAlone() {
        #expect(PromptComposerBarLogic.canSend(text: "hello", attachmentCount: 0, isStreaming: false))
        #expect(PromptComposerBarLogic.canSend(text: "  ", attachmentCount: 1, isStreaming: false))
    }

    @Test func cannotSendWhileAnAnswerIsStreaming() {
        #expect(!PromptComposerBarLogic.canSend(text: "hello", attachmentCount: 2, isStreaming: true))
    }

    @Test func emptyComposerShowsTheMicrophoneWhenDictationIsAvailable() {
        let action = PromptComposerBarLogic.action(text: " ", attachmentCount: 0, isStreaming: false, canDictate: true)

        #expect(action == .dictate)
    }

    @Test func emptyComposerShowsADisabledSendWithoutDictation() {
        let action = PromptComposerBarLogic.action(text: "", attachmentCount: 0, isStreaming: false, canDictate: false)

        #expect(action == .send)
        #expect(!PromptComposerBarLogic.canSend(text: "", attachmentCount: 0, isStreaming: false))
    }

    @Test func textOrAnAttachmentTurnsTheButtonIntoSend() {
        #expect(PromptComposerBarLogic.action(text: "hi", attachmentCount: 0, isStreaming: false, canDictate: true) == .send)
        #expect(PromptComposerBarLogic.action(text: "", attachmentCount: 1, isStreaming: false, canDictate: true) == .send)
    }

    @Test func streamingShowsStopWhateverTheDraft() {
        #expect(PromptComposerBarLogic.action(text: "", attachmentCount: 0, isStreaming: true, canDictate: true) == .stop)
        #expect(PromptComposerBarLogic.action(text: "hi", attachmentCount: 3, isStreaming: true, canDictate: false) == .stop)
    }
}
