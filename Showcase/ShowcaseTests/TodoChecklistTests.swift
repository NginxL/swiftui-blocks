// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct TodoChecklistTests {
    private let passport = TodoChecklistItem(title: "Passport")
    private let charger = TodoChecklistItem(title: "Charger", isDone: true)
    private let towel = TodoChecklistItem(title: "Towel")
    private let book = TodoChecklistItem(title: "Book", isDone: true)

    private var items: [TodoChecklistItem] { [passport, charger, towel, book] }

    @Test func togglingFlipsOnlyThatItem() throws {
        var list = items

        TodoChecklistLogic.toggle(passport.id, in: &list)
        TodoChecklistLogic.toggle(charger.id, in: &list)

        #expect(list.map(\.isDone) == [true, false, false, true])
    }

    @Test func togglingAnUnknownItemChangesNothing() {
        var list = items

        TodoChecklistLogic.toggle(UUID(), in: &list)

        #expect(list == items)
    }

    @Test func addingTrimsTheTitleAndPutsItFirst() throws {
        var list = items

        let added = TodoChecklistLogic.add("  Sunscreen \n", to: &list)

        #expect(added)
        let first = try #require(list.first)
        #expect(first.title == "Sunscreen")
        #expect(!first.isDone)
        #expect(list.count == items.count + 1)
    }

    @Test(arguments: ["", "   ", "\n\t "])
    func addingABlankTitleDoesNothing(_ title: String) {
        var list = items

        let added = TodoChecklistLogic.add(title, to: &list)

        #expect(!added)
        #expect(list == items)
    }

    @Test func deletingRemovesOnlyThatItem() {
        var list = items

        TodoChecklistLogic.delete(towel.id, from: &list)

        #expect(list.map(\.title) == ["Passport", "Charger", "Book"])
    }

    @Test func progressIsTheShareOfItemsDone() {
        #expect(TodoChecklistLogic.progress(of: items) == 0.5)
        #expect(TodoChecklistLogic.progress(of: [passport]) == 0)
        #expect(TodoChecklistLogic.progress(of: [charger, book]) == 1)
    }

    @Test func progressOfAnEmptyListIsZero() {
        #expect(TodoChecklistLogic.progress(of: []) == 0)
    }

    @Test func sectionsKeepTheOrderOfTheArray() {
        let sections = TodoChecklistLogic.sections(of: items, settled: [charger.id, book.id])

        #expect(sections.open.map(\.title) == ["Passport", "Towel"])
        #expect(sections.completed.map(\.title) == ["Charger", "Book"])
    }

    @Test func aJustCompletedItemStaysOpenUntilItSettles() {
        let sections = TodoChecklistLogic.sections(of: items, settled: [book.id])

        #expect(sections.open.map(\.title) == ["Passport", "Charger", "Towel"])
        #expect(sections.completed.map(\.title) == ["Book"])
    }

    @Test func anUncheckedItemGoesBackToItsPlaceEvenIfItWasSettled() {
        var list = items
        TodoChecklistLogic.toggle(charger.id, in: &list)

        let sections = TodoChecklistLogic.sections(of: list, settled: [charger.id, book.id])

        #expect(sections.open.map(\.title) == ["Passport", "Charger", "Towel"])
        #expect(sections.completed.map(\.title) == ["Book"])
    }

    @Test func doneIDsAreTheIDsOfTheItemsDone() {
        #expect(TodoChecklistLogic.doneIDs(in: items) == [charger.id, book.id])
    }
}
