// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct SearchTabScreenTests {
    private let titles = ["The Quiet Harbor", "Café at Midnight", "A Garden in Málaga", "Harbor Lights"]

    @available(iOS 26, *)
    @Test func matchesIgnoringCaseAndDiacritics() {
        #expect(SearchTabScreenLogic.filter(titles, query: "CAFE", text: { $0 }) == ["Café at Midnight"])
        #expect(SearchTabScreenLogic.filter(titles, query: "malaga", text: { $0 }) == ["A Garden in Málaga"])
    }

    @available(iOS 26, *)
    @Test func keepsTheOrderOfTheItems() {
        #expect(SearchTabScreenLogic.filter(titles, query: "harbor", text: { $0 }) == ["The Quiet Harbor", "Harbor Lights"])
    }

    @available(iOS 26, *)
    @Test func needsEveryWordOfTheQueryInAnyOrder() {
        #expect(SearchTabScreenLogic.filter(titles, query: "harbor quiet", text: { $0 }) == ["The Quiet Harbor"])
        #expect(SearchTabScreenLogic.filter(titles, query: "harbor midnight", text: { $0 }).isEmpty)
    }

    @available(iOS 26, *)
    @Test func aBlankQueryMatchesNothing() {
        #expect(SearchTabScreenLogic.filter(titles, query: "", text: { $0 }).isEmpty)
        #expect(SearchTabScreenLogic.filter(titles, query: "  \n", text: { $0 }).isEmpty)
    }

    @available(iOS 26, *)
    @Test func recordsTheNewestSearchFirstAndTrimmed() {
        #expect(SearchTabScreenLogic.recording("  harbor ", in: ["garden"], limit: 5) == ["harbor", "garden"])
    }

    @available(iOS 26, *)
    @Test func ignoresABlankSearch() {
        #expect(SearchTabScreenLogic.recording("   ", in: ["garden"], limit: 5) == ["garden"])
    }

    @available(iOS 26, *)
    @Test func movesARepeatedSearchToTheFrontIgnoringCaseAndDiacritics() {
        #expect(SearchTabScreenLogic.recording("cafe", in: ["garden", "Café", "harbor"], limit: 5) == ["cafe", "garden", "harbor"])
    }

    @available(iOS 26, *)
    @Test func dropsTheOldestSearchesPastTheLimit() {
        #expect(SearchTabScreenLogic.recording("d", in: ["c", "b", "a"], limit: 3) == ["d", "c", "b"])
        #expect(SearchTabScreenLogic.recording("d", in: ["c", "b", "a"], limit: 0).isEmpty)
    }
}
