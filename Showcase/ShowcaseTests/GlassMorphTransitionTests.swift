// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct GlassMorphTransitionTests {
    @available(iOS 26, *)
    @Test(arguments: GlassMorphTransitionStyle.allCases)
    func eachStyleIsKeptWhenMotionIsAllowed(style: GlassMorphTransitionStyle) {
        #expect(GlassMorphTransitionLogic.resolvedStyle(style, reduceMotion: false) == style)
    }

    @available(iOS 26, *)
    @Test(arguments: GlassMorphTransitionStyle.allCases)
    func reduceMotionFadesEveryStyle(style: GlassMorphTransitionStyle) {
        #expect(GlassMorphTransitionLogic.resolvedStyle(style, reduceMotion: true) == .materialize)
    }
}
