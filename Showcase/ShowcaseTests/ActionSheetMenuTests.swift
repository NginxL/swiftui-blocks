// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct ActionSheetMenuTests {
    @Test func anUpwardDragNeverDismisses() {
        #expect(!ActionSheetMenuLogic.shouldDismiss(translation: -200, velocity: 3000))
        #expect(!ActionSheetMenuLogic.shouldDismiss(translation: 0, velocity: 3000))
    }

    @Test func aLongSlowDragDismisses() {
        #expect(ActionSheetMenuLogic.shouldDismiss(translation: 180, velocity: 0))
    }

    @Test func aDragDismissesFromExactlyItsDistance() {
        #expect(ActionSheetMenuLogic.shouldDismiss(translation: 120, velocity: 0, distance: 120))
        #expect(!ActionSheetMenuLogic.shouldDismiss(translation: 119, velocity: 0, distance: 120))
    }

    @Test func aShortFastFlickDismisses() {
        #expect(ActionSheetMenuLogic.shouldDismiss(translation: 20, velocity: 1200))
        #expect(!ActionSheetMenuLogic.shouldDismiss(translation: 20, velocity: 400))
    }

    @Test func flickingBackUpKeepsTheSheet() {
        #expect(!ActionSheetMenuLogic.shouldDismiss(translation: 200, velocity: -1200))
        #expect(ActionSheetMenuLogic.shouldDismiss(translation: 200, velocity: -300))
    }

    @Test func aDownwardDragFollowsTheFinger() {
        #expect(ActionSheetMenuLogic.offset(for: 0) == CGFloat(0))
        #expect(ActionSheetMenuLogic.offset(for: 75) == CGFloat(75))
    }

    @Test func anUpwardDragResistsAndStaysWithinItsLimit() {
        let small = ActionSheetMenuLogic.offset(for: -20, limit: 40)
        let large = ActionSheetMenuLogic.offset(for: -400, limit: 40)
        let huge = ActionSheetMenuLogic.offset(for: -40_000, limit: 40)

        #expect(small < 0 && small > -20)
        #expect(large < small)
        #expect(huge < large && huge > -40)
    }
}
