// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct CRTScreenShaderTests {
    @Test func everyParameterIsClampedBetweenZeroAndOne() {
        #expect(CRTScreenShaderLogic.clamped(0.4) == 0.4)
        #expect(CRTScreenShaderLogic.clamped(3) == 1)
        #expect(CRTScreenShaderLogic.clamped(-1) == 0)
        #expect(CRTScreenShaderLogic.clamped(.nan) == 0)
        #expect(CRTScreenShaderLogic.clamped(.infinity) == 0)
    }

    @Test func reduceMotionTurnsTheFlickerOff() {
        #expect(CRTScreenShaderLogic.flicker(0.7, reduceMotion: false) == 0.7)
        #expect(CRTScreenShaderLogic.flicker(0.7, reduceMotion: true) == 0)
        #expect(CRTScreenShaderLogic.flicker(5, reduceMotion: false) == 1)
    }

    @Test func theReachCoversTheBendAndTheColorBleed() {
        let reach = CRTScreenShaderLogic.reach(curvature: 1, bounds: CGSize(width: 300, height: 200))

        #expect(abs(reach.width - (CRTScreenShaderLogic.maximumBend * 150 + CRTScreenShaderLogic.bleed)) < 0.0001)
        #expect(abs(reach.height - CRTScreenShaderLogic.maximumBend * 100) < 0.0001)
    }

    @Test func aFlatScreenOnlyReachesForTheColorBleed() {
        let reach = CRTScreenShaderLogic.reach(curvature: -2, bounds: CGSize(width: 300, height: 200))

        #expect(reach == CGSize(width: CRTScreenShaderLogic.bleed, height: 0))
    }

    @Test func theShaderCompilesAsALayerEffect() async throws {
        let shader = CRTScreenShaderLogic.shader(amount: 1, curvature: 0.5, scanlines: 0.5, flicker: 0.5, time: 3, sweeps: true, bounds: CGSize(width: 300, height: 200))

        try await shader.compile(as: .layerEffect)
    }
}
