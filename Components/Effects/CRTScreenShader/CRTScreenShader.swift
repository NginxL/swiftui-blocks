// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum CRTScreenShaderLogic {
    /// How far the corners bend at a curvature of 1, as a fraction of half the view.
    static let maximumBend = 0.2
    /// How far red and blue run sideways at full strength, in points.
    static let bleed = 1.2
    /// The height of the edge of the power-on sweep, as a fraction of the view.
    static let sweepSoftness = 0.08

    static func clamped(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }

    /// The flicker that reaches the shader: none under Reduce Motion, which also stops the rolling band.
    static func flicker(_ flicker: Double, reduceMotion: Bool) -> Double {
        reduceMotion ? 0 : clamped(flicker)
    }

    /// How far from a point the shader reads, which SwiftUI has to know beforehand.
    static func reach(curvature: Double, bounds: CGSize) -> CGSize {
        let bend = maximumBend * clamped(curvature)
        return CGSize(width: bend * bounds.width / 2 + bleed, height: bend * bounds.height / 2)
    }

    /// The function in `CRTScreenShader.metal`, with its arguments in the order it declares them.
    static func shader(amount: Double, curvature: Double, scanlines: Double, flicker: Double, time: Double, sweeps: Bool, bounds: CGSize) -> Shader {
        ShaderLibrary.CRTScreenShaderTube(
            .float(clamped(amount)),
            .float(clamped(curvature)),
            .float(clamped(scanlines)),
            .float(clamped(flicker)),
            .float(time),
            .float(sweeps ? 1 : 0),
            .float(maximumBend),
            .float(bleed),
            .float(sweepSoftness),
            .float2(bounds)
        )
    }
}

extension View {
    /// Draws this view as an old cathode ray tube screen, by a Metal shader.
    ///
    /// - Important: Copy two files into the same target: `CRTScreenShader.swift` and `CRTScreenShader.metal`.
    ///
    /// The picture bends like curved glass, with scanlines, a grille of red, green and blue
    /// stripes, dark corners, a little color bleed and a faint band that rolls down. The corners
    /// the curve leaves are transparent, so put the view on the dark glass of your bezel.
    ///
    /// Every parameter goes from 0 to 1, clamps outside it and animates. Animating `amount` from 0 to 1 turns the effect on with a
    /// bright sweep from the top down, and back to 0 takes it away from the bottom up. With
    /// Reduce Motion on there is no flicker and no rolling band, and the effect fades in
    /// everywhere at once instead of sweeping. A shader draws what SwiftUI draws itself: a view
    /// backed by UIKit, such as a map, shows a placeholder. It only changes how the view looks,
    /// not what VoiceOver reads.
    ///
    /// - Parameters:
    ///   - amount: How much of the effect shows, from 0, the untouched view, to 1.
    ///   - curvature: How much the glass bends, from 0, flat, to 1.
    ///   - scanlines: How dark the scanlines are, from 0, none, to 1.
    ///   - flicker: How strong the flicker and the rolling band are, from 0, steady, to 1.
    func crtScreenShader(_ amount: Double = 1, curvature: Double = 0.5, scanlines: Double = 0.6, flicker: Double = 0.5) -> some View {
        modifier(CRTScreenShaderModifier(amount: amount, curvature: curvature, scanlines: scanlines, flicker: flicker))
    }
}

/// `Animatable`, so the shader gets every step of the change: a shader's arguments do not animate by themselves.
private struct CRTScreenShaderModifier: ViewModifier, Animatable {
    var amount: Double
    var curvature: Double
    var scanlines: Double
    var flicker: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, Double>> {
        get { AnimatablePair(AnimatablePair(amount, curvature), AnimatablePair(scanlines, flicker)) }
        set {
            amount = newValue.first.first
            curvature = newValue.first.second
            scanlines = newValue.second.first
            flicker = newValue.second.second
        }
    }

    func body(content: Content) -> some View {
        let amount = CRTScreenShaderLogic.clamped(amount)
        let curvature = curvature
        let scanlines = scanlines
        let flicker = CRTScreenShaderLogic.flicker(flicker, reduceMotion: reduceMotion)
        let sweeps = !reduceMotion

        TimelineView(.animation(minimumInterval: 1 / 30, paused: amount == 0 || flicker == 0)) { context in
            let time = flicker == 0 ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 600)

            content
                // `visualEffect` gives the shader the size of the view, which it needs to bend it.
                .visualEffect { view, proxy in
                    view.layerEffect(
                        CRTScreenShaderLogic.shader(amount: amount, curvature: curvature, scanlines: scanlines, flicker: flicker, time: time, sweeps: sweeps, bounds: proxy.size),
                        maxSampleOffset: CRTScreenShaderLogic.reach(curvature: curvature, bounds: proxy.size),
                        isEnabled: amount > 0
                    )
                }
        }
        // The first use of a shader waits for it to compile. Doing that now keeps the first frames smooth.
        .task {
            try? await CRTScreenShaderLogic.shader(amount: 1, curvature: 0, scanlines: 0, flicker: 0, time: 0, sweeps: true, bounds: .zero).compile(as: .layerEffect)
        }
    }
}

// MARK: - Demo

