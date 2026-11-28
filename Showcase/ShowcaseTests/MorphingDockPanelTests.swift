// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct MorphingDockPanelTests {
    @Test func tappingThePillExpandsIt() {
        #expect(MorphingDockPanelPhase.collapsed.after(.open) == .expanded)
    }

    @Test func sendingFromThePanelConfirms() {
        #expect(MorphingDockPanelPhase.expanded.after(.send) == .confirming)
    }

    @Test func dismissingThePanelCollapsesWithoutConfirming() {
        #expect(MorphingDockPanelPhase.expanded.after(.dismiss) == .collapsed)
    }

    @Test func theConfirmationEndsCollapsed() {
        #expect(MorphingDockPanelPhase.confirming.after(.confirmationEnded) == .collapsed)
    }

    @Test func tappingThePillWhileConfirmingOpensItAgain() {
        #expect(MorphingDockPanelPhase.confirming.after(.open) == .expanded)
    }

    @Test func aLateConfirmationEndLeavesAReopenedPanelOpen() {
        let reopened = MorphingDockPanelPhase.confirming.after(.open)

        #expect(reopened.after(.confirmationEnded) == .expanded)
    }

    @Test(arguments: [MorphingDockPanelEvent.send, .dismiss, .confirmationEnded])
    func onlyOpeningChangesACollapsedPill(event: MorphingDockPanelEvent) {
        #expect(MorphingDockPanelPhase.collapsed.after(event) == .collapsed)
    }

    @Test func onlyThePanelIsExpanded() {
        #expect(MorphingDockPanelPhase.expanded.isExpanded)
        #expect(!MorphingDockPanelPhase.collapsed.isExpanded)
        #expect(!MorphingDockPanelPhase.confirming.isExpanded)
    }

    @Test func aShortPullDownDoesNotDismiss() {
        #expect(!MorphingDockPanelLogic.dismisses(translation: 40, predictedTranslation: 60))
    }

    @Test func aLongPullDownDismisses() {
        #expect(MorphingDockPanelLogic.dismisses(translation: 120, predictedTranslation: 130))
    }

    @Test func aQuickFlickDownDismisses() {
        #expect(MorphingDockPanelLogic.dismisses(translation: 30, predictedTranslation: 260))
    }

    @Test func aPullUpNeverDismisses() {
        #expect(!MorphingDockPanelLogic.dismisses(translation: -200, predictedTranslation: -400))
    }

    @Test func thePanelFollowsAPullDown() {
        #expect(MorphingDockPanelLogic.offset(for: 50) == CGFloat(50))
    }

    @Test func thePanelResistsAPullUp() {
        let offset = MorphingDockPanelLogic.offset(for: -120)

        #expect(offset < 0)
        #expect(offset > -30)
    }
}
