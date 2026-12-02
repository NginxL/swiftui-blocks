// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct AnimatedBeamConnectorTests {
    // MARK: - Control point

    @Test func noCurvatureLeavesTheControlPointAtTheMidpoint() {
        let point = AnimatedBeamConnectorLogic.controlPoint(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 40), curvature: 0)

        #expect(point == CGPoint(x: 50, y: 20))
    }

    @Test func positiveCurvatureBendsAHorizontalLineUpward() {
        let point = AnimatedBeamConnectorLogic.controlPoint(from: CGPoint(x: 0, y: 100), to: CGPoint(x: 200, y: 100), curvature: 30)

        #expect(point == CGPoint(x: 100, y: 70))
    }

    @Test func theBendDoesNotDependOnTheDirectionOfTheLine() {
        let start = CGPoint(x: 10, y: 20)
        let end = CGPoint(x: 130, y: 90)

        let forward = AnimatedBeamConnectorLogic.controlPoint(from: start, to: end, curvature: 25)
        let backward = AnimatedBeamConnectorLogic.controlPoint(from: end, to: start, curvature: 25)

        #expect(forward == backward)
    }

    @Test func mirroringBothPointsMirrorsTheControlPoint() {
        let width: CGFloat = 400
        let start = CGPoint(x: 40, y: 60)
        let end = CGPoint(x: 200, y: 180)

        let point = AnimatedBeamConnectorLogic.controlPoint(from: start, to: end, curvature: 40)
        let mirrored = AnimatedBeamConnectorLogic.controlPoint(
            from: CGPoint(x: width - start.x, y: start.y),
            to: CGPoint(x: width - end.x, y: end.y),
            curvature: 40
        )

        #expect(abs(mirrored.x - (width - point.x)) < 0.0001)
        #expect(abs(mirrored.y - point.y) < 0.0001)
    }

    @Test func theBendIsAtRightAnglesToTheLine() {
        let point = AnimatedBeamConnectorLogic.controlPoint(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 60, y: 80), curvature: 50)

        #expect(abs(point.x - 70) < 0.0001)
        #expect(abs(point.y - 10) < 0.0001)
    }

    @Test func aVerticalLineBendsTowardTheTrailingSideLeftToRight() {
        let down = AnimatedBeamConnectorLogic.controlPoint(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: 100), curvature: 40)
        let up = AnimatedBeamConnectorLogic.controlPoint(from: CGPoint(x: 0, y: 100), to: CGPoint(x: 0, y: 0), curvature: 40)

        #expect(down == CGPoint(x: 40, y: 50))
        #expect(up == CGPoint(x: 40, y: 50))
    }

    @Test func aVerticalLineBendsTowardTheTrailingSideRightToLeft() {
        let down = AnimatedBeamConnectorLogic.controlPoint(
            from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: 100), curvature: 40, layoutDirection: .rightToLeft
        )
        let up = AnimatedBeamConnectorLogic.controlPoint(
            from: CGPoint(x: 0, y: 100), to: CGPoint(x: 0, y: 0), curvature: 40, layoutDirection: .rightToLeft
        )

        #expect(down == CGPoint(x: -40, y: 50))
        #expect(up == CGPoint(x: -40, y: 50))
    }

    @Test func theLayoutDirectionOnlyDecidesVerticalLines() {
        let start = CGPoint(x: 10, y: 20)
        let end = CGPoint(x: 130, y: 90)

        let leftToRight = AnimatedBeamConnectorLogic.controlPoint(from: start, to: end, curvature: 25)
        let rightToLeft = AnimatedBeamConnectorLogic.controlPoint(from: start, to: end, curvature: 25, layoutDirection: .rightToLeft)

        #expect(leftToRight == rightToLeft)
    }

    @Test func pointsOnTopOfEachOtherGiveTheirOwnPoint() {
        let point = AnimatedBeamConnectorLogic.controlPoint(from: CGPoint(x: 5, y: 5), to: CGPoint(x: 5, y: 5), curvature: 80)

        #expect(point == CGPoint(x: 5, y: 5))
    }

    // MARK: - Pulse window

    @Test func thePulseEntersAtTheStartOfTheLine() throws {
        let window = try #require(AnimatedBeamConnectorLogic.pulseWindow(time: 0, duration: 2, length: 0.25))

        #expect(window == -0.25...0)
    }

    @Test func thePulseCoversTheMiddleHalfwayThrough() throws {
        let window = try #require(AnimatedBeamConnectorLogic.pulseWindow(time: 1, duration: 2, length: 0.5))

        #expect(window == 0.25...0.75)
    }

    @Test func thePulseLeavesTheLineCompletelyBeforeItLoops() throws {
        let window = try #require(AnimatedBeamConnectorLogic.pulseWindow(time: 1.999_999, duration: 2, length: 0.25))

        #expect(window.lowerBound > 0.999)
    }

    @Test func thePulseLoopsEveryDuration() {
        let first = AnimatedBeamConnectorLogic.pulseWindow(time: 0.5, duration: 2, length: 0.25)
        let third = AnimatedBeamConnectorLogic.pulseWindow(time: 4.5, duration: 2, length: 0.25)

        #expect(first == third)
    }

    @Test func aDelayHoldsThePulseBackThenShiftsIt() {
        #expect(AnimatedBeamConnectorLogic.pulseWindow(time: 0.4, duration: 2, delay: 0.5, length: 0.25) == nil)
        #expect(
            AnimatedBeamConnectorLogic.pulseWindow(time: 1.5, duration: 2, delay: 0.5, length: 0.25)
                == AnimatedBeamConnectorLogic.pulseWindow(time: 1, duration: 2, length: 0.25)
        )
    }

    @Test func aLengthPastTheWholeLineIsCappedAtTheLine() throws {
        let window = try #require(AnimatedBeamConnectorLogic.pulseWindow(time: 1, duration: 2, length: 3))

        #expect(window == 0...1)
    }

    // MARK: - Overflow

    @Test func theOverflowLeavesRoomForTheLargestBendEitherWayAndTheGlow() {
        let overflow = AnimatedBeamConnectorLogic.overflow(curvatures: [20, -80, 36], lineWidth: 3)

        #expect(overflow == 52)
    }

    @Test func straightLinesOverflowOnlyByTheGlow() {
        #expect(AnimatedBeamConnectorLogic.overflow(curvatures: [0], lineWidth: 2) == 8)
        #expect(AnimatedBeamConnectorLogic.overflow(curvatures: [], lineWidth: -1) == 0)
    }

    @Test func invalidTimingDrawsNoPulse() {
        #expect(AnimatedBeamConnectorLogic.pulseWindow(time: 1, duration: 0, length: 0.25) == nil)
        #expect(AnimatedBeamConnectorLogic.pulseWindow(time: 1, duration: -2, length: 0.25) == nil)
        #expect(AnimatedBeamConnectorLogic.pulseWindow(time: 1, duration: 2, length: 0) == nil)
        #expect(AnimatedBeamConnectorLogic.pulseWindow(time: .nan, duration: 2, length: 0.25) == nil)
    }
}
