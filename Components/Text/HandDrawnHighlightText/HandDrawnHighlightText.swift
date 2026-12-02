// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A paragraph whose marked phrases get a hand-drawn highlight, underline, wavy line or circle.
///
/// Put each phrase in square brackets, `"Plans in [minutes], not [hours](circle)."`, and name a
/// kind in parentheses after it to change the kind of that phrase. A name that is not a
/// ``HandDrawnHighlightTextKind`` stays in the text. The annotations draw one after another in
/// reading order, follow the words as they wrap over several lines, grow with Dynamic Type and
/// start from the right in a right-to-left script. Every stroke wobbles a little, the same way on
/// every redraw. With Reduce Motion on, each annotation fades in whole instead of being drawn.
/// VoiceOver reads the text without the markup.
struct HandDrawnHighlightText: View {
    /// The paragraph, with the phrases to annotate in square brackets.
    let text: LocalizedStringResource
    /// Whether the annotations show. Setting it to `true` draws them in order, and `false` erases them.
    var isDrawn = true
    /// The annotation of a phrase that does not name its own kind.
    var kind: HandDrawnHighlightTextKind = .highlight
    /// The color of the ink. A highlight lays it at 40% opacity so the text reads through it.
    var color: Color = .orange
    /// The width of the underline, wavy line and circle strokes, in points at the default text size.
    ///
    /// It grows with Dynamic Type. A highlight is as tall as the text instead.
    var lineWidth: CGFloat = 2.5
    /// The time between the start of one annotation and the start of the next, in seconds.
    var delay: Double = 0.55

    @State private var elapsed = 0.0
    @ScaledMetric private var scale: CGFloat = 1
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let drawDuration = 0.8

    var body: some View {
        let segments = HandDrawnHighlightTextLogic.segments(in: resolvedText, defaultKind: kind)
        let phraseCount = segments.filter { $0.kind != nil }.count
        let target = isDrawn ? HandDrawnHighlightTextLogic.totalDuration(count: phraseCount, delay: delay, duration: drawDuration) : 0

        styled(segments)
            .textRenderer(HandDrawnHighlightTextRenderer(
                elapsed: elapsed,
                delay: max(delay, 0),
                duration: drawDuration,
                color: color,
                lineWidth: lineWidth * scale,
                draws: !reduceMotion
            ))
            .task(id: target) {
                let animation: Animation = target > elapsed ? .linear(duration: target - elapsed) : .easeOut(duration: 0.3)
                withAnimation(animation) { elapsed = target }
            }
    }

    private var resolvedText: String {
        var resource = text
        resource.locale = locale
        return String(localized: resource)
    }

    private func styled(_ segments: [HandDrawnHighlightTextSegment]) -> Text {
        var interpolation = LocalizedStringKey.StringInterpolation(literalCapacity: 0, interpolationCount: segments.count)
        var index = 0
        for segment in segments {
            guard let kind = segment.kind else {
                interpolation.appendInterpolation(Text(verbatim: segment.text))
                continue
            }
            // Only the words carry the mark, so a phrase that wraps is not annotated past its last word on a line.
            for chunk in HandDrawnHighlightTextLogic.wordsAndSpaces(in: segment.text) {
                let piece = Text(verbatim: chunk)
                let isSpace = chunk.first?.isWhitespace == true
                interpolation.appendInterpolation(isSpace ? piece : piece.customAttribute(HandDrawnHighlightTextAttribute(index: index, kind: kind)))
            }
            index += 1
        }
        return Text(LocalizedStringKey(stringInterpolation: interpolation))
    }
}

/// The way a phrase is annotated.
nonisolated enum HandDrawnHighlightTextKind: String, CaseIterable, Sendable {
    /// A translucent marker stroke behind the words.
    case highlight
    /// A line under the words, drawn twice like a quick pen stroke.
    case underline
    /// A wavy line under the words.
    case wavy
    /// A loose loop around the words.
    case circle
}

// MARK: - Logic

nonisolated struct HandDrawnHighlightTextSegment: Equatable, Sendable {
    var text: String
    /// The annotation of the segment, or `nil` for plain text.
    var kind: HandDrawnHighlightTextKind?
}

