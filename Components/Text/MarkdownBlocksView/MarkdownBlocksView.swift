// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A view that renders the blocks of a Markdown text, such as a chat answer or release notes.
///
/// It understands headings of three levels, paragraphs with bold, italic, inline code and links,
/// bulleted and numbered lists with one level of nesting, block quotes, fenced code, horizontal
/// rules and task items written `- [ ]` or `- [x]`. Anything else, like a table or a fourth level
/// of heading, shows as plain text. A small parser in this file turns the text into
/// ``MarkdownBlocksViewBlock`` values, again only when ``markdown`` changes, and each block is an
/// ordinary view: it scales with Dynamic Type, mirrors right to left and reads well with
/// VoiceOver, which hears each heading as a heading of its level. Fenced code keeps a left-to-right
/// layout and scrolls sideways instead of wrapping. Links open through the `openURL` action of the
/// environment.
struct MarkdownBlocksView: View {
    /// The Markdown text to render. Lines may end with `\n` or `\r\n`.
    let markdown: String
    /// The color of links, of the bar beside a quote, of the box of a task item and of the tint
    /// behind fenced code.
    var tint: Color = .accentColor
    /// The space between two blocks, in points.
    var spacing: CGFloat = 12

    @State private var cache = Cache()
    @ScaledMetric(relativeTo: .body) private var markerWidth: CGFloat = 20

    private let markerSpacing: CGFloat = 6
    private let codeInset: CGFloat = 12

    var body: some View {
        let blocks = cache.blocks(for: markdown)

        VStack(alignment: .leading, spacing: spacing) {
            ForEach(blocks.indices, id: \.self) { index in
                block(blocks[index])
            }
        }
        .tint(tint)
    }

    @ViewBuilder
    private func block(_ block: MarkdownBlocksViewBlock) -> some View {
        switch block {
        case .heading(let level, let text):
            Text(text)
                .font(level == 1 ? .title2.bold() : level == 2 ? .title3.weight(.semibold) : .headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityHeading(level == 1 ? .h1 : level == 2 ? .h2 : .h3)
                .padding(.top, level == 1 ? 0 : markerSpacing)
        case .paragraph(let text):
            Text(text)
        case .list(let items):
            VStack(alignment: .leading, spacing: markerSpacing) {
                ForEach(items.indices, id: \.self) { index in
                    row(items[index], isNested: false)
                    ForEach(items[index].children.indices, id: \.self) { child in
                        row(items[index].children[child], isNested: true)
                            .padding(.leading, markerWidth + markerSpacing)
                    }
                }
            }
        case .quote(let paragraphs):
            VStack(alignment: .leading, spacing: markerSpacing) {
                ForEach(paragraphs.indices, id: \.self) { index in
                    Text(paragraphs[index])
                }
            }
            .foregroundStyle(.secondary)
            .padding(.leading, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(tint)
                    .frame(width: 3)
            }
        case .code(let language, let code):
            codeBox(language: language, code: code)
        case .rule:
            Divider()
                .padding(.vertical, 4)
        }
    }

    private func row(_ item: MarkdownBlocksViewListItem, isNested: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: markerSpacing) {
            marker(item.marker, isNested: isNested)
                .frame(minWidth: markerWidth, alignment: .trailing)

            Text(item.text)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func marker(_ marker: MarkdownBlocksViewMarker, isNested: Bool) -> some View {
        switch marker {
        case .bullet:
            Text(verbatim: isNested ? "◦" : "•")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        case .number(let number):
            Text("\(number).")
                .monospacedDigit()
                .foregroundStyle(.secondary)
        case .task(let isDone):
            Image(systemName: "square")
                .hidden()
                .overlay {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(isDone ? tint.opacity(0.15) : .clear)
                        .strokeBorder(isDone ? AnyShapeStyle(tint) : AnyShapeStyle(.secondary), lineWidth: 1.5)
                        .overlay {
                            if isDone {
                                Checkmark()
                                    .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                                    .padding(4.5)
                            }
                        }
                        .padding(1)
                }
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityLabel(isDone ? Text("Completed") : Text("Not completed"))
        }
    }

    private func codeBox(language: String?, code: String) -> some View {
        VStack(alignment: .leading, spacing: markerSpacing) {
            if let language {
                Text(verbatim: language)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, codeInset)
            }

            ScrollView(.horizontal) {
                Text(verbatim: code)
                    .font(.system(.footnote, design: .monospaced))
                    .fixedSize()
                    .padding(.horizontal, codeInset)
                    .padding(.bottom, 10)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
        .padding(.top, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.08), in: .rect(cornerRadius: codeInset, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: codeInset, style: .continuous)
                .strokeBorder(tint.opacity(0.18))
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [language, code].compactMap(\.self).joined(separator: ", ")))
    }

    nonisolated private struct Checkmark: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.38, y: rect.maxY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            }
        }
    }

    private final class Cache {
        private var source: String?
        private var blocks: [MarkdownBlocksViewBlock] = []

        func blocks(for markdown: String) -> [MarkdownBlocksViewBlock] {
            if markdown != source {
                source = markdown
                blocks = MarkdownBlocksViewLogic.blocks(from: markdown)
            }
            return blocks
        }
    }
}

