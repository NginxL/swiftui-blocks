// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// The colors a dither leaves in a view.
nonisolated enum DitherShaderEffectPalette: Equatable, Sendable {
    /// Two colors, for a one-bit look: each dot is `dark` or `light`, by how bright the view is there.
    case oneBit(dark: Color, light: Color)
    /// The view's own colors, with this many steps in each of red, green and blue, from 2 to 16.
    case levels(Int)
}

nonisolated enum DitherShaderEffectLogic {
    /// The biggest dot, in points.
    static let maximumPixelSize = 64.0
    /// The most steps a color channel keeps.
    static let maximumLevels = 16
    /// The seconds the shimmer takes to slide the pattern through all 16 places of its matrix.
    static let shimmerPeriod = 6.4

    /// The 4 by 4 Bayer matrix, row by row, as `DitherShaderEffect.metal` declares it.
    private static let bayer: [Double] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
    private static let side = 4

    static func amount(_ amount: Double) -> Double {
        guard amount.isFinite else { return 0 }
        return min(max(amount, 0), 1)
    }

    static func pixelSize(_ size: Double) -> Double {
        guard size.isFinite else { return 1 }
        return min(max(size, 1), maximumPixelSize)
    }

    static func levels(_ levels: Int) -> Int {
        min(max(levels, 2), maximumLevels)
    }

    /// The threshold of the matrix for a dot, between 0 and 1. `shift`, from 0 to 15, slides
    /// the matrix along the rows and then down, which changes which dots are lit but not how many.
    static func threshold(column: Int, row: Int, shift: Int) -> Double {
        let offset = offset(shift: shift)
        let x = (column + offset.x) % side
        let y = (row + offset.y) % side
        return (bayer[(y + side) % side * side + (x + side) % side] + 0.5) / Double(bayer.count)
    }

    /// How far `shift` slides the matrix, in dots. The shader takes it as it is.
    static func offset(shift: Int) -> (x: Int, y: Int) {
        let shift = (shift % bayer.count + bayer.count) % bayer.count
        return (shift % side, shift / side)
    }

    /// The step a channel `value`, from 0 to 1, lands on for a `threshold`. The shader does the same sum.
    static func level(of value: Double, levels: Int, threshold: Double) -> Double {
        let steps = Double(self.levels(levels) - 1)
        return min((min(max(value, 0), 1) * steps + threshold).rounded(.down) / steps, 1)
    }

    /// Where the shimmer has slid the matrix at `time`, from 0 to 15. It stays at 0 under Reduce Motion.
    static func shift(time: Double, reduceMotion: Bool) -> Int {
        guard !reduceMotion, time.isFinite else { return 0 }
        let turn = time / shimmerPeriod
        return Int(((turn - turn.rounded(.down)) * Double(bayer.count)).rounded(.down)) % bayer.count
    }

    /// The function in `DitherShaderEffect.metal`, with its arguments in the order it declares them.
    static func shader(amount: Double, palette: DitherShaderEffectPalette, pixelSize: Double, shift: Int, bounds: CGSize) -> Shader {
        let oneBit: (dark: Color, light: Color)?
        let channelLevels: Int
        switch palette {
        case .oneBit(let dark, let light):
            oneBit = (dark, light)
            channelLevels = 2
        case .levels(let count):
            oneBit = nil
            channelLevels = levels(count)
        }
        return ShaderLibrary.DitherShaderEffectQuantize(
            .float(self.amount(amount)),
            .float(self.pixelSize(pixelSize)),
            .float(Float(channelLevels)),
            .float(oneBit == nil ? 0 : 1),
            .color(oneBit?.dark ?? .clear),
            .color(oneBit?.light ?? .clear),
            .float2(Float(offset(shift: shift).x), Float(offset(shift: shift).y)),
            .float2(bounds)
        )
    }

}

extension View {
    /// Draws this view through an ordered dither, like an old screen or a newspaper print, by a
    /// Metal shader.
    ///
    /// - Important: Copy two files into the same target: `DitherShaderEffect.swift` and `DitherShaderEffect.metal`.
    ///
    /// The view turns into square dots that keep only the colors of `palette`, in the pattern
    /// of a Bayer matrix. `amount` animates, so the dots can fade in over the view. A shader draws
    /// what SwiftUI draws itself: a view backed by UIKit, such as a map, shows a placeholder.
    ///
    /// With `shimmers` on, the pattern slides one dot every 0.4 seconds, so the dots crawl over
    /// the view. Under Reduce Motion it stands still. It only changes how the view looks, not what
    /// VoiceOver reads.
    ///
    /// - Parameters:
    ///   - amount: How much of the dither shows over the view, from 0, untouched, to 1. Values
    ///     outside clamp.
    ///   - palette: The colors that are left: two for a one-bit look, or a few steps per channel.
    ///   - pixelSize: The side of each dot, in points, from 1 to 64.
    ///   - shimmers: Whether the pattern moves slowly by itself.
    func ditherShaderEffect(
        _ amount: Double = 1,
        palette: DitherShaderEffectPalette = .oneBit(dark: .black, light: .white),
        pixelSize: CGFloat = 4,
        shimmers: Bool = false
    ) -> some View {
        modifier(DitherShaderEffectModifier(amount: amount, palette: palette, pixelSize: pixelSize, shimmers: shimmers))
    }
}

