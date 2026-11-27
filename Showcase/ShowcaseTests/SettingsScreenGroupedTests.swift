// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct SettingsScreenGroupedTests {
    private let sections = [
        SettingsScreenGroupedSection(id: "general", header: "General", footer: "About this device.", rows: [
            SettingsScreenGroupedRow(id: "about", title: "About", systemImage: "info", kind: .button {}),
            SettingsScreenGroupedRow(id: "notifications", title: "Notifications", systemImage: "bell", kind: .button {}),
        ]),
        SettingsScreenGroupedSection(id: "documents", rows: [
            SettingsScreenGroupedRow(id: "resume", title: "Résumé", systemImage: "doc", kind: .button {}),
            SettingsScreenGroupedRow(id: "cafe", title: "Cafe Hours", systemImage: "cup.and.saucer", kind: .button {}),
        ]),
    ]

    @Test func blankQueryKeepsEverySection() {
        #expect(SettingsScreenGroupedLogic.filtered(sections, query: "").map(\.id) == ["general", "documents"])
        #expect(SettingsScreenGroupedLogic.filtered(sections, query: "  \n").map(\.id) == ["general", "documents"])
        #expect(SettingsScreenGroupedLogic.filtered(sections, query: "").flatMap(\.rows).count == 4)
    }

    @Test func matchesTitlesIgnoringCase() {
        let result = SettingsScreenGroupedLogic.filtered(sections, query: "NOTIF")

        #expect(result.map(\.id) == ["general"])
        #expect(result.first?.rows.map(\.id) == ["notifications"])
    }

    @Test func matchesTitlesIgnoringDiacriticsBothWays() {
        let accentInTitle = SettingsScreenGroupedLogic.filtered(sections, query: "resume")
        let accentInQuery = SettingsScreenGroupedLogic.filtered(sections, query: "café")

        #expect(accentInTitle.flatMap(\.rows).map(\.id) == ["resume"])
        #expect(accentInQuery.flatMap(\.rows).map(\.id) == ["cafe"])
    }

    @Test func dropsSectionsWithoutMatches() {
        let result = SettingsScreenGroupedLogic.filtered(sections, query: "hours")

        #expect(result.map(\.id) == ["documents"])
    }

    @Test func keepsTheOrderOfRowsAcrossSections() {
        let result = SettingsScreenGroupedLogic.filtered(sections, query: "o")

        #expect(result.flatMap(\.rows).map(\.id) == ["about", "notifications", "cafe"])
    }

    @Test func survivingSectionsKeepTheirHeaderAndFooter() throws {
        let section = try #require(SettingsScreenGroupedLogic.filtered(sections, query: "about").first)

        #expect(section.header == "General")
        #expect(section.footer == "About this device.")
    }

    @Test func returnsNothingWhenNoTitleMatches() {
        #expect(SettingsScreenGroupedLogic.filtered(sections, query: "wallpaper").isEmpty)
    }

    @Test func initialsTakeTheFirstAndLastWords() {
        #expect(SettingsScreenGroupedLogic.initials(of: "Alex Rivera") == "AR")
        #expect(SettingsScreenGroupedLogic.initials(of: "  maria de la luz  ") == "ML")
        #expect(SettingsScreenGroupedLogic.initials(of: "Sam") == "S")
        #expect(SettingsScreenGroupedLogic.initials(of: " ").isEmpty)
    }
}