nonisolated enum HandDrawnHighlightTextLogic {
    /// The plain and annotated pieces of `markup`, in order, without the brackets.
    ///
    /// A bracket that does not close, or that holds only spaces, stays in the text.
    static func segments(in markup: String, defaultKind: HandDrawnHighlightTextKind) -> [HandDrawnHighlightTextSegment] {
        var segments: [HandDrawnHighlightTextSegment] = []
        var plain = ""
        var rest = markup[...]

        while let open = rest.firstIndex(of: "[") {
            let start = rest.index(after: open)
            guard let close = rest[start...].firstIndex(of: "]") else { break }
            let phrase = rest[start..<close]
            guard !phrase.contains("["), !phrase.allSatisfy(\.isWhitespace) else {
                plain += rest[...open]
                rest = rest[start...]
                continue
            }

            plain += rest[..<open]
            rest = rest[rest.index(after: close)...]
            var kind = defaultKind
            if rest.first == "(", let end = rest.firstIndex(of: ")"),
               let named = HandDrawnHighlightTextKind(rawValue: String(rest[rest.index(after: rest.startIndex)..<end])) {
                kind = named
                rest = rest[rest.index(after: end)...]
            }

            if !plain.isEmpty { segments.append(.init(text: plain)) }
            plain = ""
            segments.append(.init(text: String(phrase), kind: kind))
        }

        plain += rest
        if !plain.isEmpty { segments.append(.init(text: plain)) }
        return segments
    }

    /// `text` cut where it changes between words and whitespace, keeping every character.
    static func wordsAndSpaces(in text: String) -> [String] {
        var chunks: [String] = []
        for character in text {
            if let last = chunks.last?.last, last.isWhitespace == character.isWhitespace {
                chunks[chunks.count - 1].append(character)
            } else {
                chunks.append(String(character))
            }
        }
        return chunks
    }

    /// The seconds from the first annotation starting to the last one finishing.
    static func totalDuration(count: Int, delay: Double, duration: Double) -> Double {
        count > 0 ? Double(count - 1) * max(delay, 0) + duration : 0
    }

    /// How much of annotation `index` is drawn, from 0 to 1, `elapsed` seconds after the first one started.
    static func progress(index: Int, elapsed: Double, delay: Double, duration: Double) -> Double {
        guard duration > 0 else { return elapsed >= Double(index) * delay ? 1 : 0 }
        let linear = min(max((elapsed - Double(index) * delay) / duration, 0), 1)
        return linear * linear * (3 - 2 * linear)
    }

    /// How much of each line of one annotation is drawn when `progress` of it is: lines fill in order, at one speed.
    static func fills(widths: [CGFloat], progress: Double) -> [Double] {
        let total = widths.reduce(0) { $0 + max($1, 0) }
        guard total > 0 else { return widths.map { _ in 0 } }
        var remaining = min(max(progress, 0), 1) * total
        return widths.map { width in
            guard width > 0 else { return 0 }
            let drawn = min(remaining, width)
            remaining -= drawn
            return drawn / width
        }
    }

    /// A number from -1 to 1 that depends only on `seed` and `draw`, the same on every run.
    static func jitter(seed: Int, draw: Int) -> Double {
        var value = UInt64(truncatingIfNeeded: seed) &* 0x9E37_79B9_7F4A_7C15 &+ UInt64(truncatingIfNeeded: draw) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        value ^= value >> 31
        return Double(value >> 11) / Double(1 << 52) - 1
    }

    /// A wave from x 0 to `width` around y 0, whose crests vary a little with `seed`.
    ///
    /// The wave length is adjusted so a whole number of half waves fits the width exactly.
    static func wavyPath(width: CGFloat, amplitude: CGFloat, wavelength: CGFloat, seed: Int) -> Path {
        var path = Path()
        guard width > 0, wavelength > 0 else { return path }
        let halves = max(Int((2 * width / wavelength).rounded()), 2)
        let step = width / CGFloat(halves)
        path.move(to: .zero)
        for half in 0..<halves {
            let sign: CGFloat = half.isMultiple(of: 2) ? -1 : 1
            let crest = 2 * amplitude * (1 + 0.25 * jitter(seed: seed, draw: half))
            let x = CGFloat(half) * step
            path.addQuadCurve(to: CGPoint(x: x + step, y: 0), control: CGPoint(x: x + step / 2, y: sign * crest))
        }
        return path
    }

    /// The path of one annotation around the words in `rect`, drawn from the leading edge.
    static func path(_ kind: HandDrawnHighlightTextKind, around rect: CGRect, seed: Int, rightToLeft: Bool) -> Path {
        let height = rect.height
        func wobble(_ draw: Int, _ amount: CGFloat) -> CGFloat { amount * height * jitter(seed: seed, draw: draw) }

        var path = Path()
        switch kind {
        case .highlight:
            let y = rect.midY + height * 0.04
            let overhang = height * 0.12
            path.move(to: CGPoint(x: rect.minX - overhang, y: y + wobble(0, 0.09)))
            path.addQuadCurve(to: CGPoint(x: rect.maxX + overhang, y: y + wobble(1, 0.09)), control: CGPoint(x: rect.midX, y: y + wobble(2, 0.1)))
        case .underline:
            let y = rect.maxY - height * 0.1
            for pass in 0..<2 {
                let draws = pass * 3
                let lift = CGFloat(pass) * height * 0.07
                path.move(to: CGPoint(x: rect.minX - height * 0.08, y: y + lift + wobble(draws, 0.03)))
                path.addQuadCurve(
                    to: CGPoint(x: rect.maxX + height * 0.08, y: y + lift + wobble(draws + 1, 0.04)),
                    control: CGPoint(x: rect.midX, y: y + lift + wobble(draws + 2, 0.08))
                )
            }
        case .wavy:
            let wave = wavyPath(width: rect.width, amplitude: height * 0.05, wavelength: height * 0.4, seed: seed)
            path.addPath(wave, transform: CGAffineTransform(translationX: rect.minX, y: rect.maxY - height * 0.06))
        case .circle:
            let radiusX = rect.width / 2 + height * 0.3
            let radiusY = rect.height / 2 + height * 0.15
            let tilt = 0.06 * jitter(seed: seed, draw: 0)
            let startScale = 1 + 0.04 * jitter(seed: seed, draw: 1)
            let endScale = 1.1 + 0.05 * jitter(seed: seed, draw: 2)
            let samples = 72
            for sample in 0...samples {
                let t = Double(sample) / Double(samples)
                let angle = .pi * 1.05 + t * 2 * .pi * 1.12
                let scale = startScale + (endScale - startScale) * t
                let x = cos(angle) * radiusX * scale
                let y = sin(angle) * radiusY * scale
                let point = CGPoint(
                    x: rect.midX + x * cos(tilt) - y * sin(tilt),
                    y: rect.midY + x * sin(tilt) + y * cos(tilt)
                )
                if sample == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }

        guard rightToLeft else { return path }
        return path.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 2 * rect.midX, ty: 0))
    }
}

