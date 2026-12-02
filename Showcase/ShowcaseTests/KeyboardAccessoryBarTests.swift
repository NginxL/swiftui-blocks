// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct KeyboardAccessoryBarTests {
    private let fields = ["name", "email", "company", "notes"]

    @Test func movesToTheNeighboursOfAFieldInTheMiddle() {
        #expect(KeyboardAccessoryBarLogic.field(before: "email", in: fields) == "name")
        #expect(KeyboardAccessoryBarLogic.field(after: "email", in: fields) == "company")
    }

    @Test func hasNoPreviousFieldAtTheStartAndNoNextFieldAtTheEnd() {
        #expect(KeyboardAccessoryBarLogic.field(before: "name", in: fields) == nil)
        #expect(KeyboardAccessoryBarLogic.field(after: "notes", in: fields) == nil)
    }

    @Test func skipsADisabledField() {
        #expect(KeyboardAccessoryBarLogic.field(after: "email", in: fields, skipping: ["company"]) == "notes")
        #expect(KeyboardAccessoryBarLogic.field(before: "notes", in: fields, skipping: ["company"]) == "email")
    }

    @Test func aDisabledFieldAtAnEndMakesItsNeighbourTheEnd() {
        #expect(KeyboardAccessoryBarLogic.field(after: "company", in: fields, skipping: ["notes"]) == nil)
        #expect(KeyboardAccessoryBarLogic.field(before: "email", in: fields, skipping: ["name"]) == nil)
    }

    @Test func hasNoNeighboursWithoutAFocusedFieldInTheList() {
        #expect(KeyboardAccessoryBarLogic.field(after: nil, in: fields) == nil)
        #expect(KeyboardAccessoryBarLogic.field(before: nil, in: fields) == nil)
        #expect(KeyboardAccessoryBarLogic.field(after: "phone", in: fields) == nil)
    }

    @Test func hasNoNeighboursWhenEveryOtherFieldIsDisabled() {
        let disabled: Set = ["name", "company", "notes"]

        #expect(KeyboardAccessoryBarLogic.field(before: "email", in: fields, skipping: disabled) == nil)
        #expect(KeyboardAccessoryBarLogic.field(after: "email", in: fields, skipping: disabled) == nil)
    }
}
