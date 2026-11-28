// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import SwiftUI
import Testing
@testable import Showcase

struct MarkdownBlocksViewTests {
    private func parsed(_ markdown: String) -> [String] {
        MarkdownBlocksViewLogic.blocks(from: markdown).map(describe)
    }

    private func plain(_ text: AttributedString) -> String {
        String(text.characters)
    }

    private func describe(_ block: MarkdownBlocksViewBlock) -> String {
        switch block {
        case .heading(let level, let text): "h\(level) \(plain(text))"
        case .paragraph(let text): "p \(plain(text))"
        case .list(let items): "list " + items.map(describe).joined(separator: ", ")
        case .quote(let paragraphs): "quote " + paragraphs.map(plain).joined(separator: " | ")
        case .code(let language, let code): "code \(language ?? "-") \(code)"
        case .rule: "rule"
        }
    }

    private func describe(_ item: MarkdownBlocksViewListItem) -> String {
        let marker = switch item.marker {
        case .bullet: "-"
        case .number(let number): "\(number)."
        case .task(let isDone): isDone ? "[x]" : "[ ]"
        }
        let children = item.children.isEmpty ? "" : " [" + item.children.map(describe).joined(separator: ", ") + "]"
        return "\(marker) \(plain(item.text))\(children)"
    }

    private func onlyParagraph(_ markdown: String) throws -> AttributedString {
        let block = try #require(MarkdownBlocksViewLogic.blocks(from: markdown).first)
        guard case .paragraph(let text) = block else {
            Issue.record("Expected a paragraph, got \(block)")
            return AttributedString()
        }
        return text
    }

    // MARK: - Headings and paragraphs

    @Test func readsThreeLevelsOfHeadings() {
        #expect(parsed("# One\n## Two\n### Three") == ["h1 One", "h2 Two", "h3 Three"])
    }

    @Test(arguments: ["#### Four", "#tag", "#"])
    func anythingElseStartingWithAHashIsAParagraph(line: String) {
        #expect(parsed(line) == ["p \(line)"])
    }

    @Test func linesOfAParagraphJoinWithASpace() {
        #expect(parsed("First line\nsecond line") == ["p First line second line"])
    }

    @Test func blankLinesSeparateParagraphsAndMakeNoBlocks() {
        #expect(parsed("\n\n  One\n\n \t \n\nTwo\n\n") == ["p One", "p Two"])
    }

    @Test func emptyTextHasNoBlocks() {
        #expect(parsed("").isEmpty)
    }

    @Test func windowsLineBreaksSplitLines() {
        #expect(parsed("# Title\r\nBody\r\n\r\n- item") == ["h1 Title", "p Body", "list - item"])
    }

    @Test func aHeadingEndsAParagraph() {
        #expect(parsed("Intro\n## Next") == ["p Intro", "h2 Next"])
    }

    // MARK: - Inline styles

    @Test func boldItalicAndCodeKeepTheirIntents() throws {
        let text = try onlyParagraph("A **bold**, *calm* and `fast` line")
        let intents = text.runs.compactMap { run in run.inlinePresentationIntent.map { (String(text[run.range].characters), $0) } }

        #expect(plain(text) == "A bold, calm and fast line")
        #expect(intents.contains { $0.0 == "bold" && $0.1.contains(.stronglyEmphasized) })
        #expect(intents.contains { $0.0 == "calm" && $0.1.contains(.emphasized) })
        #expect(intents.contains { $0.0 == "fast" && $0.1.contains(.code) })
    }

    @Test func inlineCodeGetsABackgroundAndPlainTextDoesNot() throws {
        let text = try onlyParagraph("Run `make` now")
        let tinted = text.runs.filter { $0.swiftUI.backgroundColor != nil }.map { String(text[$0.range].characters) }

        #expect(tinted == ["make"])
    }

    @Test func aLinkKeepsItsAddress() throws {
        let text = try onlyParagraph("Read [the notes](https://example.com/notes).")
        let link = try #require(text.runs.first { $0.link != nil })

        #expect(String(text[link.range].characters) == "the notes")
        #expect(link.link == URL(string: "https://example.com/notes"))
    }

    @Test(arguments: ["| a | b |", "<b>x</b> stays", "Odd *star and `tick"])
    func unknownSyntaxShowsAsPlainText(line: String) {
        #expect(parsed(line) == ["p \(line)"])
    }

