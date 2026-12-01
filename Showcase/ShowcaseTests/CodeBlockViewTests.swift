// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct CodeBlockViewTests {
    private func token(_ kind: CodeBlockViewTokenKind, _ text: String) -> CodeBlockViewToken {
        CodeBlockViewToken(kind: kind, text: text)
    }

    // MARK: - Tokens

    @Test func keepsAnEscapedQuoteInsideItsString() {
        let tokens = CodeBlockViewLogic.tokens(in: #"let s = "say \"hi\"" + t"#)

        #expect(tokens == [
            token(.keyword, "let"),
            token(.plain, " s = "),
            token(.string, #""say \"hi\"""#),
            token(.plain, " + t"),
        ])
    }

    @Test func colorsACommentThatFollowsCode() {
        let tokens = CodeBlockViewLogic.tokens(in: "count += 1 // one more")

        #expect(tokens == [
            token(.plain, "count += "),
            token(.number, "1"),
            token(.plain, " "),
            token(.comment, "// one more"),
        ])
    }

    @Test func doesNotStartACommentInsideAString() {
        let tokens = CodeBlockViewLogic.tokens(in: #"let url = "https://example.com""#)

        #expect(tokens.map(\.kind) == [.keyword, .plain, .string])
    }

    @Test func leavesAKeywordInsideAnIdentifierPlain() {
        let tokens = CodeBlockViewLogic.tokens(in: "letter = classic + forecast2")

        #expect(tokens == [token(.plain, "letter = classic + forecast2")])
    }

    @Test func readsNumbersWithUnderscoresAndDecimals() {
        let tokens = CodeBlockViewLogic.tokens(in: "1_000_000 3.14 0x1F_FF")

        #expect(tokens == [
            token(.number, "1_000_000"),
            token(.plain, " "),
            token(.number, "3.14"),
            token(.plain, " "),
            token(.number, "0x1F_FF"),
        ])
    }

    @Test func endsANumberBeforeARangeOperator() {
        let tokens = CodeBlockViewLogic.tokens(in: "0..<10")

        #expect(tokens == [token(.number, "0"), token(.plain, "..<"), token(.number, "10")])
    }

    @Test func colorsTypesByTheirCapitalLetter() {
        let tokens = CodeBlockViewLogic.tokens(in: "let view: ContentView = Self.make()")

        #expect(tokens == [
            token(.keyword, "let"),
            token(.plain, " view: "),
            token(.type, "ContentView"),
            token(.plain, " = "),
            token(.keyword, "Self"),
            token(.plain, ".make()"),
        ])
    }

    @Test func colorsAttributesAsKeywords() {
        let tokens = CodeBlockViewLogic.tokens(in: "@State private var isOn = false")

        #expect(tokens == [
            token(.keyword, "@State"),
            token(.plain, " "),
            token(.keyword, "private"),
            token(.plain, " "),
            token(.keyword, "var"),
            token(.plain, " isOn = "),
            token(.keyword, "false"),
        ])
    }

    @Test func runsAnUnterminatedStringToTheEndOfTheLine() {
        let tokens = CodeBlockViewLogic.tokens(in: #"print("open // still text"#)

        #expect(tokens == [token(.plain, "print("), token(.string, #""open // still text"#)])
    }

    @Test(arguments: [
        #"let s = "a \"b\" c" // d"#,
        "    guard let x = items.first else { return }",
        "@Observable final class Model_2 { var n = 0.5 }",
        "",
    ])
    func keepsEveryCharacterOfTheLine(_ line: String) {
        let tokens = CodeBlockViewLogic.tokens(in: line)

        #expect(tokens.map(\.text).joined() == line)
    }

    // MARK: - Lines

    @Test func splitsCodeIntoLinesKeepingBlankOnes() {
        #expect(CodeBlockViewLogic.lines(of: "a\n\nb") == ["a", "", "b"])
    }

    @Test func ignoresOneTrailingNewline() {
        #expect(CodeBlockViewLogic.lines(of: "a\nb\n") == ["a", "b"])
    }

    @Test func treatsCarriageReturnAndNewlineAsOneBreak() {
        #expect(CodeBlockViewLogic.lines(of: "a\r\nb") == ["a", "b"])
    }

    @Test func givesEmptyCodeOneEmptyLine() {
        #expect(CodeBlockViewLogic.lines(of: "") == [""])
    }
}
