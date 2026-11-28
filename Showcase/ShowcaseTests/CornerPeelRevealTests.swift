// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import SwiftUI
import Testing
@testable import Showcase

struct CornerPeelRevealTests {
    private let square = CGSize(width: 100, height: 100)
    private let wide = CGSize(width: 200, height: 100)

    private func isClose(_ a: CGPoint, _ b: CGPoint) -> Bool {
        abs(a.x - b.x) < 0.001 && abs(a.y - b.y) < 0.001
    }

    private func isClose(_ a: [CGPoint], _ b: [CGPoint]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { isClose($0, $1) }
    }

    // MARK: - Corner and drag

    @Test func theCornerIsBottomTrailingInBothDirections() {
        #expect(CornerPeelRevealLogic.corner(in: wide, layoutDirection: .leftToRight) == CGPoint(x: 200, y: 100))
        #expect(CornerPeelRevealLogic.corner(in: wide, layoutDirection: .rightToLeft) == CGPoint(x: 0, y: 100))
    }

    @Test func aDragOutOfTheCardIsHeldAtTheCorner() {
        let corner = CGPoint(x: 200, y: 100)

        let peel = CornerPeelRevealLogic.peel(CGSize(width: 30, height: -20), from: corner, in: wide)

        #expect(peel == CGSize(width: 0, height: -20))
    }

    @Test func aRightToLeftCornerPeelsTowardTheRight() {
        let corner = CGPoint(x: 0, y: 100)

        let peel = CornerPeelRevealLogic.peel(CGSize(width: -30, height: -20), from: corner, in: wide)
        let other = CornerPeelRevealLogic.peel(CGSize(width: 30, height: -20), from: corner, in: wide)

        #expect(peel == CGSize(width: 0, height: -20))
        #expect(other == CGSize(width: 30, height: -20))
    }

    @Test func theTipGoesWhereTheFingerIs() {
        let corner = CGPoint(x: 200, y: 100)

        let peel = CornerPeelRevealLogic.peel(toward: CGPoint(x: 150, y: 80), from: corner, in: wide)

        #expect(peel == CGSize(width: -50, height: -20))
    }

    @Test func aShortDragFromTheCornerStaysBelowTheThreshold() {
        let size = CGSize(width: 354, height: 220)
        let corner = CGPoint(x: 354, y: 220)

        let peel = CornerPeelRevealLogic.peel(toward: CGPoint(x: 290, y: 175), from: corner, in: size)

        #expect(!CornerPeelRevealLogic.shouldPeelOff(progress: CornerPeelRevealLogic.progress(of: peel, from: corner, in: size), threshold: 0.3))
    }

    @Test func aRightToLeftFingerIsMeasuredFromTheBottomLeft() {
        let corner = CGPoint(x: 0, y: 100)

        let inside = CornerPeelRevealLogic.peel(toward: CGPoint(x: 40, y: 70), from: corner, in: wide)
        let outside = CornerPeelRevealLogic.peel(toward: CGPoint(x: -20, y: 130), from: corner, in: wide)

        #expect(inside == CGSize(width: 40, height: -30))
        #expect(outside == .zero)
    }

    @Test func aLongDragStopsWhereTheCardIsGone() {
        let corner = CGPoint(x: 200, y: 100)

        let peel = CornerPeelRevealLogic.peel(CGSize(width: -1_000, height: 0), from: corner, in: wide)

        #expect(peel == CGSize(width: -401, height: 0))
    }

    // MARK: - Fold

    @Test func theFoldSitsHalfwayAlongTheDrag() throws {
        let corner = CGPoint(x: 100, y: 100)

        let fold = try #require(CornerPeelRevealLogic.fold(corner: corner, peel: CGSize(width: -30, height: -40)))

        #expect(isClose(fold.midpoint, CGPoint(x: 85, y: 80)))
        #expect(abs(fold.normal.dx + 0.6) < 0.001)
        #expect(abs(fold.normal.dy + 0.8) < 0.001)
    }

    @Test func aCornerThatHasNotMovedHasNoFold() {
        #expect(CornerPeelRevealLogic.fold(corner: CGPoint(x: 100, y: 100), peel: .zero) == nil)
    }

    @Test func theReflectionSendsTheCornerOntoTheDraggedPoint() throws {
        let corner = CGPoint(x: 200, y: 100)
        let fold = try #require(CornerPeelRevealLogic.fold(corner: corner, peel: CGSize(width: -50, height: -20)))

        let reflected = corner.applying(CornerPeelRevealLogic.reflection(across: fold))

        #expect(isClose(reflected, CGPoint(x: 150, y: 80)))
    }

    @Test func theReflectionKeepsTheFoldLineAndUndoesItself() throws {
        let fold = try #require(CornerPeelRevealLogic.fold(corner: CGPoint(x: 100, y: 100), peel: CGSize(width: -40, height: -10)))
        let reflection = CornerPeelRevealLogic.reflection(across: fold)
        let point = CGPoint(x: 12, y: 34)

        #expect(isClose(fold.midpoint.applying(reflection), fold.midpoint))
        #expect(isClose(point.applying(reflection).applying(reflection), point))
    }

    // MARK: - Polygons

    @Test func aSmallCornerPeelLeavesFiveVisibleVertices() throws {
        let fold = try #require(CornerPeelRevealLogic.fold(corner: CGPoint(x: 100, y: 100), peel: CGSize(width: -40, height: -40)))

        let visible = CornerPeelRevealLogic.visiblePolygon(in: square, fold: fold)
        let folded = CornerPeelRevealLogic.foldedPolygon(in: square, fold: fold)

        #expect(isClose(visible, [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 100, y: 60), CGPoint(x: 60, y: 100), CGPoint(x: 0, y: 100)]))
        #expect(isClose(folded, [CGPoint(x: 100, y: 60), CGPoint(x: 100, y: 100), CGPoint(x: 60, y: 100)]))
    }

