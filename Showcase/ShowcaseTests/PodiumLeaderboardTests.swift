// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct PodiumLeaderboardTests {
    private func standings(_ scores: [(String, Int)]) -> [PodiumLeaderboardStanding] {
        PodiumLeaderboardLogic.standings(scores.map { (id: $0.0, score: $0.1) })
    }

    @Test func ordersPlayersByScoreHighestFirst() {
        let result = standings([("a", 10), ("b", 30), ("c", 20)])

        #expect(result.map(\.id) == ["b", "c", "a"])
        #expect(result.map(\.rank) == [1, 2, 3])
        #expect(result.allSatisfy { !$0.isTied })
    }

    @Test func equalScoresShareARankAndTheNextRankSkips() {
        let result = standings([("a", 50), ("b", 40), ("c", 40), ("d", 10)])

        #expect(result.map(\.rank) == [1, 2, 2, 4])
        #expect(result.map(\.isTied) == [false, true, true, false])
    }

    @Test func equalScoresKeepTheOrderTheyAreGivenIn() {
        let result = standings([("late", 40), ("top", 90), ("early", 40)])

        #expect(result.map(\.id) == ["top", "late", "early"])
    }

    @Test func aTieForFirstGivesBothPlayersRankOne() {
        let result = standings([("a", 70), ("b", 70), ("c", 60)])

        #expect(result.map(\.rank) == [1, 1, 3])
    }

    @Test func everyoneTiedSharesRankOne() {
        let result = standings([("a", 5), ("b", 5), ("c", 5), ("d", 5)])

        #expect(result.map(\.rank) == [1, 1, 1, 1])
        #expect(result.map(\.id) == ["a", "b", "c", "d"])
    }

    @Test(arguments: [(0, [Int]()), (1, [0]), (2, [1, 0]), (3, [1, 0, 2]), (10, [1, 0, 2])])
    func podiumPutsFirstInTheMiddleWithSecondAndThirdAtItsSides(count: Int, slots: [Int]) {
        #expect(PodiumLeaderboardLogic.podiumPlaces(count: count) == slots)
    }

    @Test func playerWhoOvertakesOthersMovesUpByThePlacesPassed() {
        let before = ["a", "b", "c", "d", "e"]
        let after = ["a", "d", "b", "c", "e"]

        let moves = PodiumLeaderboardLogic.movements(from: before, to: after)

        #expect(moves == ["d": 2, "b": -1, "c": -1])
    }

    @Test func playersWhoKeepTheirPlaceOrAreNewDoNotMove() {
        let moves = PodiumLeaderboardLogic.movements(from: ["a", "b"], to: ["a", "b", "new"])

        #expect(moves.isEmpty)
    }

    @Test func aScoreChangeThatOvertakesMovesThePlayerOntoThePodium() {
        let before = standings([("a", 90), ("b", 80), ("c", 70), ("d", 60)]).map(\.id)
        let after = standings([("a", 90), ("b", 80), ("c", 70), ("d", 85)]).map(\.id)

        let moves = PodiumLeaderboardLogic.movements(from: before, to: after)

        #expect(after.firstIndex(of: "d") == 1)
        #expect(moves["d"] == 2)
    }

    @Test(arguments: [("Maya Ross", "MR"), ("léa", "L"), ("Ana María de la Cruz", "AM"), ("  ", ""), ("ömer yıldız", "ÖY")])
    func initialsTakeTheFirstLetterOfTheFirstTwoWords(name: String, initials: String) {
        #expect(PodiumLeaderboardLogic.initials(of: name) == initials)
    }
}
