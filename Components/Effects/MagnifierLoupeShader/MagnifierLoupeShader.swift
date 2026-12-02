// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum MagnifierLoupeShaderLogic {
    /// The points between the bottom of the loupe and the finger, so the finger does not hide it.
    static let lift: CGFloat = 24

    /// The center of the loupe for a finger at `touch`: `lift` points above it, then moved as
    /// little as it takes to keep the whole circle inside `size`.
    static func center(for touch: CGPoint, radius: CGFloat, lift: CGFloat, in size: CGSize) -> CGPoint {
        CGPoint(
            x: clamp(touch.x, from: radius, to: size.width - radius),
            y: clamp(touch.y - radius - lift, from: radius, to: size.height - radius)
        )
    }

    /// The point the loupe enlarges: the finger, kept inside `size`.
    static func focus(for touch: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: clamp(touch.x, from: 0, to: size.width), y: clamp(touch.y, from: 0, to: size.height))
    }

    /// How far from a pixel the shader may sample: from the loupe to the finger, plus the
    /// widest step the glass takes.
    static func sampleReach(radius: CGFloat, lift: CGFloat) -> CGSize {
        CGSize(width: radius * 2, height: radius * 2 + lift)
    }

    /// The drawn size and the opacity of a loupe whose `presence` springs from 0, gone, to 1,
    /// shown. With Reduce Motion it keeps its size and only fades.
    static func appearance(presence: Double, reduceMotion: Bool) -> (scale: Double, opacity: Double) {
        let presence = max(presence, 0)
        return reduceMotion ? (1, min(presence, 1)) : (presence, 1)
    }

    /// The function in `MagnifierLoupeShader.metal`, with its arguments in the order it declares them.
    static func shader(
        touch: CGPoint,
        radius: CGFloat,
        scale: Double,
        magnification: Double,
        distortion: Double,
        opacity: Double,
        in size: CGSize
    ) -> Shader {
        ShaderLibrary.MagnifierLoupeShaderLens(
            .boundingRect,
            .float2(center(for: touch, radius: radius, lift: lift, in: size)),
            .float2(focus(for: touch, in: size)),
            .float(radius * scale),
            .float(max(magnification, 1)),
            .float(min(max(distortion, 0), 1)),
            .float(opacity)
        )
    }

    private static func clamp(_ value: CGFloat, from low: CGFloat, to high: CGFloat) -> CGFloat {
        guard high > low else { return (low + high) / 2 }
        guard value.isFinite else { return (low + high) / 2 }
        return min(max(value, low), high)
    }
}

extension View {
    /// Shows a round magnifying loupe over the point this view is touched, drawn by a Metal shader.
    ///
    /// - Important: Copy two files into the same target: `MagnifierLoupeShader.swift` and `MagnifierLoupeShader.metal`.
    ///
    /// The loupe floats a little above the finger, so the finger does not hide what it enlarges,
    /// and stays inside the view near its edges. It springs in when the finger lands and shrinks
    /// away on release; with Reduce Motion it fades instead. Outside the circle nothing changes
    /// but a soft shadow.
    ///
    /// Give the view a background: the loupe enlarges only what the view draws itself, and a view
    /// backed by UIKit, such as a map, shows a placeholder. The loupe is drawing only, so
    /// VoiceOver reads the view as before. The touch does not block the view's own controls, but
    /// inside a scroll view use ``magnifierLoupeShader(at:radius:magnification:distortion:)``
    /// with a gesture that waits for a long press.
    ///
    /// - Parameters:
    ///   - radius: The radius of the loupe, in points.
    ///   - magnification: How many times bigger the loupe shows what is under the finger. Values
    ///     below 1 clamp to 1.
    ///   - distortion: How much the glass bulges, from 0, flat, to 1, a strong fisheye toward the
    ///     rim.
    func magnifierLoupeShader(radius: CGFloat = 70, magnification: Double = 2, distortion: Double = 0.4) -> some View {
        modifier(MagnifierLoupeShaderOnTouch(radius: radius, magnification: magnification, distortion: distortion))
    }

