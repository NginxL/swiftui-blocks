// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum PlasmaShaderBackgroundLogic {
    /// Seconds the flow takes to come back to where it started, at a speed of 1.
    static let loopDuration = 40.0
    /// The narrowest swirl the shader draws, in points.
    static let smallestBlob = 8.0
    /// The moment of the flow shown with Reduce Motion on.
    static let stillPhase = 0.0

    /// The angle, from 0 up to 2π, that the shader moves by: one turn every `loopDuration` seconds
    /// at a speed of 1, going on from where `anchor` left the flow.
    ///
    /// The wrap happens in `Double`, because a date in seconds is too big for the shader's `float`.
    static func phase(at seconds: Double, from anchor: PlasmaShaderBackgroundAnchor) -> Double {
        let turns = (seconds - anchor.date) * anchor.speed / loopDuration + anchor.phase / (2 * .pi)
        guard turns.isFinite else { return anchor.phase }
        let wrapped = turns - turns.rounded(.down)
        return wrapped < 1 ? wrapped * 2 * .pi : 0
    }

    /// The phase at `seconds` of a flow that has kept `speed` since the reference date.
    static func phase(at seconds: Double, speed: Double) -> Double {
        phase(at: seconds, from: PlasmaShaderBackgroundAnchor(speed: speed))
    }

    /// An anchor that goes on at `speed` from the phase `anchor` reaches at `seconds`, so a change of
    /// speed never makes the flow jump.
    static func anchor(_ anchor: PlasmaShaderBackgroundAnchor, changingTo speed: Double, at seconds: Double) -> PlasmaShaderBackgroundAnchor {
        PlasmaShaderBackgroundAnchor(date: seconds, phase: phase(at: seconds, from: anchor), speed: speed)
    }

    /// Whether the flow moves at `speed`, so the timeline needs to tick.
    static func flows(at speed: Double) -> Bool {
        speed.isFinite && speed != 0
    }

    /// The width of a swirl in points, never below `smallestBlob`.
    static func blobSize(for scale: Double) -> Double {
        scale.isFinite ? max(scale, smallestBlob) : smallestBlob
    }

    /// The function in `PlasmaShaderBackground.metal`, with its arguments in the order it declares them.
    static func shader(palette: PlasmaShaderBackgroundPalette, phase: Double, scale: Double) -> Shader {
        ShaderLibrary.PlasmaShaderBackgroundField(
            .float(blobSize(for: scale)),
            .float(phase),
            .color(Color(palette.first)),
            .color(Color(palette.second)),
            .color(Color(palette.third))
        )
    }
}

/// Where the flow was when its speed last changed: a date in seconds since the reference date, the
/// phase at that date, and the speed since then.
nonisolated struct PlasmaShaderBackgroundAnchor: Equatable {
    var date = 0.0
    var phase = 0.0
    var speed: Double
}

/// The three colors of the plasma, which animate from one palette to the next.
nonisolated struct PlasmaShaderBackgroundPalette: Equatable, Animatable {
    var first: Color.Resolved
    var second: Color.Resolved
    var third: Color.Resolved

    /// The first three `colors`. Fewer repeat in turn, and none give a gray plasma.
    init(_ colors: [Color.Resolved]) {
        let source = colors.isEmpty ? [Color.Resolved(red: 0.5, green: 0.5, blue: 0.5)] : colors
        first = source[0]
        second = source[1 % source.count]
        third = source[2 % source.count]
    }

    var animatableData: AnimatablePair<Color.Resolved.AnimatableData, AnimatablePair<Color.Resolved.AnimatableData, Color.Resolved.AnimatableData>> {
        get { AnimatablePair(first.animatableData, AnimatablePair(second.animatableData, third.animatableData)) }
        set {
            first.animatableData = newValue.first
            second.animatableData = newValue.second.first
            third.animatableData = newValue.second.second
        }
    }
}

/// A full-screen plasma: a smooth field of three colors that flows and curls slowly, drawn by a
/// Metal shader.
///
/// - Important: Copy two files into the same target: `PlasmaShaderBackground.swift` and `PlasmaShaderBackground.metal`.
///
/// Change ``colors`` inside an animation and the plasma crossfades to the new palette. It extends
/// under the safe areas, ignores touches and is hidden from VoiceOver. With Reduce Motion on, it stands still
/// on one frame.
struct PlasmaShaderBackground: View {
    /// The palette, of which the first three colors are used. Fewer repeat in turn.
    var colors: [Color] = [
        Color(red: 0.36, green: 0.12, blue: 0.92),
        Color(red: 1, green: 0.2, blue: 0.56),
        Color(red: 1, green: 0.64, blue: 0.12),
    ]
    /// How fast it flows, where 1 loops back to the start in 40 seconds and 0 stands still.
    ///
    /// A new speed goes on from the frame on screen, so it can follow a slider without a jump.
    var speed: Double = 1
    /// The width of a swirl, in points. Larger values give larger, calmer shapes.
    var scale: Double = 180