// MARK: - Rendering

nonisolated struct HandDrawnHighlightTextAttribute: TextAttribute {
    var index: Int
    var kind: HandDrawnHighlightTextKind
}

nonisolated struct HandDrawnHighlightTextRenderer: TextRenderer {
    var elapsed: Double
    var delay: Double
    var duration: Double
    var color: Color
    var lineWidth: CGFloat
    var draws: Bool

    var animatableData: Double {
        get { elapsed }
        set { elapsed = newValue }
    }

    private struct Piece {
        var kind: HandDrawnHighlightTextKind
        var rect: CGRect
        var rightToLeft: Bool
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        var pieces: [Int: [Piece]] = [:]
        for line in layout {
            var onLine: [Int: Piece] = [:]
            for run in line {
                guard let mark = run[HandDrawnHighlightTextAttribute.self] else { continue }
                let rect = run.typographicBounds.rect
                if let piece = onLine[mark.index] {
                    onLine[mark.index]?.rect = piece.rect.union(rect)
                } else {
                    onLine[mark.index] = Piece(kind: mark.kind, rect: rect, rightToLeft: run.layoutDirection == .rightToLeft)
                }
            }
            for (index, piece) in onLine { pieces[index, default: []].append(piece) }
        }

        for (index, lines) in pieces {
            let progress = HandDrawnHighlightTextLogic.progress(index: index, elapsed: elapsed, delay: delay, duration: duration)
            guard progress > 0 else { continue }
            let fills = draws ? HandDrawnHighlightTextLogic.fills(widths: lines.map(\.rect.width), progress: progress) : lines.map { _ in 1 }

            for (part, (piece, fill)) in zip(lines, fills).enumerated() where fill > 0 {
                let path = HandDrawnHighlightTextLogic.path(piece.kind, around: piece.rect, seed: index * 64 + part, rightToLeft: piece.rightToLeft)
                var ink = context
                ink.opacity = (piece.kind == .highlight ? 0.4 : 1) * (draws ? 1 : progress)
                let style = piece.kind == .highlight
                    ? StrokeStyle(lineWidth: piece.rect.height * 0.75, lineCap: .butt)
                    : StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                ink.stroke(path.trimmedPath(from: 0, to: fill), with: .color(color), style: style)
            }
        }

        for line in layout {
            context.draw(line)
        }
    }
}

