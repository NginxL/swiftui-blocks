// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct DiceRollerTests {
    private typealias Logic = DiceRollerLogic

    // MARK: - Faces

    @Test(arguments: 1...6)
    func theRestingAnglesBringTheValueToTheFront(value: Int) {
        let angles = Logic.restingAngles(for: value)

        let normal = Logic.rotated(Logic.normal(of: value), by: angles)

        #expect(abs(normal.z - 1) < 1e-9)
    }

    @Test(arguments: 1...6)
    func aTumbleWithWholeTurnsAndATwistStillEndsOnTheValue(value: Int) {
        let current = DiceRollerAngles(x: 123, y: -48, z: 7)

        let angles = Logic.angles(bringing: value, from: current, turns: (x: 2, y: -1), twist: 11)
        let normal = Logic.rotated(Logic.normal(of: value), by: angles)

        #expect(abs(normal.z - 1) < 1e-9)
        #expect(angles.x >= current.x + 720)
        #expect(angles.y <= current.y - 360)
    }

    @Test func theFrontValueIsReadBackFromTheAnglesOnlyWhenAFaceIsSquare() {
        #expect(Logic.frontValue(at: Logic.restingAngles(for: 4, twist: -10)) == 4)
        #expect(Logic.frontValue(at: DiceRollerAngles(x: 720, y: 180, z: 360)) == 6)
        #expect(Logic.frontValue(at: DiceRollerAngles(x: 30, y: 40, z: 0)) == nil)
    }

    @Test func oppositeFacesAddUpToSeven() {
        for value in 1...6 {
            #expect(Logic.normal(of: value) == -Logic.normal(of: 7 - value))
        }
    }

    @Test func turningGoesForwardOrBackwardByWholeTurns() {
        #expect(Logic.turned(from: 10, to: 90, turns: 0) == 90)
        #expect(Logic.turned(from: 100, to: 90, turns: 0) == 450)
        #expect(Logic.turned(from: 0, to: 90, turns: 2) == 810)
        #expect(Logic.turned(from: 0, to: 90, turns: -1) == -630)
    }

    @Test func onlyTheFacesTurnedToTheCameraAreDrawn() {
        let still = DiceRollerAngles(x: 0, y: 0, z: 0)

        let visible = (1...6).filter { Logic.projection(of: $0, angles: still, edge: 60, tilt: still) != nil }

        #expect(visible == [1])
    }

    @Test(arguments: 1...6)
    func atRestOnlyTheFaceOfTheValueIsDrawn(value: Int) {
        let still = DiceRollerAngles(x: 0, y: 0, z: 0)
        let angles = Logic.restingAngles(for: value, twist: 9)

        let visible = (1...6).filter { Logic.projection(of: $0, angles: angles, edge: 60, tilt: still) != nil }

        #expect(visible == [value])
    }

    @Test func theFrontFaceProjectsAroundTheCenterAndLooksBiggerUpClose() throws {
        let still = DiceRollerAngles(x: 0, y: 0, z: 0)

        let transform = try #require(Logic.projection(of: 1, angles: still, edge: 60, tilt: still))
        let center = CGPoint(x: 30, y: 30).applying(transform)
        let corner = CGPoint.zero.applying(transform)

        #expect(abs(center.x - 30) < 1e-9)
        #expect(abs(center.y - 30) < 1e-9)
        #expect(corner.x < 0)
        #expect(corner.y < 0)
    }

    // MARK: - Pips

    @Test(arguments: 1...6)
    func aFaceHasAsManyPipsAsItsValueLaidOutSymmetrically(value: Int) {
        let pips = Logic.pips(for: value)

        #expect(pips.count == value)
        for pip in pips {
            #expect(pips.contains(CGPoint(x: 1 - pip.x, y: 1 - pip.y)))
            #expect((0...1).contains(pip.x) && (0...1).contains(pip.y))
        }
    }

    @Test func aValueOutsideOneToSixHasNoPips() {
        #expect(Logic.pips(for: 0).isEmpty)
        #expect(Logic.pips(for: 7).isEmpty)
    }

    // MARK: - Generator

    @Test func theSameSeedRollsTheSameDice() {
        var first = DiceRollerGame(count: 3, generator: .init(seed: 42))
        var second = DiceRollerGame(count: 3, generator: .init(seed: 42))

        var firstRolls: [[Int]] = []
        var secondRolls: [[Int]] = []
        for _ in 0..<5 {
            first.roll()
            first.land()
            firstRolls.append(first.values)
            second.roll()
            second.land()
            secondRolls.append(second.values)
        }

        #expect(firstRolls == secondRolls)
        #expect(Set(firstRolls).count > 1)
    }

    @Test func drawnDiceStayBetweenOneAndSix() {
        var generator = DiceRollerSeededGenerator(seed: 9)

        let dice = Logic.draw(500, using: &generator)

        #expect(dice.count == 500)
        #expect(Set(dice.map(\.value)) == Set(1...6))
        #expect(dice.allSatisfy { abs($0.twist) <= Logic.maximumTwist })
    }

    // MARK: - Game

    @Test func theTotalHoldsUntilTheDiceLand() {
        var game = DiceRollerGame(count: 2, generator: .init(seed: 1))
        let before = game.settledTotal

        game.roll()

        #expect(game.isRolling)
        #expect(game.settledTotal == before)
        #expect(game.history.isEmpty)

        game.land()

        #expect(!game.isRolling)
        #expect(game.settledTotal == game.values.reduce(0, +))
        #expect(game.history.first?.values == game.values)
    }

    @Test func aRollWhileRollingIsIgnored() {
        var game = DiceRollerGame(count: 2, generator: .init(seed: 3))
        game.roll()
        let values = game.values

        let rolled = game.roll()

        #expect(!rolled)
        #expect(game.values == values)
        #expect(game.rolls == 1)
    }

    @Test func theHistoryKeepsTheNewestRollsFirst() {
        var game = DiceRollerGame(count: 1, historyLimit: 3, generator: .init(seed: 5))

        for _ in 0..<5 {
            game.roll()
            game.land()
        }

        #expect(game.history.map(\.id) == [5, 4, 3])
    }

    @Test func theCountStaysBetweenOneAndFourAndKeepsTheOtherDice() {
        var game = DiceRollerGame(count: 2, generator: .init(seed: 8))
        let first = game.values[0]

        game.count = 9
        #expect(game.count == 4)
        #expect(game.values[0] == first)
        #expect(game.settledTotal == game.values.reduce(0, +))

        game.count = 0
        #expect(game.count == 1)
        #expect(game.values == [first])
    }

    @Test func theCountDoesNotChangeWhileRolling() {
        var game = DiceRollerGame(count: 2, generator: .init(seed: 8))
        game.roll()

        game.count = 3

        #expect(game.count == 2)
    }

    @Test func theAnnouncementListsTheValuesAndTheTotal() {
        let english = Locale(identifier: "en_US")

        #expect(Logic.announcement(of: [4, 2], locale: english) == "4 and 2, total 6")
        #expect(Logic.announcement(of: [4, 2, 1], locale: english) == "4, 2, and 1, total 7")
        #expect(Logic.announcement(of: [5], locale: english) == "5")
    }
}
