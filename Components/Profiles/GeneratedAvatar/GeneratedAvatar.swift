// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// An avatar drawn from a name, the same every time for the same name.
///
/// It shows the initials on a gradient, or a symmetric five by five identicon, with the
/// background color picked by hashing ``seed`` (or ``name`` when there is no seed) into
/// ``palette``. The hash is written in this file, so an avatar stays the same between launches
/// and devices. The text and the pattern grow with ``size``, and the foreground is white or
/// black, whichever contrasts with the background. VoiceOver reads ``name``, or "Avatar" when it is empty.
struct GeneratedAvatar: View {
    /// The person's name, from which the initials come and which VoiceOver reads.
    let name: String
    /// A stable value to hash instead of `name`, such as an account id, so two people with the
    /// same name get different avatars. Nil hashes `name`.
    var seed: String? = nil
    /// Initials on a gradient, or a mirrored identicon.
    var style: GeneratedAvatarStyle = .initials
    /// A circle, or a square with rounded corners.
    var shape: GeneratedAvatarShape = .circle
    /// The width and height of the avatar, in points. The text and the pattern scale with it.
    var size: CGFloat = 44
    /// The background colors to pick from. Each becomes a soft gradient of itself.
    var palette: [Color] = GeneratedAvatarLogic.defaultPalette

    var body: some View {
        let side = max(size, 0)
        let key = seed ?? name
        let color = GeneratedAvatarLogic.color(for: key, in: palette)
        let cornerRadius = shape == .circle ? side / 2 : side * 0.24

        ZStack {
            LinearGradient(
                colors: GeneratedAvatarLogic.gradientColors(for: color),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            switch style {
            case .initials:
                initials(side: side)
            case .identicon:
                GeneratedAvatarIdenticonShape(cells: GeneratedAvatarLogic.identiconCells(for: key))
                    .frame(width: side * 0.6, height: side * 0.6)
            }
        }
        .foregroundStyle(GeneratedAvatarContrastingForeground(background: color))
        .frame(width: side, height: side)
        .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name.isEmpty ? Text("Avatar") : Text(name))
        .accessibilityAddTraits(.isImage)
    }

