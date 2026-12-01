// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct SeatSelectionMapTests {
    private let hall = SeatSelectionMapHall(
        rows: ["A", "B", "C"],
        blocks: [2, 3],
        premiumRows: ["C"],
        takenSeats: ["A2", "C3"]
    )

    private func seat(_ id: String) throws -> SeatSelectionMapSeat {
        try #require(SeatSelectionMapLogic.seats(in: hall).first { $0.id == id })
    }

    @Test func numbersSeatsLeftToRightAcrossTheAisle() {
        let rowB = SeatSelectionMapLogic.blocks(ofRow: "B", in: hall)

        #expect(rowB.map { $0.map(\.id) } == [["B1", "B2"], ["B3", "B4", "B5"]])
    }

    @Test func marksPremiumRowsAndTakenSeats() throws {
        #expect(try seat("C1").kind == .premium)
        #expect(try seat("B1").kind == .standard)
        #expect(try seat("A2").isTaken)
        #expect(try !seat("A1").isTaken)
    }

    @Test func tappingAnAvailableSeatSelectsIt() throws {
        let selection = SeatSelectionMapLogic.toggling(try seat("B2"), in: [], hall: hall, maximum: 4)

        #expect(selection == ["B2"])
    }

    @Test func tappingASelectedSeatDeselectsIt() throws {
        let selection = SeatSelectionMapLogic.toggling(try seat("B2"), in: ["B2", "B3"], hall: hall, maximum: 4)

        #expect(selection == ["B3"])
    }

    @Test func aTakenSeatCannotBeSelected() throws {
        let taken = try seat("A2")

        #expect(SeatSelectionMapLogic.toggling(taken, in: ["B1"], hall: hall, maximum: 4) == ["B1"])
        #expect(!SeatSelectionMapLogic.canToggle(taken, in: [], hall: hall, maximum: 4))
    }

    @Test func noSeatIsAddedPastTheMaximum() throws {
        let full: Set<String> = ["B1", "B2"]

        #expect(SeatSelectionMapLogic.toggling(try seat("B3"), in: full, hall: hall, maximum: 2) == full)
        #expect(!SeatSelectionMapLogic.canToggle(try seat("B3"), in: full, hall: hall, maximum: 2))
    }

    @Test func aSeatCanStillBeDeselectedAtTheMaximum() throws {
        #expect(SeatSelectionMapLogic.toggling(try seat("B1"), in: ["B1", "B2"], hall: hall, maximum: 2) == ["B2"])
        #expect(SeatSelectionMapLogic.canToggle(try seat("B1"), in: ["B1", "B2"], hall: hall, maximum: 2))
    }

    @Test func theLimitIgnoresSelectedIdsThatAreTakenOrNotInTheHall() throws {
        let free = try seat("B2")

        #expect(SeatSelectionMapLogic.canToggle(free, in: ["A2", "B1"], hall: hall, maximum: 2))
        #expect(SeatSelectionMapLogic.toggling(free, in: ["Z9", "B1"], hall: hall, maximum: 2) == ["Z9", "B1", "B2"])
    }

    @Test func aMaximumOfZeroOrLessSelectsNothing() throws {
        #expect(SeatSelectionMapLogic.toggling(try seat("B1"), in: [], hall: hall, maximum: 0).isEmpty)
        #expect(SeatSelectionMapLogic.toggling(try seat("B1"), in: [], hall: hall, maximum: -3).isEmpty)
    }

    @Test func statesFollowTheSelectionAndTheTakenSeats() throws {
        #expect(SeatSelectionMapLogic.state(of: try seat("A1"), in: ["A1"]) == .selected)
        #expect(SeatSelectionMapLogic.state(of: try seat("A2"), in: ["A1"]) == .taken)
        #expect(SeatSelectionMapLogic.state(of: try seat("B1"), in: ["A1"]) == .available)
    }

    @Test func chosenSeatsComeInRowThenNumberOrder() {
        let chosen = SeatSelectionMapLogic.chosenSeats(["C5", "A1", "B4", "B2"], in: hall)

        #expect(chosen.map(\.id) == ["A1", "B2", "B4", "C5"])
    }

    @Test func chosenSeatsIgnoreIdsThatAreNotInTheHall() {
        let chosen = SeatSelectionMapLogic.chosenSeats(["Z9", "B1"], in: hall)

        #expect(chosen.map(\.id) == ["B1"])
    }

    @Test func aSeatTakenAfterBeingSelectedIsNeitherListedNorCharged() {
        let chosen = SeatSelectionMapLogic.chosenSeats(["A2", "B1"], in: hall)

        #expect(chosen.map(\.id) == ["B1"])
        #expect(SeatSelectionMapLogic.total(of: chosen, standardPrice: 12, premiumPrice: 18) == 12)
    }

    @Test func totalAddsTheStandardAndThePremiumPrices() {
        let chosen = SeatSelectionMapLogic.chosenSeats(["B1", "B2", "C1"], in: hall)

        let total = SeatSelectionMapLogic.total(of: chosen, standardPrice: 12, premiumPrice: 18.5)

        #expect(total == Decimal(string: "42.5"))
    }

    @Test func totalOfNoSeatsIsZero() {
        #expect(SeatSelectionMapLogic.total(of: [], standardPrice: 12, premiumPrice: 18) == 0)
    }

    @Test func aSeatIsReadAsRowNumberAndKind() throws {
        #expect(String(localized: try seat("C4").accessibilityLabel) == "Row C, seat 4, Premium")
        #expect(String(localized: try seat("A1").accessibilityLabel) == "Row A, seat 1, Standard")
    }

    @Test func theShortLabelOfASeatIsItsRowAndNumber() throws {
        #expect(try seat("C4").id == "C4")
        #expect(SeatSelectionMapLogic.summary(of: SeatSelectionMapLogic.chosenSeats(["C5", "C4"], in: hall)) == "C4, C5")
    }
}