    /// Shows a round magnifying loupe over `point`, or hides it when `point` is `nil`.
    ///
    /// - Important: Copy two files into the same target: `MagnifierLoupeShader.swift` and `MagnifierLoupeShader.metal`.
    ///
    /// Set `point` from your own gesture, or from code to show the loupe without a touch. Change
    /// it inside `withAnimation` to glide the loupe there; a hidden loupe always appears in place.
    ///
    /// - Parameters:
    ///   - point: The point to enlarge, in this view's own coordinates, the same ones a
    ///     `DragGesture` on it reports. The loupe floats above it.
    ///   - radius: The radius of the loupe, in points.
    ///   - magnification: How many times bigger the loupe shows what is under `point`. Values
    ///     below 1 clamp to 1.
    ///   - distortion: How much the glass bulges, from 0, flat, to 1, a strong fisheye toward the
    ///     rim.
    func magnifierLoupeShader(at point: CGPoint?, radius: CGFloat = 70, magnification: Double = 2, distortion: Double = 0.4) -> some View {
        modifier(MagnifierLoupeShaderModifier(point: point, radius: radius, magnification: magnification, distortion: distortion))
    }
}

private struct MagnifierLoupeShaderOnTouch: ViewModifier {
    let radius: CGFloat
    let magnification: Double
    let distortion: Double

    @State private var point: CGPoint?

    func body(content: Content) -> some View {
        content
            .magnifierLoupeShader(at: point, radius: radius, magnification: magnification, distortion: distortion)
            .contentShape(.rect)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { point = $0.location }
                    .onEnded { _ in point = nil }
            )
    }
}

private struct MagnifierLoupeShaderModifier: ViewModifier {
    let point: CGPoint?
    let radius: CGFloat
    let magnification: Double
    let distortion: Double

    @State private var lastPoint = CGPoint.zero
    @State private var presence = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let lens = MagnifierLoupeShaderLens(
            point: point ?? lastPoint,
            presence: presence,
            radius: radius,
            magnification: magnification,
            distortion: distortion,
            reduceMotion: reduceMotion
        )
        let isAppearing = point != nil && presence == 0

        content
            // A loupe being shown starts at its point: inside the caller's withAnimation it would glide in from the last one.
            .transaction { if isAppearing { $0.animation = nil } } body: { $0.modifier(lens) }
            .onChange(of: point) { _, point in
                if let point { lastPoint = point }
            }
            .onChange(of: point != nil, initial: true) { _, isShown in
                let spring = isShown ? Animation.spring(duration: 0.35, bounce: 0.4) : .easeIn(duration: 0.18)
                withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : spring) {
                    presence = isShown ? 1 : 0
                }
            }
            // The first use of a shader waits for it to compile. Doing that now keeps the first touch on time.
            .task {
                let shader = MagnifierLoupeShaderLogic.shader(touch: .zero, radius: 1, scale: 1, magnification: 1, distortion: 0, opacity: 1, in: .zero)
                try? await shader.compile(as: .layerEffect)
            }
    }
}

/// `Animatable`, so the shader gets every step of the spring and of a glide: a shader's arguments do not animate by themselves.
private struct MagnifierLoupeShaderLens: ViewModifier, Animatable {
    var point: CGPoint
    var presence: Double
    let radius: CGFloat
    let magnification: Double
    let distortion: Double
    let reduceMotion: Bool

    nonisolated var animatableData: AnimatablePair<Double, CGPoint.AnimatableData> {
        get { AnimatablePair(presence, point.animatableData) }
        set {
            presence = newValue.first
            point.animatableData = newValue.second
        }
    }

