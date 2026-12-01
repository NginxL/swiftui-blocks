// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// An LED sign that scrolls a message across a panel of round dots.
///
/// The lit dots glow in `color` and the unlit ones stay faintly visible, like a departures board.
/// The letters come from a five by seven dot font: capital letters, digits and common
/// punctuation. Lowercase letters show as capitals, accents are dropped, curly quotes, dashes and
/// the ellipsis use the straight glyphs, and any other character is a solid block. The panel fills the width it is given, is seven dots tall, and keeps reading
/// left to right in a right-to-left layout.
///
/// When it does not scroll, or with Reduce Motion on, the message stands still and centered, in
/// pages that change with a fade when it is wider than the panel. VoiceOver reads the message.
struct DotMatrixTicker: View {
    /// The text on the sign.
    let message: String
    /// Whether the message scrolls toward the left, or stands still and centered.
    var scrolls: Bool = true
    /// The diameter of a dot, in points. It grows with Dynamic Type, up to twice as large.
    ///
    /// It must be positive: a size under half a point is drawn as half a point.
    var dotSize: CGFloat = 5
    /// The color of the lit dots and of their glow.
    var color: Color = Color(red: 1, green: 0.67, blue: 0.12)
    /// The color of the unlit dots. When `nil`, `color` at a low opacity.
    var unlitColor: Color? = nil
    /// How fast the message scrolls, in dots per second. 0 keeps it still.
    var speed: Double = 16

    @ScaledMetric(relativeTo: .body) private var textScale = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var columnCount = 0
    @State private var start = Date.now

    private let gapColumns = 12
    private let pageDuration = 3.0

    var body: some View {
        let dot = DotMatrixTickerLogic.dotDiameter(size: dotSize, scale: textScale)
        let pitch = dot * 1.4

        Group {
            if scrolls && speed > 0 && !reduceMotion {
                scrolling(dot: dot, pitch: pitch)
            } else {
                paged(dot: dot, pitch: pitch)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: pitch * CGFloat(DotMatrixTickerLogic.rows))
        .onGeometryChange(for: Int.self) { proxy in
            DotMatrixTickerLogic.columnCount(width: proxy.size.width, pitch: pitch)
        } action: { columnCount = $0 }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement()
        .accessibilityLabel(message)
        .accessibilityAddTraits(.isStaticText)
        .task(id: message) { start = .now }
    }

    private var unlit: Color {
        unlitColor ?? color.opacity(0.14)
    }

    private func scrolling(dot: CGFloat, pitch: CGFloat) -> some View {
        let columns = DotMatrixTickerLogic.columns(of: message)
        let width = columnCount
        let gap = gapColumns
        let start = start
        let speed = speed
        let lit = color
        let unlit = unlit

        return TimelineView(.periodic(from: start, by: 1 / speed)) { context in
            let offset = Int((context.date.timeIntervalSince(start) * speed).rounded())

            DotMatrixTickerDots(
                columns: DotMatrixTickerLogic.window(of: columns, offset: max(offset, 0), width: width, gap: gap),
                dot: dot,
                pitch: pitch,
                lit: lit,
                unlit: unlit
            )
        }
    }

    private func paged(dot: CGFloat, pitch: CGFloat) -> some View {
        let width = columnCount
        let pages = width > 0 ? DotMatrixTickerLogic.pages(of: message, width: width) : []
        let start = start
        let duration = pageDuration
        let lit = color
        let unlit = unlit

        return ZStack {
            DotMatrixTickerDots(columns: Array(repeating: 0, count: width), dot: dot, pitch: pitch, lit: nil, unlit: unlit)

            TimelineView(.periodic(from: start, by: duration)) { context in
                let elapsed = max(context.date.timeIntervalSince(start), 0)
                let index = pages.isEmpty ? 0 : Int(elapsed / duration + 0.01) % pages.count

                ZStack {
                    if let page = pages.indices.contains(index) ? pages[index] : nil {
                        DotMatrixTickerDots(
                            columns: DotMatrixTickerLogic.centered(DotMatrixTickerLogic.columns(of: page), width: width),
                            dot: dot,
                            pitch: pitch,
                            lit: lit,
                            unlit: nil
                        )
                        .id(index)
                        .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.6), value: index)
            }
        }
    }
}

/// The dots of the visible columns, drawn in one `Canvas`: the unlit ones, then the lit ones
/// with a blurred copy under them for the glow. The `Canvas` reaches a dot past the panel on
/// every side so the glow of the edge dots is not cut off.
private struct DotMatrixTickerDots: View {
    let columns: [UInt8]
    let dot: CGFloat
    let pitch: CGFloat
    let lit: Color?
    let unlit: Color?

