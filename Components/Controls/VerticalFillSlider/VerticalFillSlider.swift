// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum VerticalFillSliderLogic {
    /// How much of the height `value` fills, from 0 to 1.
    static func fraction(of value: Double, in range: ClosedRange<Double>) -> Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0, value.isFinite else { return 0 }
        return min(max((value - range.lowerBound) / span, 0), 1)
    }

    /// The level a drag asks for, before clamping, so the slider can stretch past its ends.
    ///
    /// `translation` is the vertical translation of the drag, positive downward, and the level
    /// moves by it as a share of `height`, from `start` and not from the touch.
    static func fraction(from start: Double, dragged translation: CGFloat, height: CGFloat) -> Double {
        guard height > 0 else { return start }
        return start - Double(translation / height)
    }

    /// The value at a level, kept inside `range`.
    static func value(at fraction: Double, in range: ClosedRange<Double>) -> Double {
        guard fraction.isFinite else { return range.lowerBound }
        return range.lowerBound + min(max(fraction, 0), 1) * (range.upperBound - range.lowerBound)
    }

    /// How far the slider stretches, in points, for a level past its ends: up is positive.
    ///
    /// It grows with half the distance the finger goes past the end and slows down as it nears
    /// `limit`, which it never reaches.
    static func stretch(at fraction: Double, height: CGFloat, limit: CGFloat) -> CGFloat {
        guard fraction.isFinite, limit > 0 else { return 0 }
        let overshoot = CGFloat(fraction - min(max(fraction, 0), 1)) * height
        let pulled = abs(overshoot) * 0.5
        let stretch = pulled * limit / (pulled + limit)
        return overshoot < 0 ? -stretch : stretch
    }

    /// The symbol for a level, each one taking an equal band from the lowest to the highest.
    static func symbol(at fraction: Double, in symbols: [String]) -> String? {
        guard !symbols.isEmpty else { return nil }
        let level = fraction.isFinite ? min(max(fraction, 0), 1) : 0
        return symbols[min(Int(level * Double(symbols.count)), symbols.count - 1)]
    }
}

/// A tall rounded slider, like a tile of a control center, that fills from the bottom.
///
/// Drag up or down anywhere on it: the fill follows the finger from where it was, without
/// jumping to the touch. A symbol near the bottom changes with the level, and turns from the
/// color of the track to one that reads on `tint` as the fill passes under it. Past either end
/// the slider stretches a little and springs back when let go, except with Reduce Motion.
/// Up is always more, so it does not mirror right to left. VoiceOver reads it as an adjustable
/// control with a percentage.
///
/// Give it a size with `frame(width:height:)`.
struct VerticalFillSlider: View {
    /// The value of the slider, inside `range`. The slider writes it while dragged.
    @Binding var value: Double
    /// The values at the bottom and at the top of the slider.
    var range: ClosedRange<Double> = 0...1
    /// The names of the SF Symbols shown near the bottom, from the lowest level to the highest.
    ///
    /// Each one takes an equal band of the level. Pass one to keep it still, or none to show no symbol.
    var symbols = ["speaker.fill", "speaker.wave.1.fill", "speaker.wave.2.fill", "speaker.wave.3.fill"]
    /// The color of the fill. The symbol over it turns white or black, whichever reads better.
    ///
    /// The default white suits a dark surface, as in a control center; pick a stronger color on a light one.
    var tint: Color = .white
    /// The name VoiceOver reads, like Volume.
    var label: LocalizedStringResource = "Level"

    private let cornerRadius: CGFloat = 28
    private let maxStretch: CGFloat = 14
    @ScaledMetric(relativeTo: .title2) private var symbolBox = 32.0

    @State private var height: CGFloat = 0
    @State private var startFraction: Double?
    @State private var topStretch: CGFloat = 0
    @State private var bottomStretch: CGFloat = 0
    @GestureState private var isDragging = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let fraction = VerticalFillSliderLogic.fraction(of: value, in: range)
        let symbol = VerticalFillSliderLogic.symbol(at: fraction, in: symbols)
        let stretchedHeight = height + topStretch + bottomStretch

