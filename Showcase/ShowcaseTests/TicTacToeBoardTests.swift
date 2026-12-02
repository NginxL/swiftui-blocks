// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct TicTacToeBoardTests {
    private func game(
        _ moves: [Int],
        starter: TicTacToeBoardMark = .cross,
        mode: TicTacToeBoardMode = .twoPlayers
    ) -> TicTacToeBoardGame {
        var game = TicTacToeBoardGame(starter: starter, mode: .twoPlayers)
        for move in moves {
            game.play(move)
        }
        game.mode = mode
        return game
    }

    private func neverLoses(_ game: TicTacToeBoardGame) -> Bool {
        switch game.outcome {
        case .won(let mark, _):
            return mark == game.computerMark
        case .draw:
            return true
        case .playing:
            if game.isComputerTurn {
                var next = game
                guard next.playComputer() != nil else { return false }
                return neverLoses(next)
            }
            return game.cells.indices.filter { game.canPlay($0) }.allSatisfy { cell in
                var next = game
                next.play(cell)
                return neverLoses(next)
            }
        }
    }

    // MARK: - Rules

    @Test(arguments: TicTacToeBoardGame.lines)
    func threeInARowWinsOnEveryLine(line: [Int]) {
        let others = (0..<9).filter { !line.contains($0) }
        let moves = [line[0], others[0], line[1], others[1], line[2]]

        let game = game(moves)

        #expect(game.outcome == .won(.cross, line: line))
        #expect(game.turn == nil)
        #expect(game.crossWins == 1)
    }

    @Test func aFullBoardWithoutALineIsADraw() {
        let game = game([0, 1, 2, 4, 3, 5, 7, 6, 8])

        #expect(game.outcome == .draw)
        #expect(game.draws == 1)
        #expect(game.crossWins == 0 && game.noughtWins == 0)
    }

    @Test func theTurnsAlternateFromTheStarter() {
        var game = TicTacToeBoardGame(starter: .nought, mode: .twoPlayers)

        #expect(game.turn == .nought)
        game.play(0)
        #expect(game.turn == .cross)
        game.play(1)

        #expect(game.turn == .nought)
        #expect(game.cells[0] == .nought && game.cells[1] == .cross)
    }

    @Test func aTakenCellAFinishedGameOrACellOffTheBoardRejectTheMove() {
        var game = game([0, 3, 1, 4])

        let rejected = [game.play(0), game.play(9), game.play(-1)]
        let winning = game.play(2)
        let afterTheEnd = game.play(8)

        #expect(rejected == [false, false, false])
        #expect(winning)
        #expect(!afterTheEnd)
        #expect(game.cells[8] == nil)
        #expect(game.crossWins == 1)
    }

    @Test func aNewRoundClearsTheBoardKeepsTheScoreAndSwapsTheStarter() {
        var game = game([0, 3, 1, 4, 2])

        game.newRound()

        #expect(game.cells.allSatisfy { $0 == nil })
        #expect(game.turn == .nought)
        #expect(game.crossWins == 1)
        game.newRound()
        #expect(game.turn == .cross)
    }

    // MARK: - Opponent

    @Test func thePersonCannotPlayForTheComputer() {
        var game = TicTacToeBoardGame(starter: .nought, mode: .computer)

        let forTheComputer = game.play(0)
        let computerMove = game.playComputer()
        let twice = game.playComputer()
        let afterIt = game.play(0)

        #expect(!forTheComputer)
        #expect(computerMove == 4)
        #expect(twice == nil)
        #expect(afterIt)
        #expect(game.cells[0] == .cross && game.cells[4] == .nought)
    }

    @Test func theOpponentTakesTheFastestWin() {
        let game = game([1, 3, 4, 5], starter: .nought, mode: .computer)

        #expect(game.isComputerTurn)
        #expect(game.bestMove() == 7)
    }

    @Test func theOpponentBlocksALoss() {
        let game = game([0, 4, 1], mode: .computer)

        #expect(game.isComputerTurn)
        #expect(game.bestMove() == 2)
    }

    @Test func theOpponentTakesTheCentreOfAnEmptyBoard() {
        let game = TicTacToeBoardGame(starter: .nought, mode: .computer)

        #expect(game.bestMove() == 4)
    }

    @Test(arguments: [TicTacToeBoardMark.cross, .nought])
    func theOpponentNeverLosesFromAnEmptyBoard(starter: TicTacToeBoardMark) {
        let game = TicTacToeBoardGame(starter: starter, mode: .computer)

        #expect(neverLoses(game))
    }

    // MARK: - Announcements

    @Test func theAnnouncementNamesTheCellTheComputerPlayedBeforeTheTurn() throws {
        var game = game([0], mode: .computer)

        let move = game.playComputer()
        let cell = try #require(move)

        #expect(game.announcement(afterComputerMove: cell) == "Computer played row 2, column 2. Your turn")
    }

    @Test func theAnnouncementNamesTheWinningMoveOfTheComputer() throws {
        var game = game([1, 3, 4, 5], starter: .nought, mode: .computer)

        let move = game.playComputer()
        let cell = try #require(move)

        #expect(game.announcement(afterComputerMove: cell) == "Computer played row 3, column 2. Computer wins")
    }

    @Test func withoutAComputerMoveTheAnnouncementIsTheStatus() {
        let game = game([0], mode: .computer)

        #expect(game.announcement(afterComputerMove: nil) == "Computer's turn")
    }
}