    var body: some View {
        let columns = columns
        let dot = dot
        let pitch = pitch
        let lit = lit
        let unlit = unlit

        Canvas { context, size in
            let originX = (size.width - pitch * CGFloat(columns.count)) / 2
            let originY = (size.height - pitch * CGFloat(DotMatrixTickerLogic.rows)) / 2
            let inset = (pitch - dot) / 2
            var litDots = Path()
            var unlitDots = Path()

            for (column, mask) in columns.enumerated() {
                for row in 0..<DotMatrixTickerLogic.rows {
                    let rect = CGRect(
                        x: originX + CGFloat(column) * pitch + inset,
                        y: originY + CGFloat(row) * pitch + inset,
                        width: dot,
                        height: dot
                    )
                    if mask & (1 << row) != 0 {
                        litDots.addEllipse(in: rect)
                    } else {
                        unlitDots.addEllipse(in: rect)
                    }
                }
            }

            if let unlit {
                context.fill(unlitDots, with: .color(unlit))
            }
            if let lit {
                context.drawLayer { glow in
                    glow.addFilter(.blur(radius: dot * 0.7))
                    glow.fill(litDots, with: .color(lit))
                }
                context.fill(litDots, with: .color(lit))
            }
        }
        .padding(-dot)
    }
}

/// The font and the arithmetic of the sign. A column is a `UInt8` whose lowest bit is the top dot.
nonisolated enum DotMatrixTickerLogic {
    static let rows = 7
    static let glyphWidth = 5
    static let spaceWidth = 3

    /// Every glyph as seven rows of five dots, top first, `#` for a lit dot.
    static let glyphs: [Character: String] = [
        "A": ".###. #...# #...# ##### #...# #...# #...#",
        "B": "####. #...# #...# ####. #...# #...# ####.",
        "C": ".###. #...# #.... #.... #.... #...# .###.",
        "D": "####. #...# #...# #...# #...# #...# ####.",
        "E": "##### #.... #.... ####. #.... #.... #####",
        "F": "##### #.... #.... ####. #.... #.... #....",
        "G": ".###. #...# #.... #.### #...# #...# .####",
        "H": "#...# #...# #...# ##### #...# #...# #...#",
        "I": ".###. ..#.. ..#.. ..#.. ..#.. ..#.. .###.",
        "J": "..### ...#. ...#. ...#. ...#. #..#. .##..",
        "K": "#...# #..#. #.#.. ##... #.#.. #..#. #...#",
        "L": "#.... #.... #.... #.... #.... #.... #####",
        "M": "#...# ##.## #.#.# #.#.# #...# #...# #...#",
        "N": "#...# #...# ##..# #.#.# #..## #...# #...#",
        "O": ".###. #...# #...# #...# #...# #...# .###.",
        "P": "####. #...# #...# ####. #.... #.... #....",
        "Q": ".###. #...# #...# #...# #.#.# #..#. .##.#",
        "R": "####. #...# #...# ####. #.#.. #..#. #...#",
        "S": ".#### #.... #.... .###. ....# ....# ####.",
        "T": "##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#..",
        "U": "#...# #...# #...# #...# #...# #...# .###.",
        "V": "#...# #...# #...# #...# #...# .#.#. ..#..",
        "W": "#...# #...# #...# #.#.# #.#.# #.#.# .#.#.",
        "X": "#...# #...# .#.#. ..#.. .#.#. #...# #...#",
        "Y": "#...# #...# .#.#. ..#.. ..#.. ..#.. ..#..",
        "Z": "##### ....# ...#. ..#.. .#... #.... #####",
        "0": ".###. #...# #..## #.#.# ##..# #...# .###.",
        "1": "..#.. .##.. ..#.. ..#.. ..#.. ..#.. .###.",
        "2": ".###. #...# ....# ...#. ..#.. .#... #####",
        "3": "##### ...#. ..#.. ...#. ....# #...# .###.",
        "4": "...#. ..##. .#.#. #..#. ##### ...#. ...#.",
        "5": "##### #.... ####. ....# ....# #...# .###.",
        "6": "..##. .#... #.... ####. #...# #...# .###.",
        "7": "##### ....# ...#. ..#.. .#... .#... .#...",
        "8": ".###. #...# #...# .###. #...# #...# .###.",
        "9": ".###. #...# #...# .#### ....# ...#. .##..",
        " ": "..... ..... ..... ..... ..... ..... .....",
        ".": "..... ..... ..... ..... ..... .##.. .##..",
        ",": "..... ..... ..... ..... .##.. ..#.. .#...",
        ":": "..... .##.. .##.. ..... .##.. .##.. .....",
        ";": "..... .##.. .##.. ..... .##.. ..#.. .#...",
        "!": "..#.. ..#.. ..#.. ..#.. ..#.. ..... ..#..",
        "?": ".###. #...# ....# ...#. ..#.. ..... ..#..",
        "-": "..... ..... ..... .###. ..... ..... .....",
        "+": "..... ..#.. ..#.. ##### ..#.. ..#.. .....",
        "/": "..... ....# ...#. ..#.. .#... #.... .....",
        "'": ".##.. ..#.. .#... ..... ..... ..... .....",
        "\"": ".#.#. .#.#. .#.#. ..... ..... ..... .....",
        "(": "...#. ..#.. .#... .#... .#... ..#.. ...#.",
        ")": ".#... ..#.. ...#. ...#. ...#. ..#.. .#...",
        "&": ".##.. #..#. #.#.. .#... #.#.# #..#. .##.#",
        "%": "##... ##..# ...#. ..#.. .#... #..## ...##",
        "#": ".#.#. .#.#. ##### .#.#. ##### .#.#. .#.#.",
        "=": "..... ..... ##### ..... ##### ..... .....",
        "<": "...#. ..#.. .#... #.... .#... ..#.. ...#.",
        ">": ".#... ..#.. ...#. ....# ...#. ..#.. .#...",
        "*": "..... ..#.. #.#.# .###. #.#.# ..#.. .....",
        "_": "..... ..... ..... ..... ..... ..... #####",
    ]

    /// The typographic punctuation that a text field types, drawn with the straight glyphs.
    private static let straightPunctuation: [Character: String] = [
        "‘": "'", "’": "'", "“": "\"", "”": "\"", "–": "-", "—": "-", "…": "...",
    ]

    static let smallestDot: CGFloat = 0.5

    /// The diameter of a dot: `size` grown by the Dynamic Type `scale` up to twice, and never
    /// smaller than ``smallestDot``, so a zero, negative or infinite size cannot break the layout.
    static func dotDiameter(size: CGFloat, scale: CGFloat) -> CGFloat {
        (size.isFinite ? max(size, smallestDot) : smallestDot) * min(scale, 2)
    }

    /// The whole columns of `pitch` points that fit in `width`, or 0 when either is not positive.
    static func columnCount(width: CGFloat, pitch: CGFloat) -> Int {
        let count = (width / pitch).rounded(.down)
        return pitch > 0 && count.isFinite && count > 0 ? Int(count) : 0
    }

    private static let font = glyphs.mapValues(columns(ofGlyph:))
    private static let block = [UInt8](repeating: 0x7F, count: glyphWidth)

    /// The columns of `text`, one blank column between characters.
    static func columns(of text: String) -> [UInt8] {
        var result: [UInt8] = []
        let capitals = text.folding(options: .diacriticInsensitive, locale: nil).uppercased()
        for character in capitals.flatMap({ straightPunctuation[$0] ?? String($0) }) {
            if !result.isEmpty {
                result.append(0)
            }
            result += font[character] ?? block
        }
        return result
    }

    /// The `width` columns seen at `offset`, on a loop of the message and `gap` blank columns
    /// that is never shorter than the panel, so a short message does not show twice.
    static func window(of columns: [UInt8], offset: Int, width: Int, gap: Int) -> [UInt8] {
        guard width > 0 else { return [] }
        let lap = max(columns.count + gap, width)
        return (0..<width).map { index in
            let position = ((offset + index) % lap + lap) % lap
            return position < columns.count ? columns[position] : 0
        }
    }

    /// `columns` in the middle of `width` columns, cut at the end when they do not fit.
    static func centered(_ columns: [UInt8], width: Int) -> [UInt8] {
        guard columns.count < width else { return Array(columns.prefix(max(width, 0))) }
        let leading = (width - columns.count) / 2
        return [UInt8](repeating: 0, count: leading) + columns
            + [UInt8](repeating: 0, count: width - columns.count - leading)
    }

    /// `text` split into pages that fit in `width` columns, between words where it can.
    static func pages(of text: String, width: Int) -> [String] {
        var pages: [String] = []
        var page = ""
        for word in text.split(separator: " ") {
            for piece in pieces(of: String(word), width: width) {
                let joined = page.isEmpty ? piece : page + " " + piece
                if page.isEmpty || columns(of: joined).count <= width {
                    page = joined
                } else {
                    pages.append(page)
                    page = piece
                }
            }
        }
        return pages + [page]
    }

    private static func pieces(of word: String, width: Int) -> [String] {
        var pieces: [String] = []
        var piece = ""
        for character in word {
            if !piece.isEmpty, columns(of: piece + String(character)).count > width {
                pieces.append(piece)
                piece = ""
            }
            piece.append(character)
        }
        return pieces + [piece]
    }

    private static func columns(ofGlyph glyph: String) -> [UInt8] {
        let lines = glyph.split(separator: " ").map(Array.init)
        let columns = (0..<glyphWidth).map { column in
            lines.indices.reduce(UInt8(0)) { mask, row in
                lines[row][column] == "#" ? mask | UInt8(1 << row) : mask
            }
        }
        guard let first = columns.firstIndex(where: { $0 != 0 }),
              let last = columns.lastIndex(where: { $0 != 0 })
        else { return [UInt8](repeating: 0, count: spaceWidth) }
        return Array(columns[first...last])
    }
}

// MARK: - Demo

struct DotMatrixTickerDemo: View {
    private let green = Color(red: 0.35, green: 1, blue: 0.45)

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Departures", systemImage: "tram.fill")
                        .font(.title2.bold())
                    Text("Platform 4, northbound")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 14) {
                    DotMatrixTicker(message: "AIRPORT 12:45", scrolls: false, dotSize: 5.5)
                    divider
                    DotMatrixTicker(message: "Calling at Mill Lane, Old Town, Park Road and Airport")
                    divider
                    DotMatrixTicker(message: "Next: Old Town 12:58 - Park Road 13:04", dotSize: 3, color: green, speed: 12)
                }
                .padding(.vertical, 18)
                .padding(.horizontal, 14)
                .background(Color(white: 0.05), in: .rect(cornerRadius: 18))
                .overlay {
                    RoundedRectangle(cornerRadius: 18)
                        .strokeBorder(Color(white: 0.22), lineWidth: 3)
                }
                .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
                .environment(\.colorScheme, .dark)

                Label("Doors open on the left", systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(.white.opacity(0.08))
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

#Preview {
    DotMatrixTickerDemo()
}
