// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct UnsavedChangesSheetTests {
    @Test func closingWithoutChangesDismissesAtOnce() {
        #expect(UnsavedChangesSheetLogic.closeAction(hasChanges: false) == .dismiss)
    }

    @Test func closingWithChangesAsksFirst() {
        #expect(UnsavedChangesSheetLogic.closeAction(hasChanges: true) == .confirm)
    }

    @Test func untouchedDraftHasNoChanges() {
        #expect(!UnsavedChangesSheetLogic.hasChanges(["Alex Rivera", "Hiker"], from: ["Alex Rivera", "Hiker"]))
    }

    @Test func surroundingSpacesAndNewlinesAreNotAChange() {
        #expect(!UnsavedChangesSheetLogic.hasChanges(["  Alex Rivera ", "Hiker\n"], from: ["Alex Rivera", "Hiker"]))
    }

    @Test func blankTextMatchesEmptyText() {
        #expect(!UnsavedChangesSheetLogic.hasChanges(["   "], from: [""]))
    }

    @Test func editedTextIsAChange() {
        #expect(UnsavedChangesSheetLogic.hasChanges(["Alex Rivera", "Hiker and cook"], from: ["Alex Rivera", "Hiker"]))
    }

    @Test func spacesInsideTheTextAreAChange() {
        #expect(UnsavedChangesSheetLogic.hasChanges(["Alex  Rivera"], from: ["Alex Rivera"]))
    }

    @Test func trimmedTextDropsOnlySurroundingWhitespace() {
        #expect(UnsavedChangesSheetLogic.trimmed("\n  Alex  Rivera \t") == "Alex  Rivera")
    }
}
