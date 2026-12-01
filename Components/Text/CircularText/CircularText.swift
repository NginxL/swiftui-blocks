// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// The way circular text runs around its circle.
nonisolated enum CircularTextDirection: Sendable {
    /// Reads clockwise over the top, with the letters standing outward.
    case clockwise
    /// Reads counterclockwise along the bottom, with the letters standing toward the center.
    case counterclockwise
}

nonisolated enum CircularTextLogic {
    /// The angle of the middle of each letter, in radians clockwise from the top.
    ///
    /// Each letter takes an arc as long as its width plus `spacing`, and the whole text is centered
    /// on `startAngle`. With `fillsCircle`, the gaps grow or shrink so the text closes the circle,
    /// with the same gap from the last letter back to the first, and `spacing` is ignored.
    static func angles(widths: [Double], radius: Double, spacing: Double, startAngle: Double, direction: CircularTextDirection, fillsCircle: Bool) -> [Double] {
        let widths = widths.map { $0.isFinite ? max($0, 0) : 0 }
        guard !widths.isEmpty else { return [] }
        guard radius > 0 else { return widths.map { _ in startAngle } }

        let total = widths.reduce(0, +)
        let gap = fillsCircle ? (2 * .pi * radius - total) / Double(widths.count) : spacing
        let length = total + gap * Double(widths.count - 1)
        let sign: Double = direction == .clockwise ? 1 : -1

        var position = 0.0
        return widths.map { width in
            defer { position += width + gap }
            return startAngle + sign * (position + width / 2 - length / 2) / radius
        }
    }

    /// How much the letters shrink so the text does not run past its own start: 1 when it fits.
    static func fittingScale(widths: [Double], radius: Double, spacing: Double, fillsCircle: Bool) -> Double {
        let widths = widths.map { $0.isFinite ? max($0, 0) : 0 }
        let length = widths.reduce(0, +) + (fillsCircle ? 0 : max(spacing, 0) * Double(widths.count))
        guard radius > 0, length > 0 else { return 1 }
        return min(1, 2 * .pi * radius / length)
    }

    /// How far the text has turned, in radians, after `elapsed` seconds.
    static func turn(turnsPerMinute: Double, elapsed: Double) -> Double {
        (turnsPerMinute * elapsed / 60).truncatingRemainder(dividingBy: 1) * 2 * .pi
    }
}

/// Text laid out around a circle, like the lettering of a seal or a badge.
///
/// Each letter sits on the circle at the width it measures in the current font, so proportional
/// fonts keep their rhythm, and turns to follow the curve. The text keeps the font, the Dynamic
/// Type size and the foreground style set around it, and VoiceOver reads it as one text. Text
/// longer than the circle shrinks until it closes it, instead of running over its own start.
///
/// The view is a square as wide as the circle plus the height of a line, and it lets touches
/// through to what lies under it. It looks the same in a right-to-left layout, like a drawing.
/// With Reduce Motion on, it does not turn.
struct CircularText: View {
    /// The text to lay around the circle, on one line.
    let text: LocalizedStringResource
    /// The distance from the center to the middle of the letters, in points.
    ///
    /// A clockwise text and a counterclockwise one with the same radius share one ring.
    var radius: CGFloat
    /// Where the middle of the text sits, clockwise from the top.
    var startAngle: Angle
    /// The way the text runs: clockwise over the top or counterclockwise along the bottom.
    var direction: CircularTextDirection
    /// Extra room between letters along the circle, in points.
    var spacing: CGFloat
    /// Whether the letters spread evenly over the whole circle, ignoring `spacing`.
    var fillsCircle: Bool
    /// How fast the text turns as a whole, in turns per minute.
    ///
    /// Zero keeps it still, and a negative value turns it counterclockwise. Reduce Motion keeps
    /// it still too.
    var turnsPerMinute: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    /// Creates text laid out around a circle.
    ///
    /// - Parameters:
    ///   - text: The text to lay around the circle, on one line.
    ///   - radius: The distance from the center to the middle of the letters, in points.
    ///   - startAngle: Where the middle of the text sits, clockwise from the top. Without one, a
    ///     clockwise text sits at the top and a counterclockwise one at the bottom.
    ///   - direction: The way the text runs around the circle.
    ///   - spacing: Extra room between letters along the circle, in points.
    ///   - fillsCircle: Whether the letters spread evenly over the whole circle.
    ///   - turnsPerMinute: How fast the text turns as a whole. Zero keeps it still.
    init(
        _ text: LocalizedStringResource,
        radius: CGFloat,
        startAngle: Angle? = nil,
        direction: CircularTextDirection = .clockwise,
        spacing: CGFloat = 0,
        fillsCircle: Bool = false,
        turnsPerMinute: Double = 0
    ) {
        self.text = text
        self.radius = radius
        self.startAngle = startAngle ?? (direction == .clockwise ? .zero : .degrees(180))
        self.direction = direction
        self.spacing = spacing
        self.fillsCircle = fillsCircle
        self.turnsPerMinute = turnsPerMinute
    }