        Color.clear
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .overlay {
                ZStack(alignment: .bottom) {
                    Rectangle()
                        .fill(.fill.secondary)
                    symbolView(symbol)
                        .foregroundStyle(.secondary)

                    ZStack(alignment: .bottom) {
                        Rectangle()
                            .fill(tint)
                        symbolView(symbol)
                            .foregroundStyle(VerticalFillSliderContrastingForeground(background: tint))
                    }
                    .mask(alignment: .bottom) {
                        Rectangle()
                            .frame(height: CGFloat(fraction) * stretchedHeight)
                    }
                }
                .clipShape(.rect(cornerRadius: cornerRadius))
                .frame(height: stretchedHeight)
                .offset(y: (bottomStretch - topStretch) / 2)
            }
            .contentShape(.rect(cornerRadius: cornerRadius))
            .gesture(drag)
            .onChange(of: isDragging) { _, dragging in
                if !dragging { release() }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: fraction == 0 || fraction == 1) { _, isAtEnd in
                isAtEnd && startFraction != nil
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(Text(fraction, format: .percent.precision(.fractionLength(0))))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: value = VerticalFillSliderLogic.value(at: fraction + 0.1, in: range)
                case .decrement: value = VerticalFillSliderLogic.value(at: fraction - 0.1, in: range)
                @unknown default: break
                }
            }
    }

    @ViewBuilder
    private func symbolView(_ symbol: String?) -> some View {
        if let symbol {
            Image(systemName: symbol)
                .font(.title2.weight(.semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: symbolBox, height: symbolBox)
                .padding(.bottom, cornerRadius / 2)
                .accessibilityHidden(true)
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { drag in
                let start = startFraction ?? VerticalFillSliderLogic.fraction(of: value, in: range)
                startFraction = start

                let level = VerticalFillSliderLogic.fraction(from: start, dragged: drag.translation.height, height: height)
                let new = VerticalFillSliderLogic.value(at: level, in: range)
                if new != value { value = new }

                let stretch = reduceMotion ? 0 : VerticalFillSliderLogic.stretch(at: level, height: height, limit: maxStretch)
                topStretch = max(stretch, 0)
                bottomStretch = max(-stretch, 0)
            }
            .onEnded { _ in release() }
    }

    private func release() {
        startFraction = nil
        guard topStretch != 0 || bottomStretch != 0 else { return }
        withAnimation(.spring(duration: 0.45, bounce: 0.5)) {
            topStretch = 0
            bottomStretch = 0
        }
    }
}

/// White or black, whichever reads better over `background`.
nonisolated struct VerticalFillSliderContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct VerticalFillSliderDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var brightness = 0.45
    @State private var volume = 0.2
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let steps: [(brightness: Double, volume: Double)] = [
        (0.9, 0.65), (0.25, 0.02), (0.04, 1), (0.6, 0.35), (0.45, 0.2),
    ]

    var body: some View {
        VStack(spacing: 28) {
            VStack(spacing: 4) {
                Text("Display & Sound")
                    .font(.title2.bold())
                Text("Drag a tile up or down")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)

            HStack(alignment: .top, spacing: 20) {
                control("Brightness", value: $brightness, symbols: ["sun.min.fill", "sun.max.fill"], tint: .white)
                control("Volume", value: $volume, symbols: ["speaker.fill", "speaker.wave.1.fill", "speaker.wave.2.fill", "speaker.wave.3.fill"], tint: .orange)
            }
        }
        .padding(.vertical, 32)
        .padding(.horizontal, 28)
        .background(Color(white: 0.1), in: .rect(cornerRadius: 40))
        .environment(\.colorScheme, .dark)
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            LinearGradient(colors: [.indigo.opacity(0.45), .teal.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .background(Color(.systemBackground))
                .ignoresSafeArea()
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                for step in Self.steps {
                    try? await Task.sleep(for: .seconds(1))
                    guard !Task.isCancelled, isAutoPlaying else { return }
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.8)) {
                        brightness = step.brightness
                        volume = step.volume
                    }
                }
                guard !reduceMotion else { return }
            }
        }
    }

    private func control(_ title: LocalizedStringResource, value: Binding<Double>, symbols: [String], tint: Color) -> some View {
        VStack(spacing: 14) {
            Text(value.wrappedValue, format: .percent.precision(.fractionLength(0)))
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText(value: value.wrappedValue))
                .accessibilityHidden(true)

            VerticalFillSlider(value: value, symbols: symbols, tint: tint, label: title)
                .frame(width: 104, height: 320)

            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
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
    VerticalFillSliderDemo()
}
