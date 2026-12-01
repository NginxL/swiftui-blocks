// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A placeholder that resolves a picture from a coarse mosaic into its sharp content.
///
/// While loading, it shows the content as large soft blocks in its own colors. In four stages the
/// blocks halve and the blur lifts, a band of light sweeps across and a small label shows the
/// percentage. At the end the content itself appears with a short glow. Drive it with a progress
/// you report, or give it a duration and it runs by itself from the moment it appears; give it a
/// new `id` to run it again.
///
/// The mosaic is a snapshot of the content drawn small with `ImageRenderer`, taken again when the
/// stage, the size, the color scheme, the layout direction or the text size changes. Content that
/// `ImageRenderer` cannot draw, like a material or a view backed by UIKit, shows blank in the
/// mosaic. With Reduce Motion it shows one blurred still that crossfades to the content. VoiceOver
/// reads it as a progress indicator and announces when the picture is ready.
struct ImageResolveLoader<Content: View>: View {
    private let progress: Double?
    private let duration: Duration
    private let label: LocalizedStringResource
    private let coarsestBlock: CGFloat
    private let onFinish: () -> Void
    private let content: Content

    @State private var runProgress = 0.0
    @State private var size = CGSize.zero
    @State private var mosaic: ImageResolveLoaderMosaic?
    @State private var finishes = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let shimmerPeriod = 1.6

    /// Creates a loader that shows the progress you report.
    ///
    /// - Parameters:
    ///   - progress: How far the picture has come, from 0 to 1. A value outside that range shows as
    ///     the nearest end; 1 shows the content, and going back below 1 shows the mosaic again.
    ///   - label: The text of the progress label, also read by VoiceOver.
    ///   - blockSize: The side of the blocks at the first stage, in points. Each stage halves it.
    ///   - onFinish: Runs each time the progress reaches 1.
    ///   - content: The finished picture.
    init(
        progress: Double,
        label: LocalizedStringResource = "Generating",
        blockSize: CGFloat = 32,
        onFinish: @escaping () -> Void = {},
        @ViewBuilder content: () -> Content
    ) {
        self.progress = progress
        self.duration = .zero
        self.label = label
        self.coarsestBlock = blockSize
        self.onFinish = onFinish
        self.content = content()
    }

    /// Creates a loader that resolves by itself, at a steady pace, from the moment it appears.
    ///
    /// - Parameters:
    ///   - duration: How long it takes from the first stage to the sharp content.
    ///   - label: The text of the progress label, also read by VoiceOver.
    ///   - blockSize: The side of the blocks at the first stage, in points. Each stage halves it.
    ///   - onFinish: Runs once the content shows.
    ///   - content: The finished picture.
    init(
        duration: Duration,
        label: LocalizedStringResource = "Generating",
        blockSize: CGFloat = 32,
        onFinish: @escaping () -> Void = {},
        @ViewBuilder content: () -> Content
    ) {
        self.progress = nil
        self.duration = duration
        self.label = label
        self.coarsestBlock = blockSize
        self.onFinish = onFinish
        self.content = content()
    }

    private var shown: Double {
        ImageResolveLoaderLogic.clamped(progress ?? runProgress)
    }

    private var isResolved: Bool {
        ImageResolveLoaderLogic.isResolved(shown)
    }

    private var renderKey: ImageResolveLoaderRenderKey {
        ImageResolveLoaderRenderKey(
            stage: reduceMotion ? 0 : ImageResolveLoaderLogic.stage(for: shown),
            size: size,
            colorScheme: colorScheme,
            layoutDirection: layoutDirection,
            dynamicTypeSize: dynamicTypeSize
        )
    }

    var body: some View {
        content
            .overlay {
                ImageResolveLoaderGlow(trigger: finishes)
            }
            .opacity(isResolved ? 1 : 0)
            .animation(nil, value: isResolved)
            .allowsHitTesting(isResolved)
            .accessibilityHidden(!isResolved)
            .overlay {
                if !isResolved {
                    placeholder
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: reduceMotion ? 0.8 : 0.45), value: isResolved)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .onChange(of: renderKey, initial: true) {
                guard renderKey.stage < ImageResolveLoaderLogic.stageCount else { return }
                let next = renderMosaic(for: renderKey)
                withAnimation(mosaic == nil || next == nil ? nil : .easeInOut(duration: 0.35)) {
                    mosaic = next
                }
            }
            .task {
                await run()
            }
            .onChange(of: isResolved) { wasResolved, resolved in
                guard resolved, !wasResolved else { return }
                if !reduceMotion {
                    finishes += 1
                }
                AccessibilityNotification.Announcement(String(localized: "Picture ready")).post()
                onFinish()
            }
    }