/// `Animatable`, so the shader gets every step of the change: a shader's arguments do not animate by themselves.
private struct DitherShaderEffectModifier: ViewModifier, Animatable {
    var amount: Double
    let palette: DitherShaderEffectPalette
    let pixelSize: CGFloat
    let shimmers: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }

    func body(content: Content) -> some View {
        let strength = DitherShaderEffectLogic.amount(amount)
        let palette = palette
        let pixel = DitherShaderEffectLogic.pixelSize(pixelSize)
        let moves = shimmers && !reduceMotion

        TimelineView(.animation(minimumInterval: DitherShaderEffectLogic.shimmerPeriod / 64, paused: !moves || strength == 0)) { context in
            let shift = DitherShaderEffectLogic.shift(time: context.date.timeIntervalSinceReferenceDate, reduceMotion: !moves)

            content
                .visualEffect { view, proxy in
                    view.layerEffect(
                        DitherShaderEffectLogic.shader(amount: strength, palette: palette, pixelSize: pixel, shift: shift, bounds: proxy.size),
                        maxSampleOffset: CGSize(width: pixel, height: pixel),
                        isEnabled: strength > 0
                    )
                }
        }
        .task {
            try? await DitherShaderEffectLogic.shader(amount: 1, palette: palette, pixelSize: pixel, shift: 0, bounds: .zero).compile(as: .layerEffect)
        }
    }
}

// MARK: - Demo

private enum DitherShaderEffectDemoStyle: String, CaseIterable, Identifiable {
    case paper, amber, color

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .paper: "1-bit"
        case .amber: "Amber"
        case .color: "Color"
        }
    }

    var palette: DitherShaderEffectPalette {
        switch self {
        case .paper: .oneBit(dark: Color(red: 0.08, green: 0.08, blue: 0.1), light: Color(red: 0.95, green: 0.94, blue: 0.9))
        case .amber: .oneBit(dark: Color(red: 0.1, green: 0.05, blue: 0), light: Color(red: 1, green: 0.7, blue: 0.1))
        case .color: .levels(4)
        }
    }
}

struct DitherShaderEffectDemo: View {
    @State private var amount = 0.0
    @State private var pixelSize = 4.0
    @State private var style = DitherShaderEffectDemoStyle.paper

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                card
                    .ditherShaderEffect(amount, palette: style.palette, pixelSize: pixelSize, shimmers: true)
                controls
            }
            .padding(20)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .onChange(of: isAutoPlaying) {
            withAnimation(.easeOut(duration: 0.4)) { amount = 1 }
        }
        .task {
            if reduceMotion {
                amount = 1
                return
            }
            try? await Task.sleep(for: .seconds(3))
            while isAutoPlaying {
                guard !Task.isCancelled, isAutoPlaying else { return }
                withAnimation(.easeInOut(duration: 1.3)) { amount = 1 }

                try? await Task.sleep(for: .seconds(3.6))
                guard !Task.isCancelled, isAutoPlaying else { return }
                withAnimation(.easeInOut(duration: 0.7)) { amount = 0 }

                try? await Task.sleep(for: .seconds(1.4))
            }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottom) {
                LinearGradient(colors: [.indigo, .purple, .pink, .orange], startPoint: .top, endPoint: .bottom)
                Circle()
                    .fill(LinearGradient(colors: [.yellow, .orange, .pink], startPoint: .top, endPoint: .bottom))
                    .frame(width: 150, height: 150)
                    .offset(y: -40)
                Image(systemName: "mountain.2.fill")
                    .font(.system(size: 150))
                    .foregroundStyle(LinearGradient(colors: [.purple, .indigo], startPoint: .top, endPoint: .bottom))
                    .offset(y: 30)
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(20)
            }
            .frame(height: 250)
            .clipped()
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text("Night Drive")
                    .font(.largeTitle.weight(.heavy))
                Text("Synthwave mix · 42 min")
                    .font(.headline)
                    .opacity(0.85)
                HStack(spacing: 18) {
                    HStack(spacing: 18) {
                        Image(systemName: "backward.fill")
                        Image(systemName: "play.circle.fill")
                            .font(.largeTitle)
                        Image(systemName: "forward.fill")
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    Spacer()
                    Image(systemName: "heart.fill")
                        .foregroundStyle(.pink)
                }
                .font(.title3)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .padding(.top, 8)
                .accessibilityHidden(true)
            }
            .foregroundStyle(.white)
            .padding(20)
        }
        .background(LinearGradient(colors: [.indigo, Color(red: 0.12, green: 0.08, blue: 0.3)], startPoint: .top, endPoint: .bottom))
        .clipShape(.rect(cornerRadius: 28))
        .accessibilityElement(children: .combine)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Palette", selection: $style) {
                ForEach(DitherShaderEffectDemoStyle.allCases) { style in
                    Text(style.title).tag(style)
                }
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Pixel size")
                    Spacer()
                    Text("\(Int(pixelSize)) pt")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline.weight(.semibold))
                .accessibilityHidden(true)

                Slider(value: $pixelSize, in: 1...10, step: 1)
                    .accessibilityLabel("Pixel size")
                    .accessibilityValue(Text("\(Int(pixelSize)) pt"))
            }
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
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
    DitherShaderEffectDemo()
}
