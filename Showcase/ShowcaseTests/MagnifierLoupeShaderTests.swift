// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct MagnifierLoupeShaderTests {
    let size = CGSize(width: 400, height: 800)

    @Test func theLoupeFloatsAboveTheFinger() {
        let center = MagnifierLoupeShaderLogic.center(for: CGPoint(x: 200, y: 400), radius: 60, lift: 24, in: size)

        #expect(center == CGPoint(x: 200, y: 316))
    }

    @Test func nearTheTopTheLoupeStaysInside() {
        let center = MagnifierLoupeShaderLogic.center(for: CGPoint(x: 200, y: 50), radius: 60, lift: 24, in: size)

        #expect(center == CGPoint(x: 200, y: 60))
    }

    @Test func nearTheSidesTheLoupeStaysInside() {
        let leading = MagnifierLoupeShaderLogic.center(for: CGPoint(x: 10, y: 400), radius: 60, lift: 24, in: size)
        let trailing = MagnifierLoupeShaderLogic.center(for: CGPoint(x: 395, y: 400), radius: 60, lift: 24, in: size)

        #expect(leading.x == 60)
        #expect(trailing.x == 340)
    }

    @Test func aFingerBelowTheViewKeepsTheLoupeAboveTheBottom() {
        let center = MagnifierLoupeShaderLogic.center(for: CGPoint(x: 200, y: 2000), radius: 60, lift: 24, in: size)

        #expect(center.y == 740)
    }

    @Test func aViewSmallerThanTheLoupeCentersIt() {
        let center = MagnifierLoupeShaderLogic.center(for: CGPoint(x: 10, y: 10), radius: 60, lift: 24, in: CGSize(width: 80, height: 50))

        #expect(center == CGPoint(x: 40, y: 25))
    }

    @Test func theFocusIsTheFingerKeptInsideTheView() {
        #expect(MagnifierLoupeShaderLogic.focus(for: CGPoint(x: 120, y: 300), in: size) == CGPoint(x: 120, y: 300))
        #expect(MagnifierLoupeShaderLogic.focus(for: CGPoint(x: -20, y: 900), in: size) == CGPoint(x: 0, y: 800))
    }

    @Test func aPointThatIsNotANumberLandsInTheMiddle() {
        let center = MagnifierLoupeShaderLogic.center(for: CGPoint(x: CGFloat.nan, y: CGFloat.infinity), radius: 60, lift: 24, in: size)

        #expect(center == CGPoint(x: 200, y: 400))
    }

    @Test func theSamplesReachFromTheLoupeToTheFinger() {
        let reach = MagnifierLoupeShaderLogic.sampleReach(radius: 60, lift: 24)

        #expect(reach.width >= 120)
        #expect(reach.height >= 144)
    }

    @Test func theLoupeGrowsWithItsPresence() {
        let half = MagnifierLoupeShaderLogic.appearance(presence: 0.5, reduceMotion: false)
        let bounce = MagnifierLoupeShaderLogic.appearance(presence: 1.1, reduceMotion: false)
        let gone = MagnifierLoupeShaderLogic.appearance(presence: -0.1, reduceMotion: false)

        #expect(half.scale == 0.5)
        #expect(half.opacity == 1)
        #expect(bounce.scale == 1.1)
        #expect(gone.scale == 0)
    }

    @Test func withReduceMotionTheLoupeFadesAtFullSize() {
        let half = MagnifierLoupeShaderLogic.appearance(presence: 0.5, reduceMotion: true)
        let bounce = MagnifierLoupeShaderLogic.appearance(presence: 1.1, reduceMotion: true)

        #expect(half.scale == 1)
        #expect(half.opacity == 0.5)
        #expect(bounce.opacity == 1)
    }

    @Test func theShaderCompilesAsALayerEffect() async throws {
        let shader = MagnifierLoupeShaderLogic.shader(
            touch: CGPoint(x: 200, y: 400),
            radius: 60,
            scale: 1,
            magnification: 2,
            distortion: 0.4,
            opacity: 1,
            in: size
        )

        try await shader.compile(as: .layerEffect)
    }
}
