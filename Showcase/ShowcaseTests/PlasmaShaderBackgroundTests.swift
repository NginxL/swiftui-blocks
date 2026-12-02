// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct PlasmaShaderBackgroundTests {
    private let red = Color.Resolved(red: 1, green: 0, blue: 0)
    private let green = Color.Resolved(red: 0, green: 1, blue: 0)
    private let blue = Color.Resolved(red: 0, green: 0, blue: 1)
    private let loop = PlasmaShaderBackgroundLogic.loopDuration

    // MARK: - Time

    @Test func theFlowStartsAtPhaseZero() {
        #expect(PlasmaShaderBackgroundLogic.phase(at: 0, speed: 1) == 0)
    }

    @Test func aQuarterOfTheLoopIsAQuarterTurn() {
        let phase = PlasmaShaderBackgroundLogic.phase(at: loop / 4, speed: 1)

        #expect(abs(phase - .pi / 2) < 1e-9)
    }

    @Test func aWholeLoopComesBackToTheSamePhase() {
        let before = PlasmaShaderBackgroundLogic.phase(at: 7.3, speed: 1)
        let after = PlasmaShaderBackgroundLogic.phase(at: 7.3 + loop, speed: 1)

        #expect(abs(before - after) < 1e-9)
    }

    @Test func twiceTheSpeedGoesTwiceAsFar() {
        let slow = PlasmaShaderBackgroundLogic.phase(at: loop / 8, speed: 1)
        let fast = PlasmaShaderBackgroundLogic.phase(at: loop / 8, speed: 2)

        #expect(abs(fast - 2 * slow) < 1e-9)
    }

    @Test(arguments: [-3.0, 0.5, 1e-20, 8e8, 7.9e8 + 0.25])
    func thePhaseStaysWithinOneTurn(seconds: Double) {
        let phase = PlasmaShaderBackgroundLogic.phase(at: seconds, speed: -1.7)

        #expect(phase >= 0)
        #expect(phase < 2 * .pi)
    }

    @Test func theDateOfTodayKeepsItsFractionOfASecond() {
        let now = 8e8
        let step = PlasmaShaderBackgroundLogic.phase(at: now + 0.1, speed: 1) - PlasmaShaderBackgroundLogic.phase(at: now, speed: 1)

        #expect(abs(step - 0.1 / loop * 2 * .pi) < 1e-6)
    }

    @Test(arguments: [0.0, .nan, .infinity])
    func aSpeedThatDoesNotMoveStaysAtTheStart(speed: Double) {
        #expect(PlasmaShaderBackgroundLogic.phase(at: 12, speed: speed) == 0)
    }

    // MARK: - Speed changes

    @Test(arguments: [1.001, 0, .nan, -2])
    func aNewSpeedGoesOnFromThePhaseOnScreen(newSpeed: Double) {
        let now = 817123456.789
        let anchor = PlasmaShaderBackgroundAnchor(speed: 1)

        let changed = PlasmaShaderBackgroundLogic.anchor(anchor, changingTo: newSpeed, at: now)

        #expect(abs(PlasmaShaderBackgroundLogic.phase(at: now, from: changed) - PlasmaShaderBackgroundLogic.phase(at: now, from: anchor)) < 1e-9)
    }

    @Test func afterAChangeThePhaseMovesAtTheNewSpeed() {
        let now = 817123456.789
        let changed = PlasmaShaderBackgroundLogic.anchor(PlasmaShaderBackgroundAnchor(speed: 1), changingTo: 3, at: now)

        let step = PlasmaShaderBackgroundLogic.phase(at: now + 0.1, from: changed) - PlasmaShaderBackgroundLogic.phase(at: now, from: changed)

        #expect(abs(step - 0.1 * 3 / loop * 2 * .pi) < 1e-6)
    }

    @Test func manyChangesKeepThePhaseWithinOneTurn() {
        var anchor = PlasmaShaderBackgroundAnchor(speed: 1)

        for (index, speed) in [2.5, -7, 0, .infinity, 1.3, 40].enumerated() {
            anchor = PlasmaShaderBackgroundLogic.anchor(anchor, changingTo: speed, at: 8e8 + Double(index) * 3.7)
        }
        let phase = PlasmaShaderBackgroundLogic.phase(at: 8e8 + 31, from: anchor)

        #expect(anchor.phase >= 0)
        #expect(anchor.phase < 2 * .pi)
        #expect(phase >= 0)
        #expect(phase < 2 * .pi)
    }

    @Test(arguments: [(1.0, true), (-0.5, true), (0, false), (.nan, false), (.infinity, false)])
    func onlyAFiniteSpeedOtherThanZeroFlows(speed: Double, flows: Bool) {
        #expect(PlasmaShaderBackgroundLogic.flows(at: speed) == flows)
    }

    // MARK: - Scale

    @Test func aScaleInPointsIsKept() {
        #expect(PlasmaShaderBackgroundLogic.blobSize(for: 180) == 180)
    }

    @Test(arguments: [0.0, -40, .nan, .infinity])
    func aScaleThatCannotBeDrawnUsesTheSmallest(scale: Double) {
        #expect(PlasmaShaderBackgroundLogic.blobSize(for: scale) == PlasmaShaderBackgroundLogic.smallestBlob)
    }

    // MARK: - Palette

    @Test func threeColorsAreUsedInOrder() {
        let palette = PlasmaShaderBackgroundPalette([red, green, blue])

        #expect(palette.first == red)
        #expect(palette.second == green)
        #expect(palette.third == blue)
    }

    @Test func colorsPastTheThirdAreIgnored() {
        let palette = PlasmaShaderBackgroundPalette([red, green, blue, red])

        #expect(palette.third == blue)
    }

    @Test func fewerColorsRepeatInTurn() {
        let two = PlasmaShaderBackgroundPalette([red, green])
        let one = PlasmaShaderBackgroundPalette([blue])

        #expect(two.third == red)
        #expect(one.first == blue)
        #expect(one.second == blue)
        #expect(one.third == blue)
    }

    @Test func noColorsGiveAGrayField() {
        let palette = PlasmaShaderBackgroundPalette([])

        #expect(palette.first == palette.third)
        #expect(palette.first.linearRed == palette.first.linearBlue)
        #expect(palette.first.opacity == 1)
    }

    @Test func halfwayThroughAChangeEachColorBlendsWithItsOwnNextColor() {
        let from = PlasmaShaderBackgroundPalette([red, green, blue])
        let to = PlasmaShaderBackgroundPalette([blue, red, green])
        var halfway = from

        halfway.animatableData = from.animatableData + (to.animatableData - from.animatableData).scaled(by: 0.5)

        #expect(halfway.first == midway(from: red, to: blue))
        #expect(halfway.second == midway(from: green, to: red))
        #expect(halfway.third == midway(from: blue, to: green))
    }

    private func midway(from start: Color.Resolved, to end: Color.Resolved) -> Color.Resolved {
        var color = start
        color.animatableData = start.animatableData + (end.animatableData - start.animatableData).scaled(by: 0.5)
        return color
    }

    // MARK: - Shader

    @Test func theShaderCompilesAsAColorEffect() async throws {
        let shader = PlasmaShaderBackgroundLogic.shader(palette: PlasmaShaderBackgroundPalette([red, green, blue]), phase: 1, scale: 180)

        try await shader.compile(as: .colorEffect)
    }
}