/// One block of a Markdown text, as ``MarkdownBlocksView`` draws it.
nonisolated enum MarkdownBlocksViewBlock: Equatable, Sendable {
    /// A heading of level 1, 2 or 3, written with as many `#` and a space.
    case heading(level: Int, text: AttributedString)
    /// Lines of text that follow each other, joined with a space.
    case paragraph(AttributedString)
    /// Items that follow each other, with or without blank lines between them.
    case list([MarkdownBlocksViewListItem])
    /// Lines that start with `>`, as paragraphs split by an empty `>` line.
    case quote([AttributedString])
    /// The lines between two fences of three backticks or tildes, untouched, and the first word
    /// after the opening fence.
    case code(language: String?, code: String)
    /// A line of three or more `-`, `*` or `_`.
    case rule
}

/// An item of a Markdown list, with the items nested under it.
nonisolated struct MarkdownBlocksViewListItem: Equatable, Sendable {
    /// What is drawn before the text.
    var marker: MarkdownBlocksViewMarker
    /// The text of the item, with its inline styles.
    var text: AttributedString
    /// The items indented under this one. They never have children of their own.
    var children: [MarkdownBlocksViewListItem] = []
}

/// What is drawn before the text of a list item.
nonisolated enum MarkdownBlocksViewMarker: Equatable, Sendable {
    /// A bullet, for `-`, `*` or `+`.
    case bullet
    /// A number: the one written on the first item of a run, then one more for each item.
    case number(Int)
    /// A checkbox, for `- [ ]` and `- [x]`.
    case task(isDone: Bool)
}