// MARK: - Demo

struct HandDrawnHighlightTextDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var isDrawn = false
    @State private var ink = Color.orange
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var paper: Color {
        colorScheme == .dark ? Color(red: 0.11, green: 0.11, blue: 0.12) : Color(red: 0.98, green: 0.96, blue: 0.91)
    }

    private let inks: [(color: Color, name: LocalizedStringResource)] = [
        (.orange, "Orange"),
        (.pink, "Pink"),
        (.teal, "Teal"),
    ]

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(paper, ignoresSafeAreaEdges: .all)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task { await play() }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 24) {
            Label("Margin", systemImage: "pencil.and.scribble")
                .font(.headline)
                .foregroundStyle(.secondary)

            Text("Write it down. Find it later.")
                .font(.system(.largeTitle, design: .serif, weight: .bold))

            HandDrawnHighlightText(
                text: "Margin turns [scattered thoughts] into [clear plans](underline). Notes [sync in seconds](wavy) across your devices and work [offline](circle), so a good idea never waits for a signal.",
                isDrawn: isDrawn,
                color: ink
            )
            .font(.system(.title2, design: .serif))
            .lineSpacing(10)

            ViewThatFits(in: .horizontal) {
                HStack {
                    replayButton
                    Spacer()
                    swatches
                }
                VStack(alignment: .leading, spacing: 12) {
                    replayButton
                    swatches
                }
            }
            .padding(.top, 12)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var replayButton: some View {
        Button("Replay", systemImage: "arrow.counterclockwise", action: replay)
            .buttonStyle(.borderedProminent)
            .tint(.primary)
            .foregroundStyle(.background)
            .fixedSize()
    }

    private var swatches: some View {
        HStack(spacing: 4) {
            ForEach(inks, id: \.name.key) { item in
                Button {
                    ink = item.color
                } label: {
                    Circle()
                        .fill(item.color)
                        .frame(width: 26, height: 26)
                        .overlay { Circle().strokeBorder(.primary, lineWidth: ink == item.color ? 2.5 : 0).padding(-5) }
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(item.name))
                .accessibilityAddTraits(ink == item.color ? .isSelected : [])
            }
        }
    }

    private func replay() {
        Task { await redraw() }
    }

    private func redraw() async {
        isDrawn = false
        try? await Task.sleep(for: .seconds(0.3))
        isDrawn = true
    }

    private func play() async {
        try? await Task.sleep(for: .seconds(2.5))
        guard !Task.isCancelled else { return }
        isDrawn = true
        guard !reduceMotion else { return }

        while isAutoPlaying {
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled, isAutoPlaying else { return }
            await redraw()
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
    HandDrawnHighlightTextDemo()
}
