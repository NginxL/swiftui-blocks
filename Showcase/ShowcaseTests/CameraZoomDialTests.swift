// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct CameraZoomDialTests {
    private let lenses = [0.5, 1, 2, 5]
    private let range = 0.5...5.0
    private let english = Locale(identifier: "en_US")

    @Test func equalDragsMultiplyTheZoomByEqualAmounts() {
        #expect(CameraZoomDialLogic.factor(from: 1, offset: 80, pointsPerDoubling: 80, in: 0.5...10) == 2)
        #expect(CameraZoomDialLogic.factor(from: 1, offset: 160, pointsPerDoubling: 80, in: 0.5...10) == 4)
        #expect(CameraZoomDialLogic.factor(from: 2, offset: -80, pointsPerDoubling: 80, in: 0.5...10) == 1)
        #expect(CameraZoomDialLogic.factor(from: 3, offset: 0, pointsPerDoubling: 80, in: 0.5...10) == 3)
    }

    @Test func aDragStopsAtTheEndsOfTheRange() {
        #expect(CameraZoomDialLogic.factor(from: 1, offset: 1000, pointsPerDoubling: 80, in: range) == 5)
        #expect(CameraZoomDialLogic.factor(from: 1, offset: -1000, pointsPerDoubling: 80, in: range) == 0.5)
    }

    @Test func aBrokenInputFallsBackToTheLowerEnd() {
        #expect(CameraZoomDialLogic.clamped(.nan, to: range) == 0.5)
        #expect(CameraZoomDialLogic.clamped(-2, to: range) == 0.5)
        #expect(CameraZoomDialLogic.factor(from: 0, offset: 40, pointsPerDoubling: 80, in: range) == 0.5)
        #expect(CameraZoomDialLogic.factor(from: 2, offset: 40, pointsPerDoubling: 0, in: range) == 2)
    }

    @Test func aFactorNearAStopSnapsToIt() {
        #expect(CameraZoomDialLogic.snapped(1.97, to: lenses) == 2)
        #expect(CameraZoomDialLogic.snapped(5.1, to: lenses) == 5)
        #expect(CameraZoomDialLogic.snapped(0.49, to: lenses) == 0.5)
    }

    @Test func aFactorBetweenStopsIsLeftAlone() {
        #expect(CameraZoomDialLogic.snapped(1.5, to: lenses) == 1.5)
        #expect(CameraZoomDialLogic.snapped(2.3, to: lenses) == 2.3)
        #expect(CameraZoomDialLogic.snapped(3, to: []) == 3)
    }

    @Test func aLensOrASnapPastTheEndOfANarrowerRangeStopsAtThatEnd() {
        let narrow = 1.0...3.0
        let short = 0.5...4.9

        #expect(CameraZoomDialLogic.clamped(5, to: narrow) == 3)
        #expect(CameraZoomDialLogic.clamped(0.5, to: narrow) == 1)
        #expect(CameraZoomDialLogic.snapped(4.9, to: lenses) == 5)
        #expect(CameraZoomDialLogic.clamped(CameraZoomDialLogic.snapped(4.9, to: lenses), to: short) == 4.9)
    }

    @Test func reachingOrPassingAStopCountsAsCrossingIt() {
        #expect(CameraZoomDialLogic.crossesStop(from: 1.8, to: 2, stops: lenses))
        #expect(CameraZoomDialLogic.crossesStop(from: 1.5, to: 3, stops: lenses))
        #expect(CameraZoomDialLogic.crossesStop(from: 3, to: 1.5, stops: lenses))
    }

    @Test func leavingAStopOrMovingBetweenStopsIsNotACrossing() {
        #expect(!CameraZoomDialLogic.crossesStop(from: 2, to: 2.2, stops: lenses))
        #expect(!CameraZoomDialLogic.crossesStop(from: 2.2, to: 3, stops: lenses))
        #expect(!CameraZoomDialLogic.crossesStop(from: 2, to: 2, stops: lenses))
    }

    @Test func theActiveLensIsTheNearestOnTheLogarithmicScale() {
        #expect(CameraZoomDialLogic.activeLens(for: 1, in: lenses) == 1)
        #expect(CameraZoomDialLogic.activeLens(for: 1.3, in: lenses) == 1)
        #expect(CameraZoomDialLogic.activeLens(for: 1.5, in: lenses) == 2)
        #expect(CameraZoomDialLogic.activeLens(for: 3, in: lenses) == 2)
        #expect(CameraZoomDialLogic.activeLens(for: 3.3, in: lenses) == 5)
        #expect(CameraZoomDialLogic.activeLens(for: 0.6, in: lenses) == 0.5)
    }

    @Test func theActiveLensAtTheEdgesAndHalfwayIsTheSmallerOne() {
        #expect(CameraZoomDialLogic.activeLens(for: 2.squareRoot(), in: lenses) == 1)
        #expect(CameraZoomDialLogic.activeLens(for: 0.1, in: lenses) == 0.5)
        #expect(CameraZoomDialLogic.activeLens(for: 20, in: lenses) == 5)
        #expect(CameraZoomDialLogic.activeLens(for: 2, in: []) == nil)
    }

    @Test func theBoundsDefaultToTheSmallestAndTheLargestLens() {
        #expect(CameraZoomDialLogic.bounds(lenses: [2, 0.5, 5, 1], range: nil) == 0.5...5)
        #expect(CameraZoomDialLogic.bounds(lenses: lenses, range: 0.5...10) == 0.5...10)
        #expect(CameraZoomDialLogic.bounds(lenses: [], range: nil) == 1...1)
        #expect(CameraZoomDialLogic.bounds(lenses: [-1, 0], range: nil) == 1...1)
    }

    @Test func aVoiceOverStepMovesAQuarterOfADoublingAndStopsAtEachLens() {
        #expect(CameraZoomDialLogic.nudged(1, up: true, stops: lenses, in: range) == pow(2, 0.25))
        #expect(CameraZoomDialLogic.nudged(4.5, up: true, stops: lenses, in: range) == 5)
        #expect(CameraZoomDialLogic.nudged(2.2, up: false, stops: lenses, in: range) == 2)
        #expect(CameraZoomDialLogic.nudged(5, up: true, stops: lenses, in: range) == 5)
        #expect(CameraZoomDialLogic.nudged(0.5, up: false, stops: lenses, in: range) == 0.5)
    }

    @Test func aTickADoublingAwaySitsOneDoublingOfDragAlongTheArc() {
        #expect(CameraZoomDialLogic.angle(of: 4, at: 2, pointsPerDoubling: 80, radius: 400) == 0.2)
        #expect(CameraZoomDialLogic.angle(of: 1, at: 2, pointsPerDoubling: 80, radius: 400) == -0.2)
        #expect(CameraZoomDialLogic.radius(chord: 400, sagitta: 100) == 250)
    }

    @Test func theDialShowsTheFactorWithOneDecimal() {
        #expect(CameraZoomDialLogic.readout(for: 1, locale: english) == "1.0×")
        #expect(CameraZoomDialLogic.readout(for: 2.345, locale: english) == "2.3×")
        #expect(CameraZoomDialLogic.readout(for: 2.3, locale: Locale(identifier: "es_ES")) == "2,3×")
    }

    @Test func onlyTheActiveLensShowsTheCurrentFactor() {
        #expect(CameraZoomDialLogic.buttonText(lens: 2, zoom: 2.34, lenses: lenses, locale: english) == "2.3×")
        #expect(CameraZoomDialLogic.buttonText(lens: 1, zoom: 2.34, lenses: lenses, locale: english) == "1")
        #expect(CameraZoomDialLogic.buttonText(lens: 0.5, zoom: 2.34, lenses: lenses, locale: english) == "0.5")
        #expect(CameraZoomDialLogic.buttonText(lens: 1, zoom: 1, lenses: lenses, locale: english) == "1×")
    }
}