nonisolated enum MarkdownBlocksViewLogic {
    private static let maxHeadingLevel = 3
    private static let maxNumberDigits = 9
    private static let minFenceLength = 3

    private struct Fence {
        let character: Character
        let length: Int
        let language: String?
    }

    private struct Item {
        let indent: Int
        let marker: MarkdownBlocksViewMarker
        let text: String
    }

    private struct RawItem {
        var item: Item
        var children: [Item] = []
    }

    /// The blocks of `markdown`, from first to last.
    static func blocks(from markdown: String) -> [MarkdownBlocksViewBlock] {
        let lines = markdown.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
        var blocks: [MarkdownBlocksViewBlock] = []
        var index = 0

        while index < lines.count {
            let line = trimmed(lines[index])

            if line.isEmpty {
                index += 1
            } else if let fence = fence(line) {
                var code: [String] = []
                index += 1
                while index < lines.count, !closes(fence, trimmed(lines[index])) {
                    code.append(lines[index])
                    index += 1
                }
                index += 1
                blocks.append(.code(language: fence.language, code: code.joined(separator: "\n")))
            } else if isRule(line) {
                blocks.append(.rule)
                index += 1
            } else if let found = heading(line) {
                blocks.append(.heading(level: found.level, text: inline(found.text)))
                index += 1
            } else if line.hasPrefix(">") {
                var paragraphs: [[String]] = [[]]
                while index < lines.count, let content = quoteContent(lines[index]) {
                    if content.isEmpty {
                        paragraphs.append([])
                    } else {
                        paragraphs[paragraphs.count - 1].append(content)
                    }
                    index += 1
                }
                blocks.append(.quote(paragraphs.filter { !$0.isEmpty }.map { inline($0.joined(separator: " ")) }))
            } else if item(lines[index]) != nil {
                blocks.append(.list(list(lines, from: &index)))
            } else {
                var parts = [line]
                index += 1
                while index < lines.count, !trimmed(lines[index]).isEmpty, !startsBlock(lines[index]) {
                    parts.append(trimmed(lines[index]))
                    index += 1
                }
                blocks.append(.paragraph(inline(parts.joined(separator: " "))))
            }
        }
        return blocks
    }

    /// The inline styles of `text`: bold, italic, code with a tinted background, and links. Any
    /// other syntax stays as it is written.
    static func inline(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        var result = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
        let codeRanges = result.runs.filter { $0.inlinePresentationIntent?.contains(.code) == true }.map(\.range)
        for range in codeRanges {
            result[range].swiftUI.backgroundColor = Color(.tertiarySystemFill)
        }
        return result
    }

    private static func list(_ lines: [String], from index: inout Int) -> [MarkdownBlocksViewListItem] {
        var items: [RawItem] = []

        while index < lines.count {
            let line = lines[index]
            if trimmed(line).isEmpty {
                var next = index
                while next < lines.count, trimmed(lines[next]).isEmpty { next += 1 }
                guard next < lines.count, item(lines[next]) != nil else { break }
                index = next
            } else if isRule(trimmed(line)) {
                break
            } else if let item = item(line) {
                if item.indent >= 2, !items.isEmpty {
                    items[items.count - 1].children.append(item)
                } else {
                    items.append(RawItem(item: item))
                }
                index += 1
            } else if startsBlock(line) || items.isEmpty {
                break
            } else {
                let last = items.count - 1
                if let child = items[last].children.last {
                    items[last].children[items[last].children.count - 1] = continued(child, with: line)
                } else {
                    items[last].item = continued(items[last].item, with: line)
                }
                index += 1
            }
        }

        let parents = numbered(items.map(\.item))
        return items.indices.map { position in
            MarkdownBlocksViewListItem(
                marker: parents[position].marker,
                text: inline(parents[position].text),
                children: numbered(items[position].children).map {
                    MarkdownBlocksViewListItem(marker: $0.marker, text: inline($0.text))
                }
            )
        }
    }

    private static func numbered(_ items: [Item]) -> [Item] {
        var result: [Item] = []
        for item in items {
            if case .number = item.marker, let previous = result.last, case .number(let number) = previous.marker {
                result.append(Item(indent: item.indent, marker: .number(number + 1), text: item.text))
            } else {
                result.append(item)
            }
        }
        return result
    }

    private static func continued(_ item: Item, with line: String) -> Item {
        Item(indent: item.indent, marker: item.marker, text: item.text + " " + trimmed(line))
    }

    private static func trimmed(_ line: String) -> String {
        line.trimmingCharacters(in: .whitespaces)
    }

    private static func startsBlock(_ line: String) -> Bool {
        let line = trimmed(line)
        return fence(line) != nil || isRule(line) || heading(line) != nil || line.hasPrefix(">") || item(line) != nil
    }

    private static func fence(_ line: String) -> Fence? {
        guard let character = line.first, character == "`" || character == "~" else { return nil }
        let length = line.prefix { $0 == character }.count
        let info = trimmed(String(line.dropFirst(length)))
        guard length >= minFenceLength, character == "~" || !info.contains("`") else { return nil }
        let language = info.split(separator: " ").first.map(String.init)
        return Fence(character: character, length: length, language: language)
    }

    private static func closes(_ fence: Fence, _ line: String) -> Bool {
        line.count >= fence.length && line.allSatisfy { $0 == fence.character }
    }

    private static func isRule(_ line: String) -> Bool {
        let marks = line.filter { $0 != " " && $0 != "\t" }
        guard let mark = marks.first, "-*_".contains(mark) else { return false }
        return marks.count >= minFenceLength && marks.allSatisfy { $0 == mark }
    }

    private static func heading(_ line: String) -> (level: Int, text: String)? {
        let level = line.prefix { $0 == "#" }.count
        let rest = line.dropFirst(level)
        guard (1...maxHeadingLevel).contains(level), rest.first == " " else { return nil }
        let text = trimmed(String(rest))
        return text.isEmpty ? nil : (level, text)
    }

    private static func quoteContent(_ line: String) -> String? {
        let line = trimmed(line)
        guard line.hasPrefix(">") else { return nil }
        return trimmed(String(line.dropFirst()))
    }

    private static func item(_ line: String) -> Item? {
        let indent = line.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
        let rest = line.drop { $0 == " " || $0 == "\t" }
        let marker: MarkdownBlocksViewMarker
        var body: Substring

        if let first = rest.first, "-*+".contains(first) {
            marker = .bullet
            body = rest.dropFirst()
        } else {
            let digits = rest.prefix(while: \.isASCII).prefix(while: \.isNumber)
            let after = rest.dropFirst(digits.count)
            guard (1...maxNumberDigits).contains(digits.count), let number = Int(digits),
                  let dot = after.first, dot == "." || dot == ")" else { return nil }
            marker = .number(number)
            body = after.dropFirst()
        }

        guard body.first == " " || body.first == "\t" else { return nil }
        var text = trimmed(String(body))
        guard !text.isEmpty else { return nil }

        if marker == .bullet, let box = ["[ ] ", "[x] ", "[X] "].first(where: text.hasPrefix) {
            text = trimmed(String(text.dropFirst(box.count)))
            return Item(indent: indent, marker: .task(isDone: box != "[ ] "), text: text)
        }
        return Item(indent: indent, marker: marker, text: text)
    }
}