    private var placeholder: some View {
        let blur = reduceMotion ? coarsestBlock * 0.5 : ImageResolveLoaderLogic.blurRadius(for: shown, coarsest: coarsestBlock)

        return ZStack {
            if let mosaic {
                mosaic.image
                    .resizable()
                    .interpolation(.none)
                    .blur(radius: blur, opaque: true)
                    .id(mosaic.stage)
                    .transition(.opacity)
            } else {
                Color.secondary.opacity(0.15)
            }

            if !reduceMotion {
                shimmer
            }
        }
        .clipped()
        .overlay(alignment: .bottomLeading) {
            progressLabel
                .padding(12)
        }
        .accessibilityRepresentation {
            ProgressView(value: shown) {
                Text(label)
            }
        }
    }

    private var shimmer: some View {
        let period = shimmerPeriod

        return TimelineView(.animation) { context in
            let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
            let center = -0.6 + 2.2 * phase

            LinearGradient(
                colors: [.white.opacity(0), .white.opacity(0.32), .white.opacity(0)],
                startPoint: UnitPoint(x: center - 0.3, y: 0),
                endPoint: UnitPoint(x: center + 0.3, y: 1)
            )
            .blendMode(.plusLighter)
        }
        .allowsHitTesting(false)
    }

    private var progressLabel: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
                .symbolEffect(.pulse, isActive: !reduceMotion)

            Text(label)

            Text(shown, format: .percent.precision(.fractionLength(0)))
                .monospacedDigit()
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.white)
        .lineLimit(1)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: .capsule)
        .environment(\.colorScheme, .dark)
    }

    private func run() async {
        guard progress == nil else { return }
        let clock = ContinuousClock()
        let start = clock.now - duration * runProgress
        while runProgress < 1 {
            try? await Task.sleep(for: .milliseconds(50))
            guard !Task.isCancelled else { return }
            runProgress = duration > .zero ? min((clock.now - start) / duration, 1) : 1
        }
    }

    private func renderMosaic(for key: ImageResolveLoaderRenderKey) -> ImageResolveLoaderMosaic? {
        let block = ImageResolveLoaderLogic.blockSize(atStage: key.stage, coarsest: coarsestBlock)
        guard block > 0, key.size.width > 0, key.size.height > 0 else { return nil }
        let grid = ImageResolveLoaderLogic.gridSize(for: key.size, block: block)

        let renderer = ImageRenderer(
            content: content
                .frame(width: grid.width, height: grid.height)
                .environment(\.colorScheme, key.colorScheme)
                .environment(\.layoutDirection, key.layoutDirection)
                .environment(\.dynamicTypeSize, key.dynamicTypeSize)
        )
        renderer.scale = 1 / block
        return renderer.cgImage.map { ImageResolveLoaderMosaic(stage: key.stage, image: Image(decorative: $0, scale: 1)) }
    }
}

/// The rules of an ``ImageResolveLoader`` that do not need a view.
nonisolated enum ImageResolveLoaderLogic {
    /// How many stages the mosaic goes through before the content shows.
    static let stageCount = 4

    private static let blurPerBlock = 0.15

    /// The progress kept between 0 and 1, with a value that is not a number read as 0.
    static func clamped(_ progress: Double) -> Double {
        progress.isNaN ? 0 : min(max(progress, 0), 1)
    }

    /// Whether the content shows instead of the mosaic.
    static func isResolved(_ progress: Double) -> Bool {
        clamped(progress) >= 1
    }

    /// The stage for a progress: from 0 to ``stageCount`` minus 1 while loading, and
    /// ``stageCount`` once resolved.
    static func stage(for progress: Double) -> Int {
        min(Int(clamped(progress) * Double(stageCount)), stageCount)
    }

    /// The side of the blocks at a stage: `coarsest` at the first, halved at each next one, and 0
    /// once resolved.
    static func blockSize(atStage stage: Int, coarsest: CGFloat) -> CGFloat {
        guard stage < stageCount else { return 0 }
        return coarsest / CGFloat(1 << max(stage, 0))
    }

    /// The side of the blocks for a progress, in points, 0 once resolved.
    static func blockSize(for progress: Double, coarsest: CGFloat) -> CGFloat {
        blockSize(atStage: stage(for: progress), coarsest: coarsest)
    }

    /// The blur over the mosaic for a progress, in points: it lifts steadily and is 0 once
    /// resolved.
    static func blurRadius(for progress: Double, coarsest: CGFloat) -> CGFloat {
        coarsest * blurPerBlock * (1 - clamped(progress))
    }

    /// The size to draw the content at so it spans a whole number of blocks, at least one each
    /// way, as close as possible to `size`.
    ///
    /// Drawn at one pixel per block, a size that is not a whole number of blocks would leave a
    /// sliver of a pixel along the trailing and bottom edges.
    static func gridSize(for size: CGSize, block: CGFloat) -> CGSize {
        guard block > 0 else { return size }
        let columns = max((size.width / block).rounded(), 1)
        let rows = max((size.height / block).rounded(), 1)
        return CGSize(width: columns * block, height: rows * block)
    }
}

