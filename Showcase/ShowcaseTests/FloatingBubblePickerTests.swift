// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct FloatingBubblePickerTests {
    private let size = CGSize(width: 360, height: 560)
    private let radii: [CGFloat] = [44, 52, 38, 47, 41, 56, 44, 39, 50, 43, 46, 40, 53, 42, 45]

    private func expectSeparatedAndInside(_ simulation: FloatingBubblePickerSimulation, radii: [CGFloat]) {
        let positions = simulation.positions
        #expect(positions.count == radii.count)
        for i in positions.indices {
            #expect(positions[i].x >= radii[i] - 0.5 && positions[i].x <= size.width - radii[i] + 0.5)
            #expect(positions[i].y >= radii[i] - 0.5 && positions[i].y <= size.height - radii[i] + 0.5)
            for j in positions.indices where j > i {
                let distance = hypot(positions[j].x - positions[i].x, positions[j].y - positions[i].y)
                #expect(distance >= radii[i] + radii[j] - 0.5)
            }
        }
    }

    // MARK: - Simulation

    @Test(arguments: [false, true])
    func steppedBubblesNeverOverlapAndStayInside(drifts: Bool) {
        var simulation = FloatingBubblePickerSimulation()

        for frame in 0..<600 {
            simulation.step(by: 1.0 / 60.0, at: Double(frame) / 60.0, radii: radii, in: size, drifts: drifts)
        }

        expectSeparatedAndInside(simulation, radii: radii)
    }

    @Test func aGrowingBubblePushesItsNeighboursAside() {
        var simulation = FloatingBubblePickerSimulation()
        simulation.settle(radii: radii, in: size)
        var grown = radii
        grown[0] *= FloatingBubblePickerLogic.selectedGrowth
        grown[5] *= FloatingBubblePickerLogic.selectedGrowth

        for frame in 0..<300 {
            simulation.step(by: 1.0 / 60.0, at: Double(frame) / 60.0, radii: grown, in: size, drifts: true)
        }

        #expect(abs(simulation.radii[0] - grown[0]) < 0.5)
        expectSeparatedAndInside(simulation, radii: grown)
    }

    @Test func settlingArrangesTheBubblesWithoutOverlap() {
        var simulation = FloatingBubblePickerSimulation()

        simulation.settle(radii: radii, in: size)

        expectSeparatedAndInside(simulation, radii: radii)
    }

    @Test func aLongPauseDoesNotThrowTheBubblesOut() {
        var simulation = FloatingBubblePickerSimulation()
        simulation.settle(radii: radii, in: size)

        simulation.step(by: 5, at: 5, radii: radii, in: size, drifts: true)

        expectSeparatedAndInside(simulation, radii: radii)
    }

    @Test func aNewListOfBubblesIsArrangedAgain() {
        var simulation = FloatingBubblePickerSimulation()
        simulation.settle(radii: radii, in: size)
        let fewer = Array(radii.prefix(6))

        simulation.settle(radii: fewer, in: size)

        #expect(simulation.radii == fewer)
        expectSeparatedAndInside(simulation, radii: fewer)
    }

    // MARK: - Radius

    @Test func aSelectedBubbleIsLarger() {
        let resting = FloatingBubblePickerLogic.radius(base: 40, scale: 1, isSelected: false)
        let selected = FloatingBubblePickerLogic.radius(base: 40, scale: 1, isSelected: true)

        #expect(resting == 40)
        #expect(selected == 40 * FloatingBubblePickerLogic.selectedGrowth)
    }

    @Test(arguments: [(CGFloat(0.1), CGFloat(24)), (1.2, 48), (5, 64)])
    func theScaleOfABubbleIsClamped(scale: CGFloat, expected: CGFloat) {
        #expect(FloatingBubblePickerLogic.radius(base: 40, scale: scale, isSelected: false) == expected)
    }

    @Test func bubblesThatFitKeepTheirSize() {
        #expect(FloatingBubblePickerLogic.fittingScale(for: [30, 30, 30], in: size) == 1)
    }

    @Test func bubblesThatDoNotFitShrinkToTheDensity() {
        let large = radii.map { $0 * 2 }

        let scale = FloatingBubblePickerLogic.fittingScale(for: large, in: size)

        let area = large.reduce(0) { $0 + .pi * pow($1 * scale, 2) }
        #expect(scale < 1)
        #expect(abs(area - size.width * size.height * FloatingBubblePickerLogic.density) < 1)
    }

    @Test func anEmptyFieldDoesNotScale() {
        #expect(FloatingBubblePickerLogic.fittingScale(for: radii, in: .zero) == 1)
    }

    @Test func aFieldOfTheMinimumHeightKeepsTheBubblesAtTheirSize() {
        let large = radii.map { $0 * 2.5 }

        let height = FloatingBubblePickerLogic.minimumHeight(for: large, width: size.width)

        #expect(height > size.height)
        let scale = FloatingBubblePickerLogic.fittingScale(for: large, in: CGSize(width: size.width, height: height))
        #expect(abs(scale - 1) < 0.0001)
    }

    @Test func aFieldWithNoWidthAsksForNoHeight() {
        #expect(FloatingBubblePickerLogic.minimumHeight(for: radii, width: 0) == 0)
    }

    @Test func theWidestBubbleIsCappedToTheWidth() {
        let large: [CGFloat] = [120, 220, 150]

        let scale = FloatingBubblePickerLogic.widthScale(for: large, width: size.width)

        #expect(abs(2 * 220 * scale - size.width * FloatingBubblePickerLogic.widestShare) < 0.0001)
        #expect(FloatingBubblePickerLogic.widthScale(for: radii, width: size.width) == 1)
    }

    @Test func settlingATallNarrowFieldOfLargeBubblesLeavesNoOverlap() {
        let large = radii.map { $0 * 2.4 }
        let width: CGFloat = 362
        let tall = CGSize(width: width, height: FloatingBubblePickerLogic.minimumHeight(for: large, width: width))
        var simulation = FloatingBubblePickerSimulation()

        simulation.settle(radii: large, in: tall)

        let positions = simulation.positions
        #expect(positions.count == large.count)
        for i in positions.indices {
            #expect(positions[i].x >= large[i] - 0.5 && positions[i].x <= tall.width - large[i] + 0.5)
            #expect(positions[i].y >= large[i] - 0.5 && positions[i].y <= tall.height - large[i] + 0.5)
            for j in positions.indices where j > i {
                #expect(hypot(positions[j].x - positions[i].x, positions[j].y - positions[i].y) >= large[i] + large[j] - 0.5)
            }
        }
    }

    // MARK: - Selection

    @Test func togglingAddsThenRemoves() {
        let once = FloatingBubblePickerLogic.toggling("music", in: ["travel"])
        let twice = FloatingBubblePickerLogic.toggling("music", in: once)

        #expect(once == ["travel", "music"])
        #expect(twice == ["travel"])
    }

    @Test(arguments: [(0, 3), (2, 1), (3, 0), (5, 0)])
    func remainingCountsDownToTheMinimum(count: Int, expected: Int) {
        #expect(FloatingBubblePickerLogic.remaining(count: count, minimum: 3) == expected)
    }
}