    @Environment(\.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PlasmaShaderBackgroundField(
            palette: PlasmaShaderBackgroundPalette(colors.map { $0.resolve(in: environment) }),
            speed: speed,
            scale: scale,
            isStill: reduceMotion
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `Animatable`, so the shader gets every step of a change of palette: a shader's arguments do not animate by themselves.
private struct PlasmaShaderBackgroundField: View, Animatable {
    var palette: PlasmaShaderBackgroundPalette
    let speed: Double
    let scale: Double
    let isStill: Bool
    @State private var anchor: PlasmaShaderBackgroundAnchor

    init(palette: PlasmaShaderBackgroundPalette, speed: Double, scale: Double, isStill: Bool) {
        self.palette = palette
        self.speed = speed
        self.scale = scale
        self.isStill = isStill
        _anchor = State(initialValue: PlasmaShaderBackgroundAnchor(speed: speed))
    }

    nonisolated var animatableData: PlasmaShaderBackgroundPalette.AnimatableData {
        get { palette.animatableData }
        set { palette.animatableData = newValue }
    }

    var body: some View {
        let palette = palette
        let speed = speed
        let scale = scale
        let isStill = isStill
        let anchor = anchor

        TimelineView(.animation(paused: isStill || !PlasmaShaderBackgroundLogic.flows(at: speed))) { timeline in
            let phase = isStill
                ? PlasmaShaderBackgroundLogic.stillPhase
                : PlasmaShaderBackgroundLogic.phase(at: timeline.date.timeIntervalSinceReferenceDate, from: anchor)

            Rectangle()
                .fill(Color(palette.first))
                .colorEffect(PlasmaShaderBackgroundLogic.shader(palette: palette, phase: phase, scale: scale))
        }
        .onChange(of: speed) { _, newSpeed in
            self.anchor = PlasmaShaderBackgroundLogic.anchor(self.anchor, changingTo: newSpeed, at: Date.now.timeIntervalSinceReferenceDate)
        }
        // The first use of a shader waits for it to compile. Doing that now keeps the first frames smooth.
        .task {
            try? await PlasmaShaderBackgroundLogic.shader(palette: palette, phase: 0, scale: scale).compile(as: .colorEffect)
        }
    }
}

// MARK: - Demo

private enum PlasmaShaderBackgroundDemoPreset: CaseIterable, Identifiable {
    case sunset, lagoon, neon, ember

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .sunset: "Sunset"
        case .lagoon: "Lagoon"
        case .neon: "Neon"
        case .ember: "Ember"
        }
    }

    var colors: [Color] {
        switch self {
        case .sunset:
            [Color(red: 0.36, green: 0.12, blue: 0.92), Color(red: 1, green: 0.2, blue: 0.56), Color(red: 1, green: 0.64, blue: 0.12)]
        case .lagoon:
            [Color(red: 0.02, green: 0.22, blue: 0.7), Color(red: 0, green: 0.78, blue: 0.82), Color(red: 0.5, green: 1, blue: 0.45)]
        case .neon:
            [Color(red: 1, green: 0.1, blue: 0.75), Color(red: 0.1, green: 0.9, blue: 1), Color(red: 0.42, green: 0.1, blue: 1)]
        case .ember:
            [Color(red: 0.6, green: 0.02, blue: 0.1), Color(red: 1, green: 0.36, blue: 0.04), Color(red: 1, green: 0.84, blue: 0.2)]
        }
    }
}

struct PlasmaShaderBackgroundDemo: View {
    @State private var preset = PlasmaShaderBackgroundDemoPreset.sunset
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ZStack {
            PlasmaShaderBackground(colors: preset.colors, speed: 1.6, scale: 150)

            VStack(spacing: 0) {
                VStack(spacing: 6) {
                    Text("Plasma")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("Three colors, always moving")
                        .font(.headline)
                        .opacity(0.85)
                }
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 10)
                .padding(.top, 48)

                Spacer()

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: dynamicTypeSize.isAccessibilitySize ? 2 : 4), spacing: 8) {
                    ForEach(PlasmaShaderBackgroundDemoPreset.allCases) { option in
                        presetButton(option)
                    }
                }
                .padding(8)
                .background(.ultraThinMaterial, in: .rect(cornerRadius: 28))
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
    }

    private func presetButton(_ option: PlasmaShaderBackgroundDemoPreset) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.9)) { preset = option }
        } label: {
            VStack(spacing: 6) {
                Circle()
                    .fill(AngularGradient(colors: option.colors + [option.colors[0]], center: .center))
                    .frame(width: 34, height: 34)
                    .overlay {
                        Circle().strokeBorder(.white, lineWidth: preset == option ? 3 : 0)
                    }
                Text(option.title)
                    .font(.caption.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.vertical, 8)
            .background(.white.opacity(preset == option ? 0.18 : 0), in: .rect(cornerRadius: 20))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .accessibilityAddTraits(preset == option ? .isSelected : [])
    }
}

#Preview {
    PlasmaShaderBackgroundDemo()
}
