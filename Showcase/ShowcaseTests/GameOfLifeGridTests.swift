// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct GameOfLifeGridTests {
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

    private func board(columns: Int, rows: Int, living: [(Int, Int)]) -> GameOfLifeGridBoard {
        var board = GameOfLifeGridBoard(columns: columns, rows: rows)
        for (column, row) in living {
            board.setAlive(true, column: column, row: row)
        }
        return board
    }

    private func steps(_ count: Int, _ board: GameOfLifeGridBoard) -> GameOfLifeGridBoard {
        var board = board
        for _ in 0..<count { board.step() }
        return board
    }

    // MARK: - Rules

    @Test(arguments: 0...8)
    func aLivingCellSurvivesOnlyWithTwoOrThreeNeighbours(neighbours: Int) {
        #expect(GameOfLifeGridBoard.isAliveNext(isAlive: true, livingNeighbours: neighbours) == (neighbours == 2 || neighbours == 3))
    }

    @Test(arguments: 0...8)
    func aDeadCellIsBornOnlyWithThreeNeighbours(neighbours: Int) {
        #expect(GameOfLifeGridBoard.isAliveNext(isAlive: false, livingNeighbours: neighbours) == (neighbours == 3))
    }

    @Test func aStepCountsTheGenerationAndThePopulation() {
        let next = steps(1, board(columns: 7, rows: 5, living: [(1, 2), (2, 2), (3, 2)]))

        #expect(next.generation == 1)
        #expect(next.population == 3)
        #expect(next.livingCells == [GameOfLifeGridCell(column: 2, row: 1), GameOfLifeGridCell(column: 2, row: 2), GameOfLifeGridCell(column: 2, row: 3)])
    }

    // MARK: - Patterns

    @Test func aBlockStaysStill() {
        let block = board(columns: 7, rows: 5, living: [(2, 1), (3, 1), (2, 2), (3, 2)])

        #expect(steps(5, block).livingCells == block.livingCells)
    }

    @Test func aBeehiveStaysStill() {
        let beehive = board(columns: 8, rows: 6, living: [(2, 1), (3, 1), (1, 2), (4, 2), (2, 3), (3, 3)])

        #expect(steps(3, beehive).livingCells == beehive.livingCells)
    }

    @Test func aBlinkerHasPeriodTwo() {
        var blinker = GameOfLifeGridBoard(columns: 7, rows: 5)
        blinker.stamp(.blinker)

        #expect(steps(1, blinker).livingCells != blinker.livingCells)
        #expect(steps(2, blinker).livingCells == blinker.livingCells)
    }

    @Test func aPulsarHasPeriodThree() {
        var pulsar = GameOfLifeGridBoard(columns: 17, rows: 19)
        pulsar.stamp(.pulsar)

        #expect(pulsar.population == 48)
        #expect(steps(1, pulsar).livingCells != pulsar.livingCells)
        #expect(steps(2, pulsar).livingCells != pulsar.livingCells)
        #expect(steps(3, pulsar).livingCells == pulsar.livingCells)
    }

    @Test func aGliderMovesOneCellDiagonallyEveryFourGenerations() {
        var glider = GameOfLifeGridBoard(columns: 12, rows: 10)
        glider.stamp(.glider)
        let moved = Set(glider.livingCells.map { GameOfLifeGridCell(column: $0.column + 1, row: $0.row + 1) })

        #expect(Set(steps(4, glider).livingCells) == moved)
        #expect(Set(steps(3, glider).livingCells) != moved)
    }

    @Test func theGliderGunSendsOutAGliderEveryThirtyGenerations() {
        var gun = GameOfLifeGridBoard(columns: 60, rows: 40)
        gun.stamp(.gliderGun)
        let start = Set(gun.livingCells)

        let later = steps(30, gun)

        #expect(gun.population == 36)
        #expect(start.isSubset(of: Set(later.livingCells)))
        #expect(later.population == 41)
    }

    @Test func stampingCentresThePatternAndKeepsTheCellsAlready() {
        var board = board(columns: 9, rows: 7, living: [(0, 0)])

        board.stamp(.glider)

        #expect(Set(board.livingCells) == [
            GameOfLifeGridCell(column: 0, row: 0),
            GameOfLifeGridCell(column: 4, row: 2),
            GameOfLifeGridCell(column: 5, row: 3),
            GameOfLifeGridCell(column: 3, row: 4), GameOfLifeGridCell(column: 4, row: 4), GameOfLifeGridCell(column: 5, row: 4),
        ])
    }

    // MARK: - Edges

    @Test func aCornerCountsTheOppositeCornersAsNeighbours() {
        let board = board(columns: 7, rows: 5, living: [(6, 4), (6, 0), (0, 4)])

        #expect(board.livingNeighbours(column: 0, row: 0) == 3)
        #expect(board.livingNeighbours(column: 6, row: 4) == 2)
    }

    @Test func cellsOutsideTheBoardWrapAround() {
        var board = GameOfLifeGridBoard(columns: 7, rows: 5)

        board.setAlive(true, column: -1, row: 5)
        board.toggle(column: 14, row: -10)

        #expect(board.isAlive(column: 6, row: 0))
        #expect(board.isAlive(column: 0, row: 0))
        #expect(board.population == 2)
    }

    @Test func aBlinkerAcrossTheEdgeStillBlinks() {
        let blinker = board(columns: 7, rows: 5, living: [(6, 2), (0, 2), (1, 2)])

        #expect(Set(steps(1, blinker).livingCells) == [GameOfLifeGridCell(column: 0, row: 1), GameOfLifeGridCell(column: 0, row: 2), GameOfLifeGridCell(column: 0, row: 3)])
        #expect(steps(2, blinker).livingCells == blinker.livingCells)
    }

    @Test func aGliderGoesAroundTheBoardAndComesBack() {
        var glider = GameOfLifeGridBoard(columns: 8, rows: 8)
        glider.stamp(.glider)

        #expect(steps(32, glider).livingCells == glider.livingCells)
        #expect(steps(32, glider).population == 5)
    }

    // MARK: - Editing

    @Test func aLineOfCellsHasNoGapsBetweenItsEnds() {
        let start = GameOfLifeGridCell(column: 1, row: 2)
        let end = GameOfLifeGridCell(column: 31, row: 2)

        let line = start.line(to: end)

        #expect(line == (1...31).map { GameOfLifeGridCell(column: $0, row: 2) })
    }

    @Test func aSteepLineTouchesEveryRowOnce() {
        let start = GameOfLifeGridCell(column: 5, row: 9)
        let end = GameOfLifeGridCell(column: 3, row: 2)

        let line = start.line(to: end)

        #expect(line.first == start)
        #expect(line.last == end)
        #expect(line.map { $0.row } == Array((2...9).reversed()))
        #expect(zip(line, line.dropFirst()).allSatisfy { abs($0.column - $1.column) <= 1 && abs($0.row - $1.row) == 1 })
    }

    @Test func aLineFromACellToItselfIsThatCell() {
        let cell = GameOfLifeGridCell(column: 4, row: 4)

        #expect(cell.line(to: cell) == [cell])
    }

    @Test func clearingEmptiesTheBoardAndStartsTheCountAgain() {
        var board = steps(3, board(columns: 7, rows: 5, living: [(1, 2), (2, 2), (3, 2)]))

        board.clear()

        #expect(board.population == 0)
        #expect(board.generation == 0)
        #expect(board.isEmpty)
    }

    @Test func randomFillsAboutTheDensityAskedForTheSameWayWithTheSameGenerator() {
        var first = GameOfLifeGridBoard(columns: 40, rows: 30)
        var second = GameOfLifeGridBoard(columns: 40, rows: 30)
        var generator = SeededGenerator(state: 3)
        var twin = SeededGenerator(state: 3)

        first.randomize(density: 0.25, using: &generator)
        second.randomize(density: 0.25, using: &twin)

        #expect(first == second)
        #expect((240...360).contains(first.population))
        #expect(first.generation == 0)
    }

    @Test func aBoardHasAtLeastOneCell() {
        let board = GameOfLifeGridBoard(columns: 0, rows: -3)

        #expect(board.columns == 1)
        #expect(board.rows == 1)
    }
}
