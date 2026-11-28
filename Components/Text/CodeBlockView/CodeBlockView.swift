// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import UIKit

/// A card that shows a snippet of code with its language, numbered lines and a copy button.
///
/// The line numbers stay in a gutter while lines too long for the card scroll sideways. Swift-like
/// code is colored by a small tokenizer: keywords and attributes, strings, numbers, `//` comments,
/// and types by their capital letter, in colors that change between light and dark mode. Each
/// line is read on its own, so a block comment or a string that spans lines is not recognized.
/// The code is always laid out left to right, also in a right-to-left layout, and VoiceOver reads
/// it as one text with its language. The copy button puts the code on the pasteboard, turns into
/// a checkmark for a moment and announces Copied. With Reduce Motion the symbol crossfades.
struct CodeBlockView: View {
    /// The code to show and copy. Lines break at any line break, and one trailing break is ignored.
    let code: String
    /// The name of the language, shown in the header and read by VoiceOver before the code.
    var language: LocalizedStringResource = "Swift"
    /// The numbers of the lines to highlight, counting from 1.
    var highlightedLines: Set<Int> = []
    /// The color behind highlighted lines, drawn at a low opacity, and of the bar beside them.
    var highlightTint: Color = .yellow
    /// The text style of the code and its line numbers, in a monospaced design that scales with
    /// Dynamic Type.
    var textStyle: Font.TextStyle = .footnote

    @State private var copies = 0
    @State private var isCopied = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let inset: CGFloat = 14

    var body: some View {
        let lines = CodeBlockViewLogic.lines(of: code)

        VStack(spacing: 0) {
            header

            Divider()

            codeLines(lines)
        }
        .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: inset, style: .continuous))
        .clipShape(.rect(cornerRadius: inset, style: .continuous))
    }

    private var header: some View {
        HStack {
            Text(language)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Spacer()

            Button(action: copy) {
                Label {
                    if isCopied {
                        Text("Copied")
                    } else {
                        Text("Copy")
                    }
                } icon: {
                    Image(systemName: "doc.on.doc")
                        .hidden()
                        .overlay {
                            Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                                .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
                        }
                        .accessibilityHidden(true)
                }
                .font(.caption.weight(.medium))
                .padding(14)
                .contentShape(.rect)
                .padding(-14)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Copy"))
            .sensoryFeedback(.success, trigger: copies)
            .task(id: copies) {
                guard copies > 0 else { return }
                do {
                    try await Task.sleep(for: .seconds(1.5))
                } catch {
                    return
                }
                withAnimation(.smooth) { isCopied = false }
            }
        }
        .padding(.horizontal, inset)
        .padding(.vertical, 8)
    }

    private func codeLines(_ lines: [String]) -> some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .trailing, spacing: 0) {
                ForEach(lines.indices, id: \.self) { index in
                    Text(verbatim: String(index + 1))
                        .foregroundStyle(highlightedLines.contains(index + 1) ? .secondary : .tertiary)
                }
            }
            .padding(.leading, inset)
            .padding(.trailing, 10)

            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(lines.indices, id: \.self) { index in
                        Text(CodeBlockViewLogic.attributed(lines[index]))
                            .fixedSize()
                    }
                }
                .padding(.trailing, inset)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
        .background {
            VStack(spacing: 0) {
                ForEach(lines.indices, id: \.self) { index in
                    let isHighlighted = highlightedLines.contains(index + 1)

                    Text(verbatim: " ")
                        .hidden()
                        .frame(maxWidth: .infinity)
                        .background(isHighlighted ? highlightTint.opacity(0.18) : .clear, in: .rect)
                        .overlay(alignment: .leading) {
                            if isHighlighted {
                                Rectangle()
                                    .fill(highlightTint)
                                    .frame(width: 3)
                            }
                        }
                }
            }
        }
        .padding(.vertical, 10)
        .font(.system(textStyle, design: .monospaced))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityRepresentation {
            Text(verbatim: code)
                .accessibilityLabel(Text("\(language) code"))
                .accessibilityValue(Text(verbatim: code))
        }
    }

    private func copy() {
        UIPasteboard.general.string = code
        withAnimation(.smooth) { isCopied = true }
        copies += 1
        AccessibilityNotification.Announcement(String(localized: "Copied")).post()
    }
}

