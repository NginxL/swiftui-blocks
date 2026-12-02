// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct LiquidSwipePagerTests {
    private let size = CGSize(width: 400, height: 800)

    private func wave(progress: CGFloat, touchY: CGFloat = 400) -> LiquidSwipePagerWaveGeometry {
        LiquidSwipePagerLogic.wave(progress: progress, touchY: touchY, size: size, restReach: 30, restSpread: 90)
    }

    // MARK: - Drag

    @Test func aDragTowardTheLeadingEdgeOpensTheWave() {
        #expect(LiquidSwipePagerLogic.progress(translation: -100, width: 400) == 0.25)
    }

    @Test func aDragTowardTheTrailingEdgeLeavesTheWaveClosed() {
        #expect(LiquidSwipePagerLogic.progress(translation: 120, width: 400) == 0)
    }

    @Test func aDragPastTheWidthIsClampedToFullProgress() {
        #expect(LiquidSwipePagerLogic.progress(translation: -900, width: 400) == 1)
    }

    @Test func aZeroWidthGivesNoProgress() {
        #expect(LiquidSwipePagerLogic.progress(translation: -100, width: 0) == 0)
    }

    // MARK: - Threshold

    @Test func aLongDragCommits() {
        #expect(LiquidSwipePagerLogic.shouldCommit(progress: 0.5, predictedProgress: 0.5))
    }

    @Test func aShortSlowDragSettlesBack() {
        #expect(!LiquidSwipePagerLogic.shouldCommit(progress: 0.2, predictedProgress: 0.3))
    }

    @Test func aShortFlickCommits() {
        #expect(LiquidSwipePagerLogic.shouldCommit(progress: 0.2, predictedProgress: 0.9))
    }

    // MARK: - Wave

    @Test func atRestTheWaveIsTheBulge() {
        let rest = wave(progress: 0)

        #expect(rest.body == 0)
        #expect(rest.reach == 30)
        #expect(rest.spread == 90)
    }

    @Test func theWaveWidensAndReachesFurtherWithProgress() {
        let early = wave(progress: 0.2)
        let late = wave(progress: 0.6)

        #expect(late.spread > early.spread)
        #expect(late.body + late.reach > early.body + early.reach)
    }

    @Test func theTipFollowsTheFingerAcrossThePage() {
        let half = wave(progress: 0.5)

        #expect(half.body + half.reach == 230)
    }

    @Test func theCenterFollowsTheTouch() {
        #expect(wave(progress: 0.3, touchY: 520).center == 520)
    }

    @Test(arguments: [CGFloat(-200), CGFloat(20)])
    func aTouchNearTheTopKeepsTheBulgeOnScreen(touchY: CGFloat) {
        #expect(wave(progress: 0, touchY: touchY).center == 90)
    }

    @Test func aTouchNearTheBottomKeepsTheBulgeOnScreen() {
        #expect(wave(progress: 0, touchY: 1200).center == 710)
    }

    @Test func aPagerShorterThanTheBulgeCentersIt() {
        let short = LiquidSwipePagerLogic.wave(progress: 0, touchY: 10, size: CGSize(width: 400, height: 100), restReach: 30, restSpread: 90)

        #expect(short.center == 50)
    }

    @Test(arguments: [CGFloat(1), CGFloat(1.15)])
    func fullProgressCoversThePage(progress: CGFloat) {
        #expect(wave(progress: progress).body >= size.width)
    }

    @Test func aBounceBelowRestNeverTurnsTheBulgeInward() {
        #expect(wave(progress: -0.3).reach >= 0)
        #expect(wave(progress: -0.3).body == 0)
    }

    // MARK: - Index

    @Test func theNextIndexFloods() {
        #expect(LiquidSwipePagerLogic.move(from: 1, to: 2, count: 4, reduceMotion: false) == .flood)
    }

    @Test func goingBackCrossfades() {
        #expect(LiquidSwipePagerLogic.move(from: 2, to: 1, count: 4, reduceMotion: false) == .crossfade)
    }

    @Test func jumpingAheadCrossfades() {
        #expect(LiquidSwipePagerLogic.move(from: 0, to: 3, count: 4, reduceMotion: false) == .crossfade)
    }

    @Test func withReduceMotionTheNextIndexCrossfades() {
        #expect(LiquidSwipePagerLogic.move(from: 1, to: 2, count: 4, reduceMotion: true) == .crossfade)
    }

    @Test func theSameIndexDoesNotMove() {
        #expect(LiquidSwipePagerLogic.move(from: 2, to: 2, count: 4, reduceMotion: false) == LiquidSwipePagerMove.none)
    }

    @Test func noPagesDoNotMove() {
        #expect(LiquidSwipePagerLogic.move(from: 0, to: 1, count: 0, reduceMotion: false) == LiquidSwipePagerMove.none)
    }

    @Test func anIndexPastTheEndMovesToTheLastPage() {
        #expect(LiquidSwipePagerLogic.clampedIndex(9, count: 4) == 3)
        #expect(LiquidSwipePagerLogic.move(from: 3, to: 9, count: 4, reduceMotion: false) == LiquidSwipePagerMove.none)
    }

    @Test func aNegativeIndexMovesToTheFirstPage() {
        #expect(LiquidSwipePagerLogic.clampedIndex(-2, count: 4) == 0)
    }

    @Test func theLastPageHasNoNextPage() {
        #expect(LiquidSwipePagerLogic.nextIndex(after: 3, count: 4) == nil)
        #expect(LiquidSwipePagerLogic.nextIndex(after: 2, count: 4) == 3)
    }
}