private struct ImageResolveLoaderGlow: View {
    let trigger: Int

    var body: some View {
        Color.white
            .blendMode(.plusLighter)
            .keyframeAnimator(initialValue: 0.0, trigger: trigger) { view, glow in
                view.opacity(glow)
            } keyframes: { _ in
                CubicKeyframe(0.4, duration: 0.2)
                CubicKeyframe(0, duration: 0.8)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct ImageResolveLoaderMosaic {
    let stage: Int
    let image: Image
}

private struct ImageResolveLoaderRenderKey: Equatable {
    let stage: Int
    let size: CGSize
    let colorScheme: ColorScheme
    let layoutDirection: LayoutDirection
    let dynamicTypeSize: DynamicTypeSize
}

// MARK: - Demo

private struct ImageResolveLoaderDemoArtwork: View {
    let prompt: LocalizedStringResource
    let sky: [Color]
    let sun: Color
    let hills: [Color]

    var body: some View {
        ZStack {
            LinearGradient(colors: sky, startPoint: .top, endPoint: .bottom)

            Circle()
                .fill(RadialGradient(colors: [sun, sun.opacity(0)], center: .center, startRadius: 0, endRadius: 90))
                .frame(width: 180, height: 180)
                .offset(x: 60, y: -50)

            Circle()
                .fill(sun)
                .frame(width: 64, height: 64)
                .offset(x: 60, y: -50)

            ForEach(hills.indices, id: \.self) { index in
                ImageResolveLoaderDemoHill(height: 0.42 - Double(index) * 0.1, phase: Double(index) * 1.7)
                    .fill(LinearGradient(colors: [hills[index], hills[index].opacity(0.75)], startPoint: .top, endPoint: .bottom))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(prompt))
    }
}

private nonisolated struct ImageResolveLoaderDemoHill: Shape {
    let height: Double
    let phase: Double

    func path(in rect: CGRect) -> Path {
        Path { path in
            let top = rect.maxY - rect.height * height
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            for step in 0...40 {
                let x = rect.minX + rect.width * Double(step) / 40
                let y = top + sin(Double(step) / 40 * .pi * 2 + phase) * rect.height * 0.05
                path.addLine(to: CGPoint(x: x, y: y))
            }
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

struct ImageResolveLoaderDemo: View {
    private let artworks = [
        ImageResolveLoaderDemoArtwork(
            prompt: "Rolling hills at dusk under a low, warm sun",
            sky: [.indigo, .pink, .orange],
            sun: .yellow,
            hills: [.purple, Color(red: 0.45, green: 0.15, blue: 0.4), Color(red: 0.2, green: 0.08, blue: 0.25)]
        ),
        ImageResolveLoaderDemoArtwork(
            prompt: "A quiet lagoon at noon, layered dunes",
            sky: [.cyan, .teal, .mint],
            sun: .white,
            hills: [Color(red: 0.95, green: 0.85, blue: 0.6), .teal, Color(red: 0.05, green: 0.3, blue: 0.4)]
        ),
        ImageResolveLoaderDemoArtwork(
            prompt: "Misty green valley at dawn, soft light",
            sky: [Color(red: 0.6, green: 0.75, blue: 0.95), Color(red: 0.98, green: 0.85, blue: 0.75)],
            sun: .orange,
            hills: [.mint, .green, Color(red: 0.05, green: 0.3, blue: 0.2)]
        ),
    ]

    @State private var index = 0
    @State private var generation = 0
    @State private var isGenerating = true

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Create")
                    .font(.largeTitle.bold())

                VStack(alignment: .leading, spacing: 8) {
                    Text("Prompt")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Text(artworks[index].prompt)
                        .font(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(.background.secondary, in: .rect(cornerRadius: 14))
                }

                ImageResolveLoader(duration: .seconds(3.2)) {
                    isGenerating = false
                } content: {
                    artworks[index]
                }
                .id(generation)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 24))
                .shadow(color: .black.opacity(0.18), radius: 18, y: 10)

                Button {
                    generate()
                } label: {
                    Label(isGenerating ? "Generating…" : "Generate", systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(isGenerating)
            }
            .padding(24)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(4.4))
                guard !Task.isCancelled, isAutoPlaying else { return }
                generate()
            }
        }
    }

    private func generate() {
        index = (index + 1) % artworks.count
        generation += 1
        isGenerating = true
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
    ImageResolveLoaderDemo()
}