    var body: some View {
        let isStill = reduceMotion || turnsPerMinute == 0
        let radius = radius
        let startAngle = startAngle.radians
        let direction = direction
        let spacing = spacing
        let fillsCircle = fillsCircle
        let turnsPerMinute = turnsPerMinute
        let start = start
        let text = text

        CircularTextFrame(radius: radius) {
            TimelineView(.animation(paused: isStill)) { context in
                Text(text)
                    .textRenderer(CircularTextRenderer(
                        radius: radius,
                        startAngle: startAngle + (isStill ? 0 : CircularTextLogic.turn(
                            turnsPerMinute: turnsPerMinute,
                            elapsed: context.date.timeIntervalSince(start)
                        )),
                        direction: direction,
                        spacing: spacing,
                        fillsCircle: fillsCircle
                    ))
                    .fixedSize()
                    .allowsHitTesting(false)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
        .overlay {
            Color.clear
                .accessibilityElement()
                .accessibilityLabel(Text(text))
                .accessibilityAddTraits(.isStaticText)
                .allowsHitTesting(false)
        }
    }
}

/// A square as wide as the circle plus the height of the text, with the text in its middle.
nonisolated struct CircularTextFrame: Layout {
    var radius: Double

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = subviews.first?.sizeThatFits(.unspecified).height ?? 0
        let side = 2 * radius + height
        return CGSize(width: side, height: side)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified)
        }
    }
}

/// Draws each glyph of a line of text on a circle around the middle of that line.
nonisolated struct CircularTextRenderer: TextRenderer {
    var radius: Double
    var startAngle: Double
    var direction: CircularTextDirection
    var spacing: Double
    var fillsCircle: Bool

    var displayPadding: EdgeInsets {
        EdgeInsets(top: radius * 2, leading: radius * 2, bottom: radius * 2, trailing: radius * 2)
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let glyphs = layout.flatMap { line in
            line.flatMap { run in run.map { $0 } }
                .sorted { $0.typographicBounds.rect.minX < $1.typographicBounds.rect.minX }
                .map { (glyph: $0, middleY: line.typographicBounds.rect.midY) }
        }
        let widths = glyphs.map { Double($0.glyph.typographicBounds.width) }
        let scale = CircularTextLogic.fittingScale(widths: widths, radius: radius, spacing: spacing, fillsCircle: fillsCircle)
        let angles = CircularTextLogic.angles(
            widths: widths.map { $0 * scale },
            radius: radius,
            spacing: spacing * scale,
            startAngle: startAngle,
            direction: direction,
            fillsCircle: fillsCircle
        )
        let textBounds = layout.reduce(CGRect.null) { $0.union($1.typographicBounds.rect) }

        for (item, angle) in zip(glyphs, angles) {
            let bounds = item.glyph.typographicBounds.rect
            var glyphContext = context
            glyphContext.translateBy(x: textBounds.midX, y: textBounds.midY)
            glyphContext.rotate(by: .radians(angle))
            glyphContext.translateBy(x: 0, y: -radius)
            if direction == .counterclockwise {
                glyphContext.rotate(by: .degrees(180))
            }
            glyphContext.scaleBy(x: scale, y: scale)
            glyphContext.translateBy(x: -bounds.midX, y: -item.middleY)
            glyphContext.draw(item.glyph)
        }
    }
}

// MARK: - Demo

struct CircularTextDemo: View {
    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 36) {
                    VStack(spacing: 6) {
                        Text("House Blend")
                            .font(.largeTitle.bold())
                        Text("Roasted on Tuesdays, in batches of twelve kilos.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)

                    ZStack {
                        Circle()
                            .fill(Color(red: 0.45, green: 0.29, blue: 0.19).gradient)
                        Circle()
                            .strokeBorder(.white.opacity(0.35), lineWidth: 1.5)
                            .padding(46)
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.system(size: 64))
                            .accessibilityHidden(true)
                        CircularText("FRESHLY ROASTED · SMALL BATCH · SINCE 2026 · ", radius: 112, startAngle: .degrees(120), fillsCircle: true, turnsPerMinute: 4)
                            .font(.system(.headline, design: .rounded, weight: .heavy))
                    }
                    .foregroundStyle(.white)
                    .frame(width: 270, height: 270)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

                    HStack(spacing: 28) {
                        ZStack {
                            Circle()
                                .fill(.green.gradient)
                            Image(systemName: "leaf.fill")
                                .font(.title)
                                .accessibilityHidden(true)
                            CircularText("EST. 2026", radius: 50, direction: .counterclockwise, spacing: 3)
                            CircularText("ORGANIC", radius: 50, spacing: 4)
                        }
                        .frame(width: 124, height: 124)

                        ZStack {
                            Circle()
                                .fill(.indigo.gradient)
                            Image(systemName: "mountain.2.fill")
                                .font(.title)
                                .accessibilityHidden(true)
                            CircularText("SINGLE ORIGIN · HIGH ALTITUDE · ", radius: 50, fillsCircle: true)
                        }
                        .frame(width: 124, height: 124)
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 40)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color(.systemGroupedBackground))
    }
}

#Preview {
    CircularTextDemo()
}
