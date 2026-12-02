// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// Text that finds its mentions, hashtags and web addresses, colors them and reports each tap.
///
/// It is one `Text` built from an `AttributedString` with links, so it wraps, scales with Dynamic
/// Type, follows the layout direction and lets VoiceOver reach every token through the Links
/// rotor. A tap goes to ``onTap`` instead of the browser.
///
/// A mention is `@` and a name, a hashtag is `#` and a word with at least one letter, and both end
/// at the first character that is not a letter, a digit or an underscore. Neither starts inside a
/// word, so `ana@example.com` and `issue#4` stay plain. A web address starts with `https://`,
/// `http://` or `www.` and ends at a space, leaving out a full stop, a comma or a closing bracket
/// that follows it.
struct LinkifiedText: View {
    /// The text to show and scan, such as the body of a post.
    let text: String
    /// The color of each mention.
    var mentionColor: Color = .indigo
    /// The color of each hashtag.
    var hashtagColor: Color = .pink
    /// The color of each web address, which is also underlined.
    var webAddressColor: Color = .blue
    /// Whether a tapped web address also opens in the browser after ``onTap`` runs.
    var opensWebAddresses = false
    /// Called with the token that was tapped.
    var onTap: (LinkifiedTextToken) -> Void = { _ in }

    var body: some View {
        let tokens = LinkifiedTextLogic.tokens(in: text)
        let colors = [LinkifiedTextKind.mention: mentionColor, .hashtag: hashtagColor, .webAddress: webAddressColor]
        let opensWebAddresses = opensWebAddresses
        let onTap = onTap

        Text(LinkifiedTextLogic.attributed(text, tokens: tokens) { colors[$0] ?? .accentColor })
            .environment(\.openURL, OpenURLAction { url in
                guard let token = LinkifiedTextLogic.token(for: url, in: tokens) else { return .systemAction }
                onTap(token)
                if opensWebAddresses, let address = token.url {
                    return .systemAction(address)
                }
                return .handled
            })
    }
}

/// The kind of a token that ``LinkifiedText`` finds.
nonisolated enum LinkifiedTextKind: String, CaseIterable, Sendable {
    case mention
    case hashtag
    case webAddress

    /// The name of the kind, to show or read aloud.
    var title: LocalizedStringResource {
        switch self {
        case .mention: "Mention"
        case .hashtag: "Hashtag"
        case .webAddress: "Web address"
        }
    }
}

/// A mention, a hashtag or a web address found in a text.
nonisolated struct LinkifiedTextToken: Equatable, Sendable {
    /// What the token is.
    let kind: LinkifiedTextKind
    /// The token as it appears in the text, with its `@` or `#`.
    let text: String
    /// Where the token is in the text.
    let range: Range<String.Index>

    /// The name of a mention or the word of a hashtag without its sign, or the whole web address.
    var value: String {
        kind == .webAddress ? text : String(text.dropFirst())
    }

    /// The address to open for a web address, with `https://` before one that starts with `www.`,
    /// or `nil` for a mention or a hashtag.
    var url: URL? {
        guard kind == .webAddress else { return nil }
        return URL(string: text.lowercased().hasPrefix("www.") ? "https://" + text : text)
    }
}

