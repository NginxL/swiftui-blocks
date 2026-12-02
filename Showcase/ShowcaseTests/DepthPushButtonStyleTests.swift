// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct DepthPushButtonStyleTests {
    private func isClose(_ value: Float, _ expected: Float) -> Bool {
        abs(value - expected) < 0.001
    }

    // MARK: - Edge color

    @Test func theEdgeDarkensEveryChannelByTheSameFraction() {
        let face = Color.Resolved(colorSpace: .sRGB, red: 0.8, green: 0.4, blue: 0.2)

        let edge = DepthPushButtonStyleLogic.edge(of: face)

        #expect(isClose(edge.red, 0.8 * 0.7))
        #expect(isClose(edge.green, 0.4 * 0.7))
        #expect(isClose(edge.blue, 0.2 * 0.7))
    }

    @Test func theEdgeKeepsTheOpacityOfTheFace() {
        let face = Color.Resolved(colorSpace: .sRGB, red: 0.2, green: 0.6, blue: 0.9, opacity: 0.5)

        let edge = DepthPushButtonStyleLogic.edge(of: face)

        #expect(isClose(edge.opacity, 0.5))
    }

    @Test func aWhiteFaceGetsAGreyEdgeRatherThanBlack() {
        let face = Color.Resolved(colorSpace: .sRGB, red: 1, green: 1, blue: 1)

        let edge = DepthPushButtonStyleLogic.edge(of: face)

        #expect(isClose(edge.red, 0.7))
        #expect(edge.red == edge.green && edge.green == edge.blue)
    }

    // MARK: - Travel

    @Test func aPressTravelsTheWholeDepth() {
        let travel = DepthPushButtonStyleLogic.travel(depth: 6, isDown: true, isEnabled: true, reduceMotion: false)

        #expect(travel == 6)
    }

    @Test func aReleasedButtonSitsOnTop() {
        let travel = DepthPushButtonStyleLogic.travel(depth: 6, isDown: false, isEnabled: true, reduceMotion: false)

        #expect(travel == 0)
    }

    @Test(arguments: [true, false])
    func aDisabledButtonSitsFlatWhetherPressedOrNot(isDown: Bool) {
        let travel = DepthPushButtonStyleLogic.travel(depth: 6, isDown: isDown, isEnabled: false, reduceMotion: false)

        #expect(travel == 6)
    }

    @Test func reduceMotionKeepsAPressedFaceInPlace() {
        let travel = DepthPushButtonStyleLogic.travel(depth: 6, isDown: true, isEnabled: true, reduceMotion: true)

        #expect(travel == 0)
    }

    @Test func aNegativeDepthIsTreatedAsNoDepth() {
        let travel = DepthPushButtonStyleLogic.travel(depth: -4, isDown: true, isEnabled: true, reduceMotion: false)

        #expect(travel == 0)
    }

    // MARK: - Label

    @Test(arguments: [Color.yellow, .white, Color(red: 0.8, green: 0.9, blue: 1)])
    func aLightFaceGetsABlackLabel(face: Color) {
        let label = DepthPushButtonStyleContrastingForeground(background: face).resolve(in: EnvironmentValues())

        #expect(label == .black)
    }

    @Test(arguments: [Color.indigo, .red, .black])
    func aDarkOrSaturatedFaceGetsAWhiteLabel(face: Color) {
        let label = DepthPushButtonStyleContrastingForeground(background: face).resolve(in: EnvironmentValues())

        #expect(label == .white)
    }
}