    func body(content: Content) -> some View {
        let look = MagnifierLoupeShaderLogic.appearance(presence: presence, reduceMotion: reduceMotion)
        let point = point
        let radius = radius
        let magnification = magnification
        let distortion = distortion
        let reach = MagnifierLoupeShaderLogic.sampleReach(radius: radius, lift: MagnifierLoupeShaderLogic.lift)

        content
            .visualEffect { view, proxy in
                view.layerEffect(
                    MagnifierLoupeShaderLogic.shader(
                        touch: point,
                        radius: radius,
                        scale: look.scale,
                        magnification: magnification,
                        distortion: distortion,
                        opacity: look.opacity,
                        in: proxy.size
                    ),
                    maxSampleOffset: reach,
                    isEnabled: look.scale * look.opacity > 0
                )
            }
    }
}

// MARK: - Demo

struct MagnifierLoupeShaderDemo: View {
    @State private var point: CGPoint?
    @State private var size = CGSize.zero

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let path: [UnitPoint] = [
        UnitPoint(x: 0.32, y: 0.5),
        UnitPoint(x: 0.7, y: 0.6),
        UnitPoint(x: 0.4, y: 0.86),
        UnitPoint(x: 0.26, y: 0.7),
        UnitPoint(x: 0.62, y: 0.38),
        UnitPoint(x: 0.76, y: 0.74),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Field Guide · Plate 14")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                Text("Small Wonders")
                    .font(.largeTitle.bold())
            }

            Text("Every mark on the plate below stands for one sighting along the northern trail, recorded between March and October. Colors follow the season, from the pale greens of early spring to the deep ambers of autumn.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            MagnifierLoupeShaderDemoPlate()
                .frame(maxHeight: .infinity)

            if !dynamicTypeSize.isAccessibilitySize {
                Text("Plate drawn at actual size. Marks closer than two millimetres were merged by the surveyors, so some clusters hold more than one sighting. Faint marks are records that a second walker could not confirm.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Label("Touch and drag to look closer", systemImage: "hand.point.up.left")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(.systemBackground))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .magnifierLoupeShader(at: point, radius: 76)
        .contentShape(.rect)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { point = $0.location }
                .onEnded { _ in point = nil }
        )
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .background(Color(.systemBackground).ignoresSafeArea())
        .task {
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(step == 0 ? 0.3 : 1.1))
                guard !Task.isCancelled, isAutoPlaying else { return }
                guard size != .zero else { continue }
                let target = path[step % path.count]
                let next = CGPoint(x: target.x * size.width, y: target.y * size.height)
                if point == nil {
                    point = next
                } else if !reduceMotion {
                    withAnimation(.easeInOut(duration: 1.1)) { point = next }
                } else {
                    return
                }
                step += 1
            }
        }
    }
}

/// A plate of tiny symbols in the colors of the seasons, drawn in one `Canvas`.
private struct MagnifierLoupeShaderDemoPlate: View {
    private let symbols = ["leaf.fill", "star.fill", "drop.fill", "sparkle", "moon.fill", "snowflake", "ladybug.fill", "bird.fill", "fish.fill", "tortoise.fill", "ant.fill", "camera.macro"]

    var body: some View {
        Canvas { context, size in
            let side = 18.0
            let columns = Int(size.width / side)
            let rows = Int(size.height / side)
            let inset = CGPoint(x: (size.width - Double(columns) * side) / 2, y: (size.height - Double(rows) * side) / 2)

            for row in 0..<rows {
                for column in 0..<columns {
                    let seed = row * 31 + column * 17 + row * column
                    let season = Double(column + row) / Double(max(columns + rows - 2, 1))
                    let color = Color(hue: 0.36 - 0.32 * season + Double(seed % 5) * 0.015, saturation: 0.66, brightness: 0.8)
                    let faint = seed % 7 == 0
                    let symbol = Text(Image(systemName: symbols[seed % symbols.count]))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(color.opacity(faint ? 0.35 : 1))
                    let center = CGPoint(x: inset.x + (Double(column) + 0.5) * side, y: inset.y + (Double(row) + 0.5) * side)
                    context.draw(context.resolve(symbol), at: center)
                }
            }
        }
        .padding(10)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16))
        .accessibilityElement()
        .accessibilityLabel("A plate of tiny leaves, stars, birds and insects in the colors of the seasons")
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
    MagnifierLoupeShaderDemo()
}