struct CRTScreenShaderDemo: View {
    @State private var isOn = true
    @State private var curvature = 0.6
    @State private var scanlines = 0.7

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(pageColor.ignoresSafeArea())
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.5))
                guard !Task.isCancelled, isAutoPlaying else { return }
                togglePower()
            }
        }
    }

    private var content: some View {
        VStack(spacing: 28) {
            monitor
            controls
        }
        .padding(20)
        .frame(maxWidth: 520)
    }

    private var monitor: some View {
        VStack(spacing: 14) {
            CRTScreenShaderDemoTerminal(isBlinking: !reduceMotion)
                .environment(\.layoutDirection, .leftToRight)
                .clipShape(.rect(cornerRadius: 22))
                .crtScreenShader(isOn ? 1 : 0, curvature: curvature, scanlines: scanlines)
                .background(Color(white: 0.03), in: .rect(cornerRadius: 22))
                .padding(10)
                .background(Color(white: 0.08), in: .rect(cornerRadius: 28))

            HStack(spacing: 12) {
                Text("RELAY-7 VT")
                    .font(.system(.caption, design: .monospaced, weight: .bold))
                    .foregroundStyle(bezelInk)
                Spacer()
                Circle()
                    .fill(isOn ? Color.green : bezelInk.opacity(0.4))
                    .frame(width: 8, height: 8)
                    .shadow(color: isOn ? .green : .clear, radius: 4)
                    .accessibilityHidden(true)
                Button(action: togglePower) {
                    Image(systemName: "power")
                        .font(.body.weight(.bold))
                        .foregroundStyle(isOn ? Color.green : bezelInk)
                        .frame(width: 44, height: 44)
                        .background(bezelInk.opacity(0.14), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Power")
                .accessibilityValue(isOn ? Text("On") : Text("Off"))
            }
            .padding(.horizontal, 6)
        }
        .padding(16)
        .background(
            LinearGradient(colors: bezelColors, startPoint: .top, endPoint: .bottom),
            in: .rect(cornerRadius: 36)
        )
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.18), radius: 18, y: 10)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 16) {
            CRTScreenShaderDemoSlider(title: "Curvature", value: $curvature)
            CRTScreenShaderDemoSlider(title: "Scanlines", value: $scanlines)
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
    }

    private var pageColor: Color {
        colorScheme == .dark ? Color(red: 0.06, green: 0.06, blue: 0.07) : Color(red: 0.93, green: 0.92, blue: 0.89)
    }

    private var bezelColors: [Color] {
        colorScheme == .dark
            ? [Color(white: 0.24), Color(white: 0.14)]
            : [Color(red: 0.88, green: 0.86, blue: 0.8), Color(red: 0.76, green: 0.74, blue: 0.67)]
    }

    private var bezelInk: Color {
        colorScheme == .dark ? Color(white: 0.75) : Color(red: 0.3, green: 0.28, blue: 0.24)
    }

    private func togglePower() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.4) : .easeInOut(duration: 0.9)) { isOn.toggle() }
    }
}

private struct CRTScreenShaderDemoSlider: View {
    let title: LocalizedStringResource
    @Binding var value: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                Text(percent)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.semibold))
            .accessibilityHidden(true)

            Slider(value: $value, in: 0...1)
                .tint(.green)
                .accessibilityLabel(Text(title))
                .accessibilityValue(Text(percent))
        }
    }

    private var percent: String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }
}

private struct CRTScreenShaderDemoTerminal: View {
    let isBlinking: Bool

    private let phosphor = Color(red: 0.35, green: 1, blue: 0.5)
    private let amber = Color(red: 1, green: 0.72, blue: 0.2)

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("RELAY-7 FIELD STATION")
                Spacer()
                Text("v2.4")
            }
            .foregroundStyle(amber)
            .font(.system(.footnote, design: .monospaced, weight: .bold))

            Rectangle()
                .fill(phosphor.opacity(0.5))
                .frame(height: 1)
                .accessibilityHidden(true)

            Group {
                Text("> link uplink ....... OK")
                Text("> sync clock ........ OK")
                Text("> scan sectors ...... 72%")
            }
            .foregroundStyle(phosphor)

            HStack(spacing: 3) {
                ForEach(0..<16, id: \.self) { index in
                    Rectangle()
                        .fill(index < 11 ? phosphor : phosphor.opacity(0.2))
                }
            }
            .frame(height: 10)
            .accessibilityHidden(true)

            HStack(spacing: 6) {
                status("PWR", .red)
                status("NET", amber)
                status("GPS", phosphor)
                status("LOG", .cyan)
            }
            .padding(.vertical, 4)

            Text("TEMP 18.4C  HUM 61%  WIND 12KT")
                .foregroundStyle(phosphor.opacity(0.8))

            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                let shown = !isBlinking || Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0
                HStack(spacing: 0) {
                    Text("> ")
                    Rectangle()
                        .fill(phosphor)
                        .frame(width: 8, height: 14)
                        .opacity(shown ? 1 : 0)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(phosphor)
            }
        }
        .font(.system(.footnote, design: .monospaced))
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, minHeight: 250, alignment: .topLeading)
        .background(
            RadialGradient(colors: [Color(red: 0.04, green: 0.16, blue: 0.09), Color(red: 0.01, green: 0.05, blue: 0.03)], center: .center, startRadius: 10, endRadius: 260)
        )
    }

    private func status(_ title: LocalizedStringResource, _ color: Color) -> some View {
        Text(title)
            .font(.system(.caption2, design: .monospaced, weight: .heavy))
            .foregroundStyle(.black)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color, in: .capsule)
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
    CRTScreenShaderDemo()
}
