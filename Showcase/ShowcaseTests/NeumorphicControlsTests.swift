// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct NeumorphicControlsTests {
    private let gray = Color.Resolved(colorSpace: .sRGB, red: 0.88, green: 0.9, blue: 0.93)

    private func channels(_ color: Color.Resolved) -> [Float] {
        [color.red, color.green, color.blue]
    }

    private func brightness(_ color: Color.Resolved) -> Float {
        channels(color).reduce(0, +) / 3
    }

    // MARK: - Both schemes

    @Test(arguments: [ColorScheme.light, .dark])
    func theLightShadowIsLighterThanTheBaseOnEveryChannel(scheme: ColorScheme) {
        let shadows = NeumorphicControlsLogic.shadows(of: gray, in: scheme)

        #expect(zip(channels(shadows.light), channels(gray)).allSatisfy { $0 > $1 })
    }

    @Test(arguments: [ColorScheme.light, .dark])
    func theDarkShadowIsDarkerThanTheBaseOnEveryChannel(scheme: ColorScheme) {
        let shadows = NeumorphicControlsLogic.shadows(of: gray, in: scheme)

        #expect(zip(channels(shadows.dark), channels(gray)).allSatisfy { $0 < $1 })
    }

    @Test(arguments: [ColorScheme.light, .dark])
    func theShadowsKeepTheOpacityOfTheBase(scheme: ColorScheme) {
        let base = Color.Resolved(colorSpace: .sRGB, red: 0.5, green: 0.5, blue: 0.5, opacity: 0.6)

        let shadows = NeumorphicControlsLogic.shadows(of: base, in: scheme)

        #expect(abs(shadows.light.opacity - 0.6) < 0.001)
        #expect(abs(shadows.dark.opacity - 0.6) < 0.001)
    }

    // MARK: - Light and dark differ

    @Test func inDarkModeTheHighlightIsSubtlerThanInLightMode() {
        let light = NeumorphicControlsLogic.shadows(of: gray, in: .light)
        let dark = NeumorphicControlsLogic.shadows(of: gray, in: .dark)

        #expect(brightness(dark.light) < brightness(light.light))
    }

    @Test func inDarkModeTheShadeIsDeeperThanInLightMode() {
        let light = NeumorphicControlsLogic.shadows(of: gray, in: .light)
        let dark = NeumorphicControlsLogic.shadows(of: gray, in: .dark)

        #expect(brightness(dark.dark) < brightness(light.dark))
    }

    // MARK: - Edges

    @Test(arguments: [ColorScheme.light, .dark])
    func aWhiteBaseKeepsItsHighlightWithinRange(scheme: ColorScheme) {
        let white = Color.Resolved(colorSpace: .sRGB, red: 1, green: 1, blue: 1)

        let shadows = NeumorphicControlsLogic.shadows(of: white, in: scheme)

        #expect(channels(shadows.light).allSatisfy { abs($0 - 1) < 0.001 })
        #expect(channels(shadows.dark).allSatisfy { $0 < 1 })
    }

    @Test func aBlackBaseStillGetsAVisibleHighlightInDarkMode() {
        let black = Color.Resolved(colorSpace: .sRGB, red: 0, green: 0, blue: 0)

        let shadows = NeumorphicControlsLogic.shadows(of: black, in: .dark)

        #expect(channels(shadows.light).allSatisfy { $0 > 0 })
        #expect(channels(shadows.dark).allSatisfy { $0 == 0 })
    }

    @Test func theShadowsKeepTheHueOfATintedBase() {
        let blue = Color.Resolved(colorSpace: .sRGB, red: 0.3, green: 0.5, blue: 0.9)

        let shadows = NeumorphicControlsLogic.shadows(of: blue, in: .light)

        #expect(shadows.dark.blue > shadows.dark.green && shadows.dark.green > shadows.dark.red)
        #expect(shadows.light.blue > shadows.light.green && shadows.light.green > shadows.light.red)
    }

    // MARK: - Foreground over the base

    @Test(arguments: [Color.white, .yellow, Color(red: 0.89, green: 0.91, blue: 0.94)])
    func aLightBaseGetsBlackContent(base: Color) {
        #expect(NeumorphicControlsContrastingForeground(background: base).resolve(in: EnvironmentValues()) == .black)
    }

    @Test(arguments: [Color.black, .blue, Color(white: 0.25), Color(red: 0.17, green: 0.18, blue: 0.2)])
    func aDarkBaseGetsWhiteContent(base: Color) {
        #expect(NeumorphicControlsContrastingForeground(background: base).resolve(in: EnvironmentValues()) == .white)
    }
}
