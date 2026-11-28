// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct RotaryKnobTests {
    private let size = CGSize(width: 200, height: 200)

    @Test func aTouchAngleIsMeasuredClockwiseFromTwelve() throws {
        #expect(try #require(RotaryKnobLogic.angle(of: CGPoint(x: 100, y: 0), in: size)) == 0)
        #expect(try #require(RotaryKnobLogic.angle(of: CGPoint(x: 200, y: 100), in: size)) == 90)
        #expect(try #require(RotaryKnobLogic.angle(of: CGPoint(x: 0, y: 100), in: size)) == -90)
        #expect(try #require(RotaryKnobLogic.angle(of: CGPoint(x: 100, y: 200), in: size)) == 180)
    }

    @Test func aTouchOnTheCenterHasNoAngle() {
        #expect(RotaryKnobLogic.angle(of: CGPoint(x: 100, y: 100), in: size) == nil)
        #expect(RotaryKnobLogic.angle(of: CGPoint(x: 104, y: 103), in: size) == nil)
    }

    @Test func theSweepRunsFromSevenToFiveOnAClock() {
        #expect(RotaryKnobLogic.value(atAngle: -150, in: 0...10, step: nil) == 0)
        #expect(abs(RotaryKnobLogic.value(atAngle: -90, in: 0...10, step: nil) - 2) < 0.0001)
        #expect(RotaryKnobLogic.value(atAngle: 0, in: 0...10, step: nil) == 5)
        #expect(abs(RotaryKnobLogic.value(atAngle: 90, in: 0...10, step: nil) - 8) < 0.0001)
        #expect(RotaryKnobLogic.value(atAngle: 150, in: 0...10, step: nil) == 10)
    }

    @Test func anglesPastTheEndsClampWithoutWrapping() {
        #expect(RotaryKnobLogic.value(atAngle: 170, in: -12...12, step: nil) == 12)
        #expect(RotaryKnobLogic.value(atAngle: 400, in: -12...12, step: nil) == 12)
        #expect(RotaryKnobLogic.value(atAngle: -170, in: -12...12, step: nil) == -12)
        #expect(RotaryKnobLogic.value(atAngle: -400, in: -12...12, step: nil) == -12)
    }

    @Test func valuesSnapToTheNearestDetent() {
        #expect(RotaryKnobLogic.value(atAngle: 10, in: 0...10, step: 1) == 5)
        #expect(RotaryKnobLogic.value(atAngle: 20, in: 0...10, step: 1) == 6)
        #expect(RotaryKnobLogic.snapped(3.3, in: -12...12, step: 0.5) == 3.5)
        #expect(RotaryKnobLogic.snapped(-0.2, in: -12...12, step: 0.5) == 0)
    }

    @Test func detentsCountFromTheLowerEndAndStayInsideTheRange() {
        #expect(RotaryKnobLogic.snapped(4, in: 1...10, step: 2) == 5)
        #expect(RotaryKnobLogic.snapped(10, in: 0...10, step: 3) == 9)
        #expect(RotaryKnobLogic.snapped(50, in: 0...10, step: 3) == 9)
    }

    @Test func theDetentIndexCountsStepsFromTheLowerEnd() {
        #expect(RotaryKnobLogic.detent(of: -12, in: -12...12, step: 0.5) == 0)
        #expect(RotaryKnobLogic.detent(of: 0, in: -12...12, step: 0.5) == 24)
        #expect(RotaryKnobLogic.detent(of: 0.4, in: 0...1, step: nil) == nil)
    }

    @Test func thePointerAngleForAValueStaysInsideTheSweep() {
        #expect(RotaryKnobLogic.angle(for: 0, in: 0...10) == -150)
        #expect(RotaryKnobLogic.angle(for: 5, in: 0...10) == 0)
        #expect(RotaryKnobLogic.angle(for: 10, in: 0...10) == 150)
        #expect(RotaryKnobLogic.angle(for: 99, in: 0...10) == 150)
        #expect(RotaryKnobLogic.angle(for: -99, in: 0...10) == -150)
    }

    @Test func valuesThatMakeNoSenseRestAtTheLowerEnd() {
        #expect(RotaryKnobLogic.angle(for: .nan, in: 0...10) == -150)
        #expect(RotaryKnobLogic.angle(for: 5, in: 5...5) == -150)
        #expect(RotaryKnobLogic.value(atAngle: .nan, in: 0...10, step: nil) == 0)
        #expect(RotaryKnobLogic.value(atAngle: 40, in: 5...5, step: 1) == 5)
    }

    @Test func turningAddsHowFarTheFingerMovedAroundTheCenter() {
        #expect(RotaryKnobLogic.turned(20, from: 30, to: 50) == 40)
        #expect(RotaryKnobLogic.turned(20, from: 50, to: 30) == 0)
    }

    @Test func crossingTheBottomIsASmallStepAndNotAFullTurn() {
        #expect(RotaryKnobLogic.turned(170, from: 170, to: -170) == 190)
        #expect(RotaryKnobLogic.turned(-170, from: -170, to: 170) == -190)
    }

    @Test func draggingThroughTheDeadZoneDoesNotJumpToTheOtherEnd() {
        var angle = 140.0
        var finger = 140.0
        for next in [160.0, 180, -160, -140, -120] {
            angle = RotaryKnobLogic.turned(angle, from: finger, to: next)
            finger = next
        }

        #expect(RotaryKnobLogic.value(atAngle: angle, in: 0...1, step: nil) == 1)
    }

    @Test func comingBackFromPastAnEndPicksThePointerUpUnderTheFinger() {
        var angle = -140.0
        var finger = -140.0
        for next in [-170.0, 170, -170, -140, -120] {
            angle = RotaryKnobLogic.turned(angle, from: finger, to: next)
            finger = next
        }

        #expect(angle == -120)
        #expect(RotaryKnobLogic.value(atAngle: -170, in: 0...1, step: nil) == 0)
    }

    @MainActor
    @Test func theDefaultLabelIsALocalizableText() {
        let knob = RotaryKnob(value: .constant(0))

        #expect(knob.label.key == "Value")
    }
}
