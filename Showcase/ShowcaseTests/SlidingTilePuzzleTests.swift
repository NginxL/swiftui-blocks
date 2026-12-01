// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct SlidingTilePuzzleTests {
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

    private static let threeByThree = [
        1, 2, 3,
        4, 0, 5,
        7, 8, 6,
    ]

    private func walked(size: Int, steps: Int, seed: UInt64) throws -> SlidingTilePuzzleBoard {
        var generator = SeededGenerator(state: seed)
        var tiles = SlidingTilePuzzleBoard(size: size).tiles
        for _ in 0..<steps {
            let gap = try #require(tiles.firstIndex(of: 0))
            let neighbours = [gap - size, gap + size, gap - 1, gap + 1].filter { index in
                tiles.indices.contains(index) && (index / size == gap / size || index % size == gap % size)
            }
            tiles.swapAt(gap, try #require(neighbours.randomElement(using: &generator)))
        }
        return SlidingTilePuzzleBoard(size: size, tiles: tiles)
    }

    // MARK: - Moves

    @Test func onlyTilesInTheRowOrColumnOfTheGapCanMove() {
        let board = SlidingTilePuzzleBoard(size: 3, tiles: Self.threeByThree)

        #expect(board.direction(of: 2) == .down)
        #expect(board.direction(of: 8) == .up)
        #expect(board.direction(of: 4) == .right)
        #expect(board.direction(of: 5) == .left)
        #expect(board.direction(of: 1) == nil)
        #expect(board.direction(of: 6) == nil)
        #expect(board.direction(of: 0) == nil)
    }

    @Test func aTileAtTheEndOfTheRowAboveIsNotNextToAGapThatStartsARow() {
        let board = SlidingTilePuzzleBoard(size: 3, tiles: [
            1, 2, 3,
            0, 4, 5,
            7, 8, 6,
        ])

        #expect(board.direction(of: 3) == nil)
        #expect(board.direction(of: 5) == .left)
    }

    @Test func movingATileNextToTheGapSwapsThem() {
        var board = SlidingTilePuzzleBoard(size: 3, tiles: Self.threeByThree)

        #expect(board.move(5) == 1)
        #expect(board.tiles == [1, 2, 3, 4, 5, 0, 7, 8, 6])
        #expect(board.moves == 1)
    }

    @Test func slidingARowRightMovesEveryTileBeforeTheGap() {
        var board = SlidingTilePuzzleBoard(size: 4, tiles: [1, 2, 3, 0] + Array(4...15))

        #expect(board.direction(of: 1) == .right)
        #expect(board.move(1) == 3)
        #expect(board.tiles == Array(0...15))
    }

    @Test func slidingARowOfThreeCountsThreeMoves() {
        var board = SlidingTilePuzzleBoard(size: 4, tiles: [
            1, 2, 3, 4,
            5, 6, 7, 8,
            9, 10, 11, 12,
            0, 13, 14, 15,
        ])

        #expect(board.move(15) == 3)
        #expect(board.tiles == Array(1...15) + [0])
        #expect(board.moves == 3)
    }

    @Test func slidingAColumnUpMovesEveryTileBelowTheGap() {
        var board = SlidingTilePuzzleBoard(size: 3, tiles: [
            1, 0, 3,
            4, 2, 6,
            7, 5, 8,
        ])

        #expect(board.move(5) == 2)
        #expect(board.tiles == [1, 2, 3, 4, 5, 6, 7, 0, 8])
    }

    @Test func slidingAColumnDownMovesEveryTileAboveTheGap() {
        var board = SlidingTilePuzzleBoard(size: 3, tiles: [
            1, 2, 3,
            4, 5, 6,
            7, 0, 8,
        ])

        #expect(board.direction(of: 2) == .down)
        #expect(board.move(2) == 2)
        #expect(board.tiles == [1, 0, 3, 4, 2, 6, 7, 5, 8])
    }

    @Test func aTileOffTheLineOrTheGapDoesNotMove() {
        var board = SlidingTilePuzzleBoard(size: 3, tiles: Self.threeByThree)

        #expect(board.move(1) == 0)
        #expect(board.move(0) == 0)
        #expect(board.tiles == Self.threeByThree)
        #expect(board.moves == 0)
    }

    @Test func theClockStartsWithTheFirstMoveAndStopsWhenSolved() {
        var board = SlidingTilePuzzleBoard(size: 3, tiles: [1, 2, 3, 4, 5, 6, 7, 0, 8])
        let start = Date(timeIntervalSinceReferenceDate: 100)

        #expect(board.startDate == nil)
        _ = board.move(8, at: start)

        #expect(board.isSolved)
        #expect(board.startDate == start)
        #expect(board.solvedDate == start)
    }

    @Test func theClockKeepsItsFirstDateAcrossMoves() {
        var board = SlidingTilePuzzleBoard(size: 3, tiles: Self.threeByThree)
        let first = Date(timeIntervalSinceReferenceDate: 100)
        let second = Date(timeIntervalSinceReferenceDate: 130)

        _ = board.move(5, at: first)
        _ = board.move(6, at: second)

        #expect(board.startDate == first)
        #expect(board.solvedDate == second)
        #expect(board.moves == 2)
    }

    @Test func aSolvedBoardIgnoresTaps() {
        var board = SlidingTilePuzzleBoard(size: 4)

        #expect(board.direction(of: 15) == nil)
        #expect(board.move(15) == 0)
        #expect(board.isSolved)
    }

    // MARK: - Solved and solvable

    @Test(arguments: [3, 4])
    func aNewBoardIsSolved(size: Int) {
        let board = SlidingTilePuzzleBoard(size: size)

        #expect(board.tiles == Array(1..<(size * size)) + [0])
        #expect(board.isSolved)
        #expect(board.isSolvable)
    }

    @Test func aBoardWithTheGapElsewhereIsNotSolved() {
        #expect(!SlidingTilePuzzleBoard(size: 3, tiles: Self.threeByThree).isSolved)
        #expect(!SlidingTilePuzzleBoard(size: 3, tiles: [0, 1, 2, 3, 4, 5, 6, 7, 8]).isSolved)
    }

    @Test(arguments: [2, 3, 4], [1, 2, 3, 4, 5])
    func everyBoardReachedByMovesIsSolvableAndASwapMakesItUnsolvable(size: Int, seed: UInt64) throws {
        let board = try walked(size: size, steps: 60, seed: seed)
        var tiles = board.tiles
        let numbered = tiles.indices.filter { tiles[$0] != 0 }
        tiles.swapAt(numbered[0], numbered[1])

        #expect(board.isSolvable)
        #expect(!SlidingTilePuzzleBoard(size: size, tiles: tiles).isSolvable)
    }

    @Test func swappingFourteenAndFifteenCannotBeSolved() {
        let board = SlidingTilePuzzleBoard(size: 4, tiles: Array(1...13) + [15, 14, 0])

        #expect(!board.isSolvable)
    }

    @Test func swappingSevenAndEightCannotBeSolved() {
        let board = SlidingTilePuzzleBoard(size: 3, tiles: [1, 2, 3, 4, 5, 6, 8, 7, 0])

        #expect(!board.isSolvable)
    }

    // MARK: - Shuffle

    @Test(arguments: [2, 3, 4])
    func aShuffleIsAlwaysSolvableAndNeverSolved(size: Int) {
        for seed in UInt64(0)..<300 {
            var generator = SeededGenerator(state: seed)
            let board = SlidingTilePuzzleBoard.shuffled(size: size, using: &generator)

            #expect(board.tiles.sorted() == Array(0..<(size * size)))
            #expect(board.isSolvable)
            #expect(!board.isSolved)
            #expect(board.moves == 0)
            #expect(board.startDate == nil)
        }
    }

    @Test func theSameGeneratorGivesTheSameShuffle() {
        var first = SeededGenerator(state: 9)
        var second = SeededGenerator(state: 9)

        #expect(SlidingTilePuzzleBoard.shuffled(size: 4, using: &first) == SlidingTilePuzzleBoard.shuffled(size: 4, using: &second))
    }

    // MARK: - Positions

    @Test func positionsCountRowsAndColumnsFromTheTopLeft() throws {
        let board = SlidingTilePuzzleBoard(size: 3, tiles: Self.threeByThree)
        let five = try #require(board.position(of: 5))
        let gap = try #require(board.position(of: 0))

        #expect(five == SlidingTilePuzzleBoard.Position(row: 1, column: 2))
        #expect(gap == SlidingTilePuzzleBoard.Position(row: 1, column: 1))
        #expect(board.position(of: 9) == nil)
    }
}