    @Test func aSidewaysPeelFoldsAStrip() throws {
        let fold = try #require(CornerPeelRevealLogic.fold(corner: CGPoint(x: 200, y: 100), peel: CGSize(width: -40, height: 0)))

        let visible = CornerPeelRevealLogic.visiblePolygon(in: wide, fold: fold)
        let flap = CornerPeelRevealLogic.foldedPolygon(in: wide, fold: fold).map { $0.applying(CornerPeelRevealLogic.reflection(across: fold)) }

        #expect(isClose(visible, [CGPoint(x: 0, y: 0), CGPoint(x: 180, y: 0), CGPoint(x: 180, y: 100), CGPoint(x: 0, y: 100)]))
        #expect(isClose(flap, [CGPoint(x: 180, y: 0), CGPoint(x: 160, y: 0), CGPoint(x: 160, y: 100), CGPoint(x: 180, y: 100)]))
    }

    @Test func withoutAFoldTheWholeCardIsVisible() {
        #expect(CornerPeelRevealLogic.visiblePolygon(in: wide, fold: nil) == [CGPoint(x: 0, y: 0), CGPoint(x: 200, y: 0), CGPoint(x: 200, y: 100), CGPoint(x: 0, y: 100)])
        #expect(CornerPeelRevealLogic.foldedPolygon(in: wide, fold: nil).isEmpty)
    }

    @Test(arguments: [CGSize(width: -10, height: -90), CGSize(width: -60, height: -5), .zero])
    func peelingOffHidesTheWholeCard(peel: CGSize) throws {
        let corner = CGPoint(x: 200, y: 100)
        let off = CornerPeelRevealLogic.offPeel(peel, from: corner, in: wide)
        let fold = try #require(CornerPeelRevealLogic.fold(corner: corner, peel: off))

        #expect(CornerPeelRevealLogic.visiblePolygon(in: wide, fold: fold).isEmpty)
        #expect(CornerPeelRevealLogic.progress(of: off, from: corner, in: wide) == 1)
    }

    @Test func aPeelOffTakenForASmallerCardIsRecomputedForTheLargerOne() {
        let larger = CGSize(width: 100, height: 300)
        let largerCorner = CGPoint(x: 100, y: 300)
        let stale = CornerPeelRevealLogic.offPeel(CGSize(width: -10, height: -10), from: CGPoint(x: 100, y: 100), in: square)

        let fresh = CornerPeelRevealLogic.offPeel(stale, from: largerCorner, in: larger)

        #expect(CornerPeelRevealLogic.progress(of: stale, from: largerCorner, in: larger) < 1)
        #expect(CornerPeelRevealLogic.progress(of: fresh, from: largerCorner, in: larger) == 1)
    }

    // MARK: - Progress

    @Test func progressIsHowFarTheFoldHasCrossedTheCard() {
        let corner = CGPoint(x: 200, y: 100)

        let sideways = CornerPeelRevealLogic.progress(of: CGSize(width: -100, height: 0), from: corner, in: wide)
        let upward = CornerPeelRevealLogic.progress(of: CGSize(width: 0, height: -100), from: corner, in: wide)

        #expect(abs(sideways - 0.25) < 0.001)
        #expect(abs(upward - 0.5) < 0.001)
    }

    @Test func progressOfAnEmptyCardIsZero() {
        #expect(CornerPeelRevealLogic.progress(of: CGSize(width: -10, height: -10), from: .zero, in: .zero) == 0)
    }

    @Test func aReleasePastTheThresholdPeelsOff() {
        #expect(CornerPeelRevealLogic.shouldPeelOff(progress: 0.31, threshold: 0.3))
        #expect(!CornerPeelRevealLogic.shouldPeelOff(progress: 0.29, threshold: 0.3))
    }

    @Test func theThresholdIsKeptInsideItsRange() {
        #expect(!CornerPeelRevealLogic.shouldPeelOff(progress: 0.01, threshold: -1))
        #expect(CornerPeelRevealLogic.shouldPeelOff(progress: 1, threshold: 4))
    }

    @Test func aLiftRestsAlongTheDiagonal() {
        let corner = CGPoint(x: 100, y: 100)

        let peel = CornerPeelRevealLogic.liftPeel(0.25, from: corner, in: square)

        #expect(abs(peel.width + 50) < 0.001)
        #expect(abs(peel.height + 50) < 0.001)
        #expect(abs(CornerPeelRevealLogic.progress(of: peel, from: corner, in: square) - 0.25) < 0.001)
    }

    // MARK: - Opacity

    @Test func aFoldingFrontFadesOnlyAtTheEnd() {
        #expect(CornerPeelRevealLogic.opacity(progress: 0.5, threshold: 0.3, folds: true) == 1)
        #expect(CornerPeelRevealLogic.opacity(progress: 1, threshold: 0.3, folds: true) == 0)
    }

    @Test func withReduceMotionTheFrontFadesAsItIsDragged() {
        #expect(abs(CornerPeelRevealLogic.opacity(progress: 0.3, threshold: 0.3, folds: false) - 0.5) < 0.001)
        #expect(CornerPeelRevealLogic.opacity(progress: 1, threshold: 0.3, folds: false) == 0)
    }
}