nonisolated enum LinkifiedTextLogic {
    private static let scheme = "linkified-text"
    private static let addressPrefixes = ["https://", "http://", "www."]
    private static let trailingPunctuation: Set<Character> = [".", ",", ";", ":", "!", "?", "'", "\"", "’", "”", ")", "]", "}"]
    private static let openers: [Character: Character] = [")": "(", "]": "[", "}": "{"]

    /// The mentions, hashtags and web addresses in `text`, from first to last.
    static func tokens(in text: String) -> [LinkifiedTextToken] {
        var tokens: [LinkifiedTextToken] = []
        var index = text.startIndex
        var previous: Character?

        while index < text.endIndex {
            if canStartToken(after: previous), let token = token(at: index, in: text) {
                tokens.append(token)
                previous = token.text.last
                index = token.range.upperBound
            } else {
                previous = text[index]
                index = text.index(after: index)
            }
        }
        return tokens
    }

    /// The text with a link on each token, in the color `color` gives its kind.
    static func attributed(
        _ text: String,
        tokens: [LinkifiedTextToken],
        color: (LinkifiedTextKind) -> Color
    ) -> AttributedString {
        var result = AttributedString(text)

        for (index, token) in tokens.enumerated() {
            guard let range = Range(token.range, in: result) else { continue }
            result[range].link = url(forTokenAt: index)
            result[range].foregroundColor = color(token.kind)
            if token.kind == .webAddress {
                result[range].underlineStyle = Text.LineStyle(pattern: .solid)
            }
        }
        return result
    }

    /// The link that stands for the token at `index`.
    static func url(forTokenAt index: Int) -> URL? {
        URL(string: "\(scheme)://token/\(index)")
    }

    /// The token a link made by ``url(forTokenAt:)`` stands for, or `nil` for any other link.
    static func token(for url: URL, in tokens: [LinkifiedTextToken]) -> LinkifiedTextToken? {
        guard url.scheme == scheme, url.host() == "token",
              let index = Int(url.lastPathComponent), tokens.indices.contains(index) else { return nil }
        return tokens[index]
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "_"
    }

    private static func canStartToken(after previous: Character?) -> Bool {
        guard let previous else { return true }
        return !isWordCharacter(previous) && previous != "@" && previous != "#"
    }

    private static func token(at index: String.Index, in text: String) -> LinkifiedTextToken? {
        let rest = text[index...]

        if let prefix = addressPrefixes.first(where: { rest.prefix($0.count).lowercased() == $0 }) {
            var address = rest[..<(rest.firstIndex(where: \.isWhitespace) ?? rest.endIndex)]
            while let last = address.last, trailingPunctuation.contains(last), !closesABracket(last, in: address) {
                address = address.dropLast()
            }
            guard address.count > prefix.count else { return nil }
            return LinkifiedTextToken(kind: .webAddress, text: String(address), range: address.startIndex..<address.endIndex)
        }

        guard let sign = rest.first, sign == "@" || sign == "#" else { return nil }
        let name = rest.dropFirst().prefix(while: isWordCharacter)
        guard !name.isEmpty, sign == "@" || name.contains(where: \.isLetter) else { return nil }
        return LinkifiedTextToken(
            kind: sign == "@" ? .mention : .hashtag,
            text: String(rest[..<name.endIndex]),
            range: index..<name.endIndex
        )
    }

    private static func closesABracket(_ last: Character, in address: Substring) -> Bool {
        guard let opener = openers[last] else { return false }
        return address.filter { $0 == opener }.count >= address.filter { $0 == last }.count
    }
}

// MARK: - Demo

struct LinkifiedTextDemo: View {
    @State private var lastTapped: LinkifiedTextToken?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let posts = [
        Post(name: "Maya Ortiz", initials: "MO", hue: .orange, time: "2m",
             body: "Shipping the new onboarding today with @leo and @sam_k. Notes are up at https://example.com/notes. #design #ios18"),
        Post(name: "Leo Brandt", initials: "LB", hue: .teal, time: "18m",
             body: "Mail me at leo@example.com, not here (@maya knows why). The prototype is at www.example.org/proto, feedback welcome! #prototype"),
        Post(name: "Sam Kim", initials: "SK", hue: .purple, time: "1h",
             body: "Day 12 of #100DaysOfSwift and issue#4 is finally fixed. Slides: https://example.net/talk (draft)."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Feed")
                    .font(.largeTitle.bold())
                    .padding(.horizontal, 4)
                    .accessibilityAddTraits(.isHeader)

                ForEach(posts) { post in
                    row(post)
                }

                lastTappedCard
                    .padding(.top, 8)
            }
            .padding(16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center, for: .alignment)
        .background(Color(.systemGroupedBackground))
    }

    private func row(_ post: Post) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(post.initials)
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(4)
                .frame(width: 44, height: 44)
                .background(post.hue.gradient, in: .circle)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(post.name)
                        .font(.subheadline.bold())
                    Spacer()
                    Text(post.time)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                LinkifiedText(text: post.body) { token in
                    lastTapped = token
                }
                .font(.subheadline)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
    }

    private var lastTappedCard: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol(for: lastTapped?.kind))
                .font(.title2.bold())
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .contentTransition(.symbolEffect(.replace))
                .background(tint(for: lastTapped?.kind).gradient, in: .rect(cornerRadius: 14))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                if let lastTapped {
                    Text(lastTapped.kind.title)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(lastTapped.value)
                        .font(.title3.bold())
                        .lineLimit(1)
                        .truncationMode(.middle)
                } else {
                    Text("Last tapped")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("Tap a mention, a tag or a link")
                        .font(.headline)
                }
            }
            .id(lastTapped?.text)
            .transition(reduceMotion ? .opacity : .push(from: .bottom))

            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
        .clipShape(.rect(cornerRadius: 18))
        .animation(.snappy, value: lastTapped?.text)
        .accessibilityElement(children: .combine)
    }

    private func tint(for kind: LinkifiedTextKind?) -> Color {
        switch kind {
        case .mention: .indigo
        case .hashtag: .pink
        case .webAddress: .blue
        case nil: .gray
        }
    }

    private func symbol(for kind: LinkifiedTextKind?) -> String {
        switch kind {
        case .mention: "at"
        case .hashtag: "number"
        case .webAddress: "link"
        case nil: "hand.tap"
        }
    }

    private struct Post: Identifiable {
        let name: String
        let initials: String
        let hue: Color
        let time: String
        let body: String

        var id: String { name }
    }
}

#Preview {
    LinkifiedTextDemo()
}