    // MARK: - Lists

    @Test func readsBulletsWithEveryMarker() {
        #expect(parsed("- one\n* two\n+ three") == ["list - one, - two, - three"])
    }

    @Test func anIndentedItemNestsUnderThePreviousOne() {
        #expect(parsed("- fruit\n  - apple\n  - pear\n- bread") == ["list - fruit [- apple, - pear], - bread"])
    }

    @Test func deeperIndentationFlattensToTheSecondLevel() {
        #expect(parsed("- a\n  - b\n      - c") == ["list - a [- b, - c]"])
    }

    @Test func anIndentedFirstItemStaysAtTheTop() {
        #expect(parsed("   - lonely") == ["list - lonely"])
    }

    @Test func numbersCountUpFromTheFirstOne() {
        #expect(parsed("3. three\n3. four\n1) five") == ["list 3. three, 4. four, 5. five"])
    }

    @Test func nestedNumbersCountOnTheirOwn() {
        #expect(parsed("1. a\n   1. x\n   1. y\n1. b") == ["list 1. a [1. x, 2. y], 2. b"])
    }

    @Test func readsTaskItems() {
        #expect(parsed("- [x] done\n- [ ] open\n- [X] also done") == ["list [x] done, [ ] open, [x] also done"])
    }

    @Test func aLineAfterAnItemContinuesIt() {
        #expect(parsed("- first part\n  and more\n- next") == ["list - first part and more, - next"])
    }

    @Test func aBlankLineBetweenItemsKeepsOneList() {
        #expect(parsed("- a\n\n- b\n\nAfter") == ["list - a, - b", "p After"])
    }

    @Test(arguments: ["-", "-no space", "1.no space", "1234567890. too long"])
    func aMarkerWithoutTextIsNotAnItem(line: String) {
        #expect(parsed(line) == ["p \(line)"])
    }

    // MARK: - Quotes

    @Test func linesOfAQuoteJoinIntoOneParagraph() {
        #expect(parsed("> Sync is faster\n> on big libraries.") == ["quote Sync is faster on big libraries."])
    }

    @Test func anEmptyQuoteLineStartsANewParagraph() {
        #expect(parsed(">One\n>\n> Two\n\nAfter") == ["quote One | Two", "p After"])
    }

    // MARK: - Code

    @Test func aFenceKeepsItsLanguageAndItsLinesUntouched() {
        #expect(parsed("```swift\nlet a = 1\n\n# not a heading\n  - not a list\n```\nAfter") == [
            "code swift let a = 1\n\n# not a heading\n  - not a list",
            "p After",
        ])
    }

    @Test func aFenceWithoutALanguageHasNone() {
        #expect(parsed("~~~\ncode\n~~~") == ["code - code"])
    }

    @Test func aFenceThatIsNeverClosedRunsToTheEnd() {
        #expect(parsed("Intro\n```js\nlet a\n\nlet b") == ["p Intro", "code js let a\n\nlet b"])
    }

    @Test func onlyTheSameFenceCharacterClosesIt() {
        #expect(parsed("~~~\n```\n~~~") == ["code - ```"])
    }

    @Test func aShorterFenceDoesNotCloseALongerOne() {
        #expect(parsed("````\n```\n````") == ["code - ```"])
    }

    @Test func backticksAfterTheOpeningMakeItInlineCode() {
        #expect(parsed("```a``` b") == ["p a b"])
    }

    // MARK: - Rules

    @Test(arguments: ["---", "***", "___", "* * *", "- - -", "  _____  "])
    func readsAHorizontalRule(line: String) {
        #expect(parsed(line) == ["rule"])
    }

    @Test func aRuleEndsAList() {
        #expect(parsed("- a\n---\n- b") == ["list - a", "rule", "list - b"])
    }

    // MARK: - Documents

    @Test func readsEveryKindInOrder() {
        let markdown = """
        # Notes
        Intro with **bold**.

        - one
        1. two
        > quoted
        ```
        x
        ```
        ***
        - [ ] later
        """

        #expect(parsed(markdown) == [
            "h1 Notes",
            "p Intro with bold.",
            "list - one, 1. two",
            "quote quoted",
            "code - x",
            "rule",
            "list [ ] later",
        ])
    }
}
