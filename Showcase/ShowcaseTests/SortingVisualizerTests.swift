// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct SortingVisualizerTests {
    private struct SeededGenerator: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var value = state
            value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
            value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
            return value ^ (value >> 31)
        }
    }

    private static let inputs: [[Int]] = [
        [7, 3, 12, 1, 9, 4, 15, 2, 11, 6, 14, 5, 10, 8, 13],
        Array(1...12),
        Array((1...12).reversed()),
        [4, 2, 4, 1, 2, 4, 1, 3, 3, 2],
        [5, 5, 5, 5, 5],
        [2, 1],
    ]

    private static let cases = SortingVisualizerAlgorithm.allCases.flatMap { algorithm in
        inputs.map { (algorithm, $0) }
    }

    private func replay(_ steps: [SortingVisualizerStep], on values: [Int]) -> [Int] {
        var values = values
        for case .swap(let first, let second) in steps {
            values.swapAt(first, second)
        }
        return values
    }

    private func finished(_ values: [Int], with algorithm: SortingVisualizerAlgorithm) -> SortingVisualizerRun {
        var run = SortingVisualizerRun(values: values, algorithm: algorithm)
        while !run.isFinished {
            run.advance()
        }
        return run
    }

    @Test(arguments: cases)
    func everyAlgorithmEndsSorted(algorithm: SortingVisualizerAlgorithm, values: [Int]) {
        let steps = algorithm.steps(for: values)

        #expect(replay(steps, on: values) == values.sorted())
    }

    @Test(arguments: cases)
    func everyBarIsMarkedSortedExactlyOnce(algorithm: SortingVisualizerAlgorithm, values: [Int]) {
        let marked = algorithm.steps(for: values).compactMap { step -> Int? in
            guard case .markSorted(let index) = step else { return nil }
            return index
        }

        #expect(marked.sorted() == Array(values.indices))
    }

    @Test(arguments: cases)
    func stepsOnlyTouchBarsThatExist(algorithm: SortingVisualizerAlgorithm, values: [Int]) {
        let indices = algorithm.steps(for: values).flatMap { step -> [Int] in
            switch step {
            case .compare(let first, let second), .swap(let first, let second): [first, second]
            case .markSorted(let index): [index]
            }
        }

        #expect(indices.allSatisfy(values.indices.contains))
    }

    @Test(arguments: [SortingVisualizerAlgorithm.bubble, .selection, .quick], inputs)
    func aBarMarkedSortedAlreadyHoldsItsFinalValue(algorithm: SortingVisualizerAlgorithm, values: [Int]) {
        var current = values
        let target = values.sorted()

        for step in algorithm.steps(for: values) {
            switch step {
            case .swap(let first, let second): current.swapAt(first, second)
            case .markSorted(let index): #expect(current[index] == target[index])
            case .compare: break
            }
        }
    }

    @Test(arguments: SortingVisualizerAlgorithm.allCases)
    func theSameValuesGiveTheSameSteps(algorithm: SortingVisualizerAlgorithm) {
        let values = Self.inputs[0]

        #expect(algorithm.steps(for: values) == algorithm.steps(for: values))
    }

    @Test(arguments: cases)
    func playingARunGivesTheResultOfItsSteps(algorithm: SortingVisualizerAlgorithm, values: [Int]) {
        let steps = algorithm.steps(for: values)

        let run = finished(values, with: algorithm)

        #expect(run.values == replay(steps, on: values))
        #expect(run.sorted == Set(values.indices))
        #expect(run.highlighted.isEmpty)
        #expect(run.comparisons == steps.filter { if case .compare = $0 { true } else { false } }.count)
        #expect(run.swaps == steps.filter { if case .swap = $0 { true } else { false } }.count)
    }

    @Test func bubbleSortStopsAfterOnePassOverSortedValues() {
        let run = finished(Array(1...8), with: .bubble)

        #expect(run.comparisons == 7)
        #expect(run.swaps == 0)
    }

    @Test func swapsMoveTheBarsAndNotJustTheirValues() {
        var run = SortingVisualizerRun(values: [2, 1], algorithm: .bubble)
        let ids = run.bars.map(\.id)

        run.advance()
        run.advance()

        #expect(run.bars.map(\.id) == ids.reversed())
        #expect(run.values == [1, 2])
    }

    @Test func aStepHighlightsTheBarsItCompares() {
        var run = SortingVisualizerRun(values: [3, 1, 2], algorithm: .selection)

        run.advance()

        #expect(run.highlighted == [0, 1])
        #expect(run.comparisons == 1)
        #expect(run.swaps == 0)
    }

    @Test func advancingAFinishedRunChangesNothing() {
        var run = finished([3, 1, 2], with: .quick)
        let before = run

        run.advance()

        #expect(run == before)
    }

    @Test func noValuesOrOneValueAreSortedFromTheStart() {
        let empty = SortingVisualizerRun(values: [], algorithm: .quick)
        let single = SortingVisualizerRun(values: [4], algorithm: .insertion)

        #expect(empty.isFinished)
        #expect(single.isFinished)
        #expect(single.sorted == [0])
    }

    @Test func shufflingKeepsTheValuesAndStartsOver() {
        var generator = SeededGenerator(state: 3)
        var run = finished([5, 1, 4, 2, 3], with: .insertion)

        run.shuffle(using: &generator)

        #expect(run.values.sorted() == [1, 2, 3, 4, 5])
        #expect(run.values != [1, 2, 3, 4, 5])
        #expect(run.comparisons == 0)
        #expect(!run.isFinished)
        #expect(run.algorithm == .insertion)
    }

    @Test func restartingWithAnotherAlgorithmSortsTheSameStartingValues() {
        var run = SortingVisualizerRun(values: [5, 1, 4, 2, 3], algorithm: .bubble)
        run.advance()
        run.advance()

        let restarted = run.restarted(with: .quick)

        #expect(restarted.values == [5, 1, 4, 2, 3])
        #expect(restarted.algorithm == .quick)
        #expect(restarted.comparisons == 0)
    }

    @Test func aRandomRunHoldsEveryHeightOnce() {
        var generator = SeededGenerator(state: 9)

        let run = SortingVisualizerRun(count: 16, algorithm: .bubble, using: &generator)

        #expect(run.values.sorted() == Array(1...16))
        #expect(run.values != Array(1...16))
    }
}