/// What a piece of a line of code is, which sets its color.
nonisolated enum CodeBlockViewTokenKind: Equatable {
    case plain, keyword, string, number, comment, type

    /// The color of the kind in light and dark mode, or `nil` for plain text, which keeps the
    /// primary color.
    var color: Color? {
        switch self {
        case .plain: nil
        case .keyword: Self.color(light: 0xA23293, dark: 0xFF8CC2)
        case .string: Self.color(light: 0xC4291C, dark: 0xFF8A70)
        case .number: Self.color(light: 0x2E3FD1, dark: 0xD9C66E)
        case .comment: Self.color(light: 0x5F6B76, dark: 0xA8B4BF)
        case .type: Self.color(light: 0x0F6F7F, dark: 0x6FD6E6)
        }
    }

    private static func color(light: Int, dark: Int) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat(hex >> 16 & 0xFF) / 255,
                green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

/// A run of characters of one kind in a line of code.
nonisolated struct CodeBlockViewToken: Equatable {
    let kind: CodeBlockViewTokenKind
    let text: String
}

/// How a ``CodeBlockView`` splits code into lines and colors each line.
nonisolated enum CodeBlockViewLogic {
    private static let keywords: Set<String> = [
        "actor", "any", "as", "associatedtype", "async", "await", "break", "case", "catch", "class",
        "continue", "default", "defer", "deinit", "do", "else", "enum", "extension", "false",
        "fileprivate", "final", "for", "func", "get", "guard", "if", "import", "in", "init", "inout",
        "internal", "is", "lazy", "let", "mutating", "nil", "nonisolated", "open", "override",
        "private", "protocol", "public", "repeat", "return", "self", "Self", "set", "some", "static",
        "struct", "subscript", "super", "switch", "throw", "throws", "true", "try", "typealias",
        "var", "weak", "where", "while",
    ]

    /// The lines of the code, split at any line break, keeping blank lines and dropping one
    /// trailing break. Empty code has one empty line.
    static func lines(of code: String) -> [String] {
        var lines = code.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
        if lines.count > 1, lines.last == "" {
            lines.removeLast()
        }
        return lines
    }

    /// The tokens of one line, in order, whose texts joined give the line back. Neighbouring
    /// plain characters form one token.
    ///
    /// A word is a keyword only when the whole word is one, so `letter` stays plain. A word that
    /// starts with `@` or `#` is an attribute, colored as a keyword, and a word that starts with
    /// a capital letter is a type. A string ends at a quote that is not escaped, or at the end of
    /// the line.
    static func tokens(in line: String) -> [CodeBlockViewToken] {
        let characters = Array(line)
        var tokens: [CodeBlockViewToken] = []
        var index = 0

        while index < characters.count {
            let start = index
            let character = characters[index]
            let next = index + 1 < characters.count ? characters[index + 1] : nil
            var kind = CodeBlockViewTokenKind.plain

            if character == "/", next == "/" {
                index = characters.count
                kind = .comment
            } else if character == "\"" {
                index += 1
                while index < characters.count, characters[index] != "\"" {
                    index += characters[index] == "\\" ? 2 : 1
                }
                index = min(index + 1, characters.count)
                kind = .string
            } else if isDigit(character) {
                index = endOfNumber(in: characters, from: index)
                kind = .number
            } else if isIdentifierStart(character) || ("@#".contains(character) && next.map(isIdentifierStart) == true) {
                index += 1
                while index < characters.count, isIdentifierStart(characters[index]) || isDigit(characters[index]) {
                    index += 1
                }
                kind = wordKind(String(characters[start..<index]))
            } else {
                index += 1
            }

            let text = String(characters[start..<index])
            if kind == .plain, let last = tokens.last, last.kind == .plain {
                tokens[tokens.count - 1] = CodeBlockViewToken(kind: .plain, text: last.text + text)
            } else {
                tokens.append(CodeBlockViewToken(kind: kind, text: text))
            }
        }
        return tokens
    }

    private static func wordKind(_ word: String) -> CodeBlockViewTokenKind {
        if word.hasPrefix("@") || word.hasPrefix("#") || keywords.contains(word) {
            .keyword
        } else if word.first?.isUppercase == true {
            .type
        } else {
            .plain
        }
    }

    private static func endOfNumber(in characters: [Character], from start: Int) -> Int {
        var index = start
        let isHex = characters[index] == "0" && index + 1 < characters.count && characters[index + 1] == "x"
        if isHex {
            index += 2
        }

        func skipDigits() {
            while index < characters.count,
                  characters[index] == "_" || (isHex ? characters[index].isHexDigit : isDigit(characters[index])) {
                index += 1
            }
        }

        skipDigits()
        if !isHex, index + 1 < characters.count, characters[index] == ".", isDigit(characters[index + 1]) {
            index += 1
            skipDigits()
        }
        return index
    }

    private static func isDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    private static func isIdentifierStart(_ character: Character) -> Bool {
        character == "_" || character.isLetter
    }

    /// The line with each token in its color. A blank line keeps the height of a line.
    static func attributed(_ line: String) -> AttributedString {
        guard !line.isEmpty else { return AttributedString(" ") }

        var result = AttributedString()
        for token in tokens(in: line) {
            var part = AttributedString(token.text)
            part.foregroundColor = token.kind.color
            result += part
        }
        return result
    }
}

// MARK: - Demo

struct CodeBlockViewDemo: View {
    private let shortSnippet = #"""
    let names = ["Ada", "Grace", "Linus"]
    print("Hello, \(names[0])!") // Hello, Ada!
    """#

    private let longSnippet = #"""
    import SwiftUI

    @Observable final class CartModel {
        var items: [CartItem] = []
        var discount = 0.15
        let freeShippingFrom = 1_000

        var total: Double {
            let subtotal = items.reduce(0) { $0 + $1.price * Double($1.quantity) }
            return subtotal * (1 - discount) // the discount applies to the whole cart, before shipping
        }

        func add(_ item: CartItem, quantity: Int = 1) {
            guard quantity > 0, quantity <= 99 else { return }
            items.append(CartItem(name: item.name, price: item.price, quantity: quantity))
        }
    }
    """#

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Guides · Data flow")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tint)

                    Text("Keeping a cart total")
                        .font(.largeTitle.bold())
                }

                Text("Start with an array of values and print the first one.")
                    .foregroundStyle(.secondary)

                CodeBlockView(code: shortSnippet)

                Text("Then move the state into a model. The highlighted lines work out the total.")
                    .foregroundStyle(.secondary)

                CodeBlockView(code: longSnippet, highlightedLines: [8, 9, 10])
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .tint(.indigo)
    }
}

#Preview {
    CodeBlockViewDemo()
}