// MARK: - Demo

struct MarkdownBlocksViewDemo: View {
    @State private var showsSource = false
    @State private var streamedLines = 4
    private let openingLines = 4
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var noteLines: [Substring] {
        releaseNote.split(separator: "\n", omittingEmptySubsequences: false)
    }

    private var shownNote: String {
        guard isAutoPlaying, !reduceMotion else { return releaseNote }
        return noteLines.prefix(streamedLines).joined(separator: "\n")
    }

    private let releaseNote = """
    # Paperleaf 4.2

    A **faster** editor, *calmer* sync and a few long-awaited fixes. The full list is on [the blog](https://example.com/notes).

    ## Highlights

    - **Offline mode** keeps every note on the device
      - Changes sync when you reconnect
      - Conflicts keep both versions
    - A new `⌘K` command palette
    - Shared folders open [twice as fast](https://example.com/folders)

    > Sync is now three times faster on large libraries.
    > Thanks to everyone who sent a report.

    ### For developers

    ```swift
    let note = try await store.note(id: noteID)
    note.pin(to: .top, animated: true)
    ```

    ---

    ### Coming next

    1. Shared templates
    2. Handwriting search
    - [x] Dark app icon
    - [ ] Widgets for the lock screen
    """

    var body: some View {
        ScrollView {
            Group {
                if showsSource {
                    Text(verbatim: shownNote)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .environment(\.layoutDirection, .leftToRight)
                } else {
                    MarkdownBlocksView(markdown: shownNote, tint: .indigo)
                }
            }
            .transition(reduceMotion ? .opacity : AnyTransition(.blurReplace))
            .padding(20)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(Color(.systemGroupedBackground))
        .safeAreaInset(edge: .bottom) {
            Toggle(isOn: $showsSource.animation(reduceMotion ? .easeInOut : .smooth)) {
                Label("Show Markdown source", systemImage: "chevron.left.forwardslash.chevron.right")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.bar, in: .capsule)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            while isAutoPlaying {
                let isComplete = streamedLines >= noteLines.count
                let pause = isComplete ? 4 : streamedLines == openingLines ? 2 : 0.3
                try? await Task.sleep(for: .seconds(pause))
                guard !Task.isCancelled, isAutoPlaying else { return }
                withAnimation(.smooth) { streamedLines = isComplete ? openingLines : streamedLines + 3 }
            }
        }
    }
}

/// Only for this demo: it sees every touch begin and lets it through to what was touched.
private struct DemoTouchObserver: UIGestureRecognizerRepresentable {
    let onTouch: () -> Void

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let recognizer = Recognizer()
        recognizer.onTouch = onTouch
        return recognizer
    }

    final class Recognizer: UIGestureRecognizer {
        var onTouch: () -> Void = {}

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            super.touchesBegan(touches, with: event)
            onTouch()
            state = .failed
        }
    }
}

#Preview {
    MarkdownBlocksViewDemo()
}