    @ViewBuilder
    private func initials(side: CGFloat) -> some View {
        let letters = GeneratedAvatarLogic.initials(of: name)
        if letters.isEmpty {
            Image(systemName: "person.fill")
                .font(.system(size: side * 0.46))
        } else {
            // A zero-width non-joiner keeps two Arabic initials from joining into one word.
            Text(letters.joined(separator: "\u{200C}"))
                .font(.system(size: side * 0.4, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(side * 0.12)
        }
    }
}

/// What a ``GeneratedAvatar`` draws on its background.
nonisolated enum GeneratedAvatarStyle: Hashable, Sendable {
    /// One or two letters from the name.
    case initials
    /// A five by five pattern mirrored around its vertical axis.
    case identicon
}

/// The outline of a ``GeneratedAvatar``.
nonisolated enum GeneratedAvatarShape: Hashable, Sendable {
    /// A circle.
    case circle
    /// A square with continuous rounded corners.
    case roundedSquare
}

/// The filled cells of an identicon, in a five by five grid that fills its frame.
nonisolated struct GeneratedAvatarIdenticonShape: Shape {
    let cells: [Bool]

    func path(in rect: CGRect) -> Path {
        let side = GeneratedAvatarLogic.identiconSide
        let cell = min(rect.width, rect.height) / CGFloat(side)
        var path = Path()
        for index in cells.indices where cells[index] {
            let row = CGFloat(index / side)
            let column = CGFloat(index % side)
            path.addRect(CGRect(x: rect.minX + column * cell, y: rect.minY + row * cell, width: cell, height: cell))
        }
        return path
    }
}

/// White or black, whichever reads better over the background color.
nonisolated struct GeneratedAvatarContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

/// The hash, the initials and the identicon of ``GeneratedAvatar``, kept apart from the view.
nonisolated enum GeneratedAvatarLogic {
    /// Ten fixed colors, the same in light and dark mode.
    ///
    /// White initials reach 4.5:1 on the eight darker ones and black on the two light ones, and
    /// at least 3:1 at either end of their gradient.
    static let defaultPalette: [Color] = [
        Color(red: 0.78, green: 0.29, blue: 0.27),
        Color(red: 0.76, green: 0.34, blue: 0.06),
        Color(red: 0.98, green: 0.78, blue: 0.25),
        Color(red: 0.16, green: 0.52, blue: 0.29),
        Color(red: 0.09, green: 0.51, blue: 0.53),
        Color(red: 0.18, green: 0.46, blue: 0.80),
        Color(red: 0.36, green: 0.38, blue: 0.85),
        Color(red: 0.55, green: 0.33, blue: 0.83),
        Color(red: 0.78, green: 0.28, blue: 0.47),
        Color(red: 0.50, green: 0.86, blue: 0.72),
    ]

    /// The number of rows and columns of an identicon.
    static let identiconSide = 5

    /// The 64-bit FNV-1a hash of the UTF-8 bytes of `text`, the same on every launch.
    ///
    /// The text is composed first (Unicode NFC), so an accent stored as its own mark hashes like
    /// the accented letter.
    static func hash(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.precomposedStringWithCanonicalMapping.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return hash
    }

    /// The index in a palette of `count` colors for `seed`, or 0 when `count` is not positive.
    static func paletteIndex(for seed: String, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return Int(hash(seed) % UInt64(count))
    }

    /// The two ends of the background gradient of `color`, a little lighter and a little darker.
    static func gradientColors(for color: Color) -> [Color] {
        [color.mix(with: .white, by: 0.18), color.mix(with: .black, by: 0.12)]
    }

    /// The color of `palette` for `seed`, or gray when `palette` is empty.
    static func color(for seed: String, in palette: [Color]) -> Color {
        palette.isEmpty ? .gray : palette[paletteIndex(for: seed, count: palette.count)]
    }

    /// One or two initials: the first letters of the first and last words.
    ///
    /// Punctuation before a letter is skipped, a word without a letter or a digit is ignored,
    /// and a name that starts with an emoji gets that emoji alone. A letter is uppercased only
    /// when its capital is a single character, so `ß` stays `ß`.
    static func initials(of name: String) -> [String] {
        let words = name.split(whereSeparator: { $0.isWhitespace })
        let firsts = words.compactMap { word in
            word.first { isEmoji($0) || $0.isLetter || $0.isNumber }
        }
        if let first = firsts.first, isEmoji(first) {
            return [String(first)]
        }
        let letters = firsts.filter { !isEmoji($0) }
        guard let first = letters.first else { return [] }
        let chosen = letters.count > 1 ? [first, letters[letters.count - 1]] : [first]
        return chosen.map { letter in
            let capital = String(letter).uppercased()
            return capital.count == 1 ? capital : String(letter)
        }
    }

    /// The 25 cells of the identicon of `seed`, row by row, mirrored left to right.
    ///
    /// Each row takes three bits, for its outer, inner and middle columns, from the high bits of
    /// the hash, which the palette index does not lean on.
    static func identiconCells(for seed: String) -> [Bool] {
        let side = identiconSide
        let bits = hash(seed) >> 40
        return (0..<side * side).map { index in
            let row = index / side
            let column = index % side
            let bit = row * (side + 1) / 2 + min(column, side - 1 - column)
            return (bits >> UInt64(bit)) & 1 == 1
        }
    }

    private static func isEmoji(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first else { return false }
        return scalar.properties.isEmojiPresentation
            || (scalar.properties.isEmoji && character.unicodeScalars.count > 1)
    }
}

// MARK: - Demo

struct GeneratedAvatarDemo: View {
    private struct Person: Identifiable {
        let name: String
        let role: LocalizedStringResource
        var id: String { name }
    }

    private let people = [
        Person(name: "Lucía Fernández", role: "Design"),
        Person(name: "Omar Haddad", role: "Product"),
        Person(name: "Sofia Lindqvist", role: "Research"),
        Person(name: "Kenji Watanabe", role: "Engineering"),
        Person(name: "Julia Novak", role: "Support"),
        Person(name: "Priya Raman", role: "Data"),
        Person(name: "Nora Lund", role: "Marketing"),
        Person(name: "ليلى حداد", role: "Finance"),
        Person(name: "王芳", role: "Engineering"),
        Person(name: "יעל כהן", role: "Legal"),
        Person(name: "🌵 Desert Crew", role: "Shared inbox"),
        Person(name: "jo.marsh", role: "Guest"),
    ]

    private let samples = ["Iris Calloway", "Bruno Mendes", "Ezra Quinn", "🐙 Octo Team", "Diego Castro"]

    @State private var name = "Iris Calloway"
    @State private var shape = GeneratedAvatarShape.circle
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @ScaledMetric private var rowSize: CGFloat = 44
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 24) {
                        GeneratedAvatar(name: name, shape: shape, size: 96)
                        GeneratedAvatar(name: name, style: .identicon, shape: shape, size: 96)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }

                    TextField(text: $name) { Text("Name") }
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()

                    Picker("Shape", selection: $shape.animation(shapeAnimation)) {
                        Text("Circle").tag(GeneratedAvatarShape.circle)
                        Text("Rounded square").tag(GeneratedAvatarShape.roundedSquare)
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text("The same name always gives the same avatar.")
                }

                Section("Team") {
                    ForEach(people) { person in
                        row(for: person)
                    }
                }
            }
            .navigationTitle("People")
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                step += 1
                name = samples[step % samples.count]
                if step % 2 == 0 {
                    withAnimation(shapeAnimation) {
                        shape = shape == .circle ? .roundedSquare : .circle
                    }
                }
            }
        }
    }

    private var shapeAnimation: Animation? {
        reduceMotion ? nil : .smooth(duration: 0.35)
    }

    private func row(for person: Person) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))

        return layout {
            HStack(spacing: 8) {
                GeneratedAvatar(name: person.name, shape: shape, size: rowSize)
                GeneratedAvatar(name: person.name, style: .identicon, shape: shape, size: rowSize)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(person.name)
                    .font(.body.weight(.medium))
                Text(person.role)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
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
    GeneratedAvatarDemo()
}
