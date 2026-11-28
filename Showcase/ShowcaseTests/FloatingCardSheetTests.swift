// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct FloatingCardSheetTests {
    @Test func anUpwardDragNeverDismisses() {
        #expect(!FloatingCardSheetLogic.shouldDismiss(translation: -200, predictedEnd: 900, cardHeight: 400))
        #expect(!FloatingCardSheetLogic.shouldDismiss(translation: 0, predictedEnd: 900, cardHeight: 400))
    }

    @Test func aLongSlowDragDismisses() {
        #expect(FloatingCardSheetLogic.shouldDismiss(translation: 180, predictedEnd: 185, cardHeight: 400))
    }

    @Test func aShortSlowDragKeepsTheCard() {
        #expect(!FloatingCardSheetLogic.shouldDismiss(translation: 60, predictedEnd: 64, cardHeight: 400))
    }

    @Test func aShortFastFlickDismisses() {
        #expect(FloatingCardSheetLogic.shouldDismiss(translation: 24, predictedEnd: 320, cardHeight: 400))
    }

    @Test func flickingBackUpKeepsTheCard() {
        #expect(!FloatingCardSheetLogic.shouldDismiss(translation: 200, predictedEnd: -80, cardHeight: 400))
    }

    @Test func theDistanceGrowsWithTheHeightOfTheCard() {
        #expect(FloatingCardSheetLogic.shouldDismiss(translation: 150, predictedEnd: 150, cardHeight: 400))
        #expect(!FloatingCardSheetLogic.shouldDismiss(translation: 150, predictedEnd: 150, cardHeight: 600))
    }

    @Test func aTinyCardStillNeedsTheMinimumDistance() {
        #expect(!FloatingCardSheetLogic.shouldDismiss(translation: 40, predictedEnd: 40, cardHeight: 60, minimum: 80))
        #expect(FloatingCardSheetLogic.shouldDismiss(translation: 80, predictedEnd: 80, cardHeight: 60, minimum: 80))
    }

    @Test func aDownwardDragFollowsTheFinger() {
        #expect(FloatingCardSheetLogic.offset(for: 0) == CGFloat(0))
        #expect(FloatingCardSheetLogic.offset(for: 90) == CGFloat(90))
    }

    @Test func anUpwardDragResistsAndStaysWithinItsLimit() {
        let small = FloatingCardSheetLogic.offset(for: -20, limit: 30)
        let large = FloatingCardSheetLogic.offset(for: -400, limit: 30)
        let huge = FloatingCardSheetLogic.offset(for: -40_000, limit: 30)

        #expect(small < 0 && small > -20)
        #expect(large < small)
        #expect(huge < large && huge > -30)
    }
}
