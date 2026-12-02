// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct MoodFlowerPickerTests {
    private let samples = stride(from: -3.0, through: 3.0, by: 0.25).map { $0 }

    @Test func aStepOutsideTheScaleIsClampedToItsEnds() {
        #expect(MoodFlowerPickerLogic.clamped(-7) == -3)
        #expect(MoodFlowerPickerLogic.clamped(2) == 2)
        #expect(MoodFlowerPickerLogic.clamped(12) == 3)
    }

    @Test func aPositionRoundsToTheNearestStepInsideTheScale() {
        #expect(MoodFlowerPickerLogic.step(nearest: 1.4) == 1)
        #expect(MoodFlowerPickerLogic.step(nearest: -1.6) == -2)
        #expect(MoodFlowerPickerLogic.step(nearest: 5.2) == 3)
        #expect(MoodFlowerPickerLogic.step(nearest: -9) == -3)
        #expect(MoodFlowerPickerLogic.step(nearest: .nan) == 0)
    }

    @Test func theTrackRunsFromVeryUnpleasantToVeryPleasant() {
        #expect(MoodFlowerPickerLogic.position(atFraction: 0) == -3)
        #expect(MoodFlowerPickerLogic.position(atFraction: 0.5) == 0)
        #expect(MoodFlowerPickerLogic.position(atFraction: 1) == 3)
        #expect(MoodFlowerPickerLogic.position(atFraction: 1.8) == 3)
        #expect(MoodFlowerPickerLogic.position(atFraction: -0.4) == -3)
        #expect(MoodFlowerPickerLogic.fraction(of: 1.5) == 0.75)
    }

    @Test func everyStepHasItsOwnName() {
        let keys = (-3...3).map { MoodFlowerPickerLogic.title(forStep: $0).key }

        #expect(keys == ["Very Unpleasant", "Unpleasant", "Slightly Unpleasant", "Neutral", "Slightly Pleasant", "Pleasant", "Very Pleasant"])
    }

    @Test func aStepOutsideTheScaleTakesTheNameOfTheNearestEnd() {
        #expect(MoodFlowerPickerLogic.title(forStep: -5).key == "Very Unpleasant")
        #expect(MoodFlowerPickerLogic.title(forStep: 9).key == "Very Pleasant")
    }

    @Test func theFlowerOpensWithMorePetalsAndRounderEdgesAsTheMoodImproves() {
        let forms = samples.map(MoodFlowerPickerLogic.form(at:))

        for (lower, higher) in zip(forms, forms.dropFirst()) {
            #expect(higher.petals > lower.petals)
            #expect(higher.depth < lower.depth)
            #expect(higher.roundness > lower.roundness)
            #expect(higher.openness > lower.openness)
        }
    }

    @Test func everyStepHasAWholeNumberOfPetals() {
        for step in -3...3 {
            let petals = MoodFlowerPickerLogic.form(at: Double(step)).petals

            #expect(petals == petals.rounded())
        }
        #expect(MoodFlowerPickerLogic.form(at: -3).petals == 6)
        #expect(MoodFlowerPickerLogic.form(at: 3).petals == 12)
    }

    @Test func aPositionOutsideTheScaleDrawsTheFlowerAtItsEnd() {
        #expect(MoodFlowerPickerLogic.form(at: -8) == MoodFlowerPickerLogic.form(at: -3))
        #expect(MoodFlowerPickerLogic.form(at: 8) == MoodFlowerPickerLogic.form(at: 3))
    }

    @Test(arguments: [-3.0, -2.5, 0.5, 1.37, 3.0])
    func theOutlineClosesWithoutASeamEvenBetweenPetalCounts(position: Double) {
        let form = MoodFlowerPickerLogic.form(at: position)

        #expect(abs(form.radius(atAngle: 0) - form.radius(atAngle: 2 * .pi)) < 1e-9)
    }

    @Test(arguments: [-2.5, -1.5, -0.5, 0.5, 1.5, 2.5])
    func theOutlineIsTheSameOnBothSidesBetweenSteps(position: Double) {
        let form = MoodFlowerPickerLogic.form(at: position)

        for angle in stride(from: 0.1, through: 7.0, by: 0.37) {
            #expect(abs(form.radius(atAngle: angle) - form.radius(atAngle: -angle)) < 1e-9)
            #expect(abs(form.radius(atAngle: angle, offsetByHalfPetal: true) - form.radius(atAngle: -angle, offsetByHalfPetal: true)) < 1e-9)
        }
    }

    @Test(arguments: -3...3)
    func thePetalsBehindSitBetweenTheTipsAtEveryStep(step: Int) {
        let form = MoodFlowerPickerLogic.form(at: Double(step))
        let halfPetal = Double.pi / form.petals

        for angle in stride(from: 0.0, through: 6.2, by: 0.29) {
            #expect(abs(form.radius(atAngle: angle, offsetByHalfPetal: true) - form.radius(atAngle: angle + halfPetal)) < 1e-9)
        }
    }

    @Test(arguments: [-2.5, -1.5, -0.5, 0.5, 1.5, 2.5])
    func theLowerHalfKeepsWholePetalsBetweenSteps(position: Double) throws {
        let form = MoodFlowerPickerLogic.form(at: position)
        let lowerHalf = (0...3600).map { form.radius(atAngle: .pi / 2 + Double($0) * .pi / 7200) }
        let largest = try #require(lowerHalf.max())

        #expect(largest >= form.openness * 0.995)
    }

    @Test(arguments: [-3.0, -0.6, 2.2, 3.0])
    func petalTipsReachTheOpennessAndValleysNeverGoBelowTheDepth(position: Double) throws {
        let form = MoodFlowerPickerLogic.form(at: position)
        let radii = (0..<720).map { form.radius(atAngle: Double($0) * .pi / 360) }
        let largest = try #require(radii.max())
        let smallest = try #require(radii.min())

        #expect(abs(form.radius(atAngle: 0) - form.openness) < 1e-9)
        #expect(largest <= form.openness + 1e-9)
        #expect(smallest >= form.openness * (1 - form.depth) - 1e-9)
    }

    @Test func theColorTurnsFromVioletThroughBlueToOrange() {
        let hues = samples.map { MoodFlowerPickerLogic.color(at: $0).hue }

        for (lower, higher) in zip(hues, hues.dropFirst()) {
            #expect(higher < lower)
        }
        #expect(MoodFlowerPickerLogic.color(at: -3).hue > 0.7)
        #expect((0.55...0.65).contains(MoodFlowerPickerLogic.color(at: 0).hue))
        #expect(MoodFlowerPickerLogic.color(at: 3).hue < 0.1)
    }

    @Test(arguments: -3...3)
    func theColorHasNoJumpAtAStep(step: Int) {
        let center = MoodFlowerPickerLogic.color(at: Double(step))
        let before = MoodFlowerPickerLogic.color(at: Double(step) - 1e-6)
        let after = MoodFlowerPickerLogic.color(at: Double(step) + 1e-6)

        for neighbour in [before, after] {
            #expect(abs(neighbour.hue - center.hue) < 1e-4)
            #expect(abs(neighbour.saturation - center.saturation) < 1e-4)
            #expect(abs(neighbour.brightness - center.brightness) < 1e-4)
        }
    }

    @Test func aPositionOutsideTheScaleTakesTheColorOfItsEnd() {
        #expect(MoodFlowerPickerLogic.color(at: -6) == MoodFlowerPickerLogic.color(at: -3))
        #expect(MoodFlowerPickerLogic.color(at: 6) == MoodFlowerPickerLogic.color(at: 3))
    }
}
