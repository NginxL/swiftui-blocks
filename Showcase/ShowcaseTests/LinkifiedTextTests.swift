// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import SwiftUI
import Testing
@testable import Showcase

struct LinkifiedTextTests {
    private func found(_ text: String) -> [String] {
        LinkifiedTextLogic.tokens(in: text).map { "\($0.kind.rawValue) \($0.text)" }
    }

    // MARK: - Mentions

    @Test func findsAMentionAfterABracket() {
        #expect(found("ask him (@maya)") == ["mention @maya"])
    }

    @Test func anEmailAddressIsNotAMention() {
        #expect(found("write to ana@example.com today").isEmpty)
    }

    @Test(arguments: ["@ana.", "@ana,", "@ana's", "@ana!"])
    func aMentionEndsAtPunctuation(text: String) {
        #expect(found(text) == ["mention @ana"])
    }

    @Test func aMentionKeepsDigitsAndUnderscores() {
        #expect(found("hi @sam_k2") == ["mention @sam_k2"])
    }

    @Test func aMentionTakesLettersOfAnyScript() {
        #expect(found("@josé y @שרה") == ["mention @josé", "mention @שרה"])
    }

    @Test func aMentionValueDropsTheSign() throws {
        let token = try #require(LinkifiedTextLogic.tokens(in: "@maya").first)

        #expect(token.value == "maya")
        #expect(token.url == nil)
    }

    // MARK: - Hashtags

    @Test func findsAHashtagWithDigits() {
        #expect(found("#ios18 and #100DaysOfSwift") == ["hashtag #ios18", "hashtag #100DaysOfSwift"])
    }

    @Test func aHashtagOfOnlyDigitsIsNotATag() {
        #expect(found("we are #1 in #2026").isEmpty)
    }

    @Test func aHashtagTakesLettersOfAnyScript() {
        #expect(found("#mañana") == ["hashtag #mañana"])
    }

    @Test(arguments: ["@", "#", "@ hi", "# hi", "@@", "##"])
    func aLoneSignIsNothing(text: String) {
        #expect(found(text).isEmpty)
    }

    // MARK: - Web addresses

    @Test func aFullStopAfterAnAddressIsLeftOut() {
        #expect(found("See https://example.com.") == ["webAddress https://example.com"])
    }

    @Test func aClosingBracketAndFullStopAfterAnAddressAreLeftOut() {
        #expect(found("(see https://example.com/a).") == ["webAddress https://example.com/a"])
    }

    @Test func aBalancedBracketInsideAnAddressIsKept() {
        #expect(found("https://example.org/Swift_(language)") == ["webAddress https://example.org/Swift_(language)"])
    }

    @Test func aSignInsideAnAddressBelongsToTheAddress() {
        #expect(found("https://example.com/#top https://example.com/@ana") == [
            "webAddress https://example.com/#top",
            "webAddress https://example.com/@ana",
        ])
    }

    @Test func anAddressStartingWithWwwOpensOverHttps() throws {
        let token = try #require(LinkifiedTextLogic.tokens(in: "go to www.example.org/proto, now").first)

        #expect(token.text == "www.example.org/proto")
        #expect(token.url == URL(string: "https://www.example.org/proto"))
    }

    @Test func theSchemeIgnoresCase() {
        #expect(found("HTTPS://Example.com") == ["webAddress HTTPS://Example.com"])
    }

    @Test(arguments: ["https://", "www.", "http://.", "see www..."])
    func aPrefixAloneIsNotAnAddress(text: String) {
        #expect(found(text).isEmpty)
    }

    @Test func aBareDomainIsNotAnAddress() {
        #expect(found("example.com").isEmpty)
    }

    // MARK: - Inside words

    @Test func nothingIsFoundInsideWords() {
        #expect(found("a#b x@y issue#4 awww.example.com xhttps://example.com").isEmpty)
    }

    @Test func tokensComeInTheOrderOfTheText() {
        #expect(found("@leo look: https://example.net #draft") == [
            "mention @leo",
            "webAddress https://example.net",
            "hashtag #draft",
        ])
    }

    @Test func worksAfterEmoji() {
        #expect(found("👋@maya 🎉#party") == ["mention @maya", "hashtag #party"])
    }

    @Test func emptyTextHasNoTokens() {
        #expect(found("").isEmpty)
    }

    // MARK: - Links

    @Test func eachTokenLinksBackToItself() throws {
        let tokens = LinkifiedTextLogic.tokens(in: "@maya #ios18 https://example.com")

        for (index, token) in tokens.enumerated() {
            let url = try #require(LinkifiedTextLogic.url(forTokenAt: index))
            #expect(LinkifiedTextLogic.token(for: url, in: tokens) == token)
        }
    }

    @Test(arguments: ["https://example.com", "linkified-text://token/9", "linkified-text://token/x", "other://token/0"])
    func aForeignOrUnknownLinkFindsNoToken(link: String) throws {
        let url = try #require(URL(string: link))
        let tokens = LinkifiedTextLogic.tokens(in: "@maya")

        #expect(LinkifiedTextLogic.token(for: url, in: tokens) == nil)
    }

    @Test func theLinksCoverExactlyTheTokens() {
        let text = "Hi @maya, see https://example.com. #news"
        let tokens = LinkifiedTextLogic.tokens(in: text)

        let result = LinkifiedTextLogic.attributed(text, tokens: tokens) { _ in .blue }
        let linked = result.runs.filter { $0.link != nil }.map { String(result[$0.range].characters) }

        #expect(linked == ["@maya", "https://example.com", "#news"])
        #expect(String(result.characters) == text)
    }

    @Test func eachKindTakesItsOwnColor() {
        let text = "@maya #news www.example.com"
        let tokens = LinkifiedTextLogic.tokens(in: text)
        let colors: [LinkifiedTextKind: Color] = [.mention: .red, .hashtag: .green, .webAddress: .blue]

        let result = LinkifiedTextLogic.attributed(text, tokens: tokens) { colors[$0] ?? .clear }
        let painted = result.runs.compactMap(\.foregroundColor)

        #expect(painted == [.red, .green, .blue])
    }
}
