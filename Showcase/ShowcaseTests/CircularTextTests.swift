// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct CircularTextTests {
    private func isClose(_ a: [Double], _ b: [Double]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) < 1e-9 }
    }

    @Test func clockwiseLettersAreCenteredOnTheStartAngle() {
        let angles = CircularTextLogic.angles(
            widths: [10, 10, 10], radius: 10, spacing: 0, startAngle: 0, direction: .clockwise, fillsCircle: false
        )

        #expect(isClose(angles, [-1, 0, 1]))
    }

    @Test func eachLetterTakesItsOwnWidth() {
        let angles = CircularTextLogic.angles(
            widths: [4, 16], radius: 10, spacing: 0, startAngle: 0, direction: .clockwise, fillsCircle: false
        )

        #expect(isClose(angles, [-0.8, 0.2]))
    }

    @Test func spacingAddsAGapBetweenLettersOnly() {
        let angles = CircularTextLogic.angles(
            widths: [10, 10], radius: 10, spacing: 10, startAngle: 0.5, direction: .clockwise, fillsCircle: false
        )

        #expect(isClose(angles, [-0.5, 1.5]))
    }

    @Test func counterclockwiseMirrorsClockwiseAroundTheStartAngle() {
        let angles = CircularTextLogic.angles(
            widths: [4, 16], radius: 10, spacing: 0, startAngle: .pi, direction: .counterclockwise, fillsCircle: false
        )

        #expect(isClose(angles, [.pi + 0.8, .pi - 0.2]))
    }

    @Test func fillingTheCircleLeavesTheSameGapFromTheLastLetterBackToTheFirst() {
        let angles = CircularTextLogic.angles(
            widths: [1, 1, 1, 1], radius: 10, spacing: 99, startAngle: 0, direction: .clockwise, fillsCircle: true
        )

        #expect(isClose(angles, [-0.75 * .pi, -0.25 * .pi, 0.25 * .pi, 0.75 * .pi]))
    }

    @Test func fillingTheCircleCountsUnequalWidths() {
        let radius = 4 / Double.pi
        let angles = CircularTextLogic.angles(
            widths: [1, 3], radius: radius, spacing: 0, startAngle: 0, direction: .counterclockwise, fillsCircle: true
        )

        #expect(isClose(angles, [2.5 / radius, -1.5 / radius]))
    }

    @Test func aSingleLetterSitsOnTheStartAngle() {
        let angles = CircularTextLogic.angles(
            widths: [7], radius: 30, spacing: 4, startAngle: 1.2, direction: .clockwise, fillsCircle: true
        )

        #expect(isClose(angles, [1.2]))
    }

    @Test func noLettersOrNoRadiusGiveNothingToTurn() {
        #expect(CircularTextLogic.angles(widths: [], radius: 10, spacing: 0, startAngle: 0, direction: .clockwise, fillsCircle: false).isEmpty)
        #expect(isClose(
            CircularTextLogic.angles(widths: [5, 5], radius: 0, spacing: 0, startAngle: 2, direction: .clockwise, fillsCircle: false),
            [2, 2]
        ))
        #expect(isClose(
            CircularTextLogic.angles(widths: [5, .nan], radius: 10, spacing: 0, startAngle: 0, direction: .clockwise, fillsCircle: false),
            [0, 0.25]
        ))
    }

    @Test func textThatFitsKeepsItsSize() {
        #expect(CircularTextLogic.fittingScale(widths: [10, 10], radius: 10, spacing: 2, fillsCircle: false) == 1)
        #expect(CircularTextLogic.fittingScale(widths: [], radius: 10, spacing: 0, fillsCircle: false) == 1)
    }

    @Test func textLongerThanTheCircleShrinksToCloseIt() {
        let scale = CircularTextLogic.fittingScale(widths: [10, 10], radius: 1, spacing: 0, fillsCircle: false)

        #expect(abs(scale - 2 * .pi / 20) < 1e-9)
    }

    @Test func shrinkingKeepsOneSpacingBetweenTheEndsUnlessTheCircleIsFilled() {
        let open = CircularTextLogic.fittingScale(widths: [10, 10], radius: 1, spacing: 5, fillsCircle: false)
        let filled = CircularTextLogic.fittingScale(widths: [10, 10], radius: 1, spacing: 5, fillsCircle: true)

        #expect(abs(open - 2 * .pi / 30) < 1e-9)
        #expect(abs(filled - 2 * .pi / 20) < 1e-9)
    }

    @Test func turningFollowsTheTimeSinceItStarted() {
        #expect(CircularTextLogic.turn(turnsPerMinute: 6, elapsed: 0) == 0)
        #expect(abs(CircularTextLogic.turn(turnsPerMinute: 6, elapsed: 2.5) - 0.5 * .pi) < 1e-9)
        #expect(abs(CircularTextLogic.turn(turnsPerMinute: -6, elapsed: 2.5) + 0.5 * .pi) < 1e-9)
        #expect(abs(CircularTextLogic.turn(turnsPerMinute: 6, elapsed: 12.5) - 0.5 * .pi) < 1e-9)
    }
}
