// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum HourglassLoaderLogic {
    /// The half-width of the neck, as a share of the widest point of a bulb.
    static let neck = 0.07
    /// Seconds the glass takes to turn over at the end of a run.
    static let flipDuration: TimeInterval = 1

    private static let bulge = 0.65 * Double.pi
    private static let rawCapacity = rawArea(upTo: 1)
    private static let flipSpring = Spring(duration: 0.5, bounce: 0.35)

    /// The half-width of a bulb at a distance from the neck, both as shares of the bulb: the
    /// distance runs from 0 at the neck to 1 at the cap.
    static func width(at distance: Double) -> Double {
        neck + (1 - neck) * sin(bulge * clamped(distance))
    }

    /// The share of a bulb that lies between the neck and a distance from it.
    static func area(upTo distance: Double) -> Double {
        rawArea(upTo: distance) / rawCapacity
    }

    /// The sand in each bulb, as shares of one bulb, for how much of it has fallen. They always
    /// add up to one full bulb.
    static func volumes(progress: Double) -> (top: Double, bottom: Double) {
        let fallen = clamped(progress)
        return (1 - fallen, fallen)
    }

    /// How far the surface of the top sand is from the neck, for the share of the bulb it fills.
    static func topLevel(volume: Double) -> Double {
        distance(holding: volume)
    }

    /// How high the bottom sand stands over the base, for the share of the bulb it fills.
    static func bottomLevel(volume: Double) -> Double {
        1 - distance(holding: 1 - clamped(volume))
    }

    /// The heights of the bottom sand at the walls and at the top of its mound, over the base.
    ///
    /// The mound is a parabola that holds as much sand as a flat surface at ``bottomLevel(volume:)``
    /// would: it rises while the bulb fills and flattens again as the bulb reaches its cap.
    static func bottomSurface(volume: Double) -> (edge: Double, peak: Double) {
        let level = bottomLevel(volume: volume)
        let mound = min(level * 1.2, (1 - level) * 2, maxMound)
        return (level - mound * 2 / 3, level + mound / 3)
    }

    /// Where a self-running hourglass is at a time since it appeared: how much sand has fallen,
    /// and how far the glass has turned over, in degrees, after the top has emptied.
    static func cycle(elapsed: TimeInterval, duration: TimeInterval) -> (progress: Double, turn: Double) {
        let run = max(duration, 0.1)
        let time = elapsed.isFinite ? max(elapsed, 0) : 0
        let phase = time.truncatingRemainder(dividingBy: run + flipDuration)
        guard phase >= run else { return (phase / run, 0) }
        return (1, flipSpring.value(target: 180.0, time: phase - run))
    }

    /// A progress rounded down to one of a few steps, for Reduce Motion.
    static func restingProgress(_ progress: Double, steps: Int) -> Double {
        let count = Double(max(steps, 1))
        return (clamped(progress) * count).rounded(.down) / count
    }

    /// Seconds a still level takes to crossfade into the next, for Reduce Motion.
    static let restingFade: TimeInterval = 0.6

    /// Seconds between the still levels of a self-running hourglass with Reduce Motion: a share of
    /// the run, but never so short that the sand does not rest after each crossfade.
    static func restingInterval(duration: TimeInterval, steps: Int) -> TimeInterval {
        let step = max(duration, 0.1) / Double(max(steps, 1))
        return max(step.isFinite ? step : 0, minimumRest)
    }

    private static let minimumRest: TimeInterval = 1.5
    private static let maxMound = 0.35

    private static func rawArea(upTo distance: Double) -> Double {
        let distance = clamped(distance)
        return neck * distance + (1 - neck) * (1 - cos(bulge * distance)) / bulge
    }

    private static func distance(holding volume: Double) -> Double {
        let volume = clamped(volume)
        guard volume > 0 else { return 0 }
        guard volume < 1 else { return 1 }
        var low = 0.0
        var high = 1.0
        for _ in 0..<48 {
            let middle = (low + high) / 2
            if area(upTo: middle) < volume { low = middle } else { high = middle }
        }
        return (low + high) / 2
    }

    private static func clamped(_ value: Double) -> Double {
        value.isNaN ? 0 : min(max(value, 0), 1)
    }
}

/// An hourglass whose sand drains from the top bulb into a mound below, then turns over with a
/// spring and runs again.
///
/// Give it a ``progress`` and it shows that instead. The glass turns within its own frame, so
/// leave a little room around it. With Reduce Motion on, it never turns and shows no stream: the
/// sand crossfades between a few still levels and rests on each for at least a second and a
/// half. VoiceOver reads it as a progress indicator.
struct HourglassLoader: View {
    /// How much of the sand has fallen, from 0 to 1, or `nil` to run by itself, turning over at the
    /// end of each run. Values outside the range stop at its ends; animate a change to make the
    /// sand slide.
    var progress: Double? = nil
    /// The color of the caps and the outline of the glass, and a faint tint inside it.
    var glassColor: Color = .primary
    /// The color of the sand.
    var sandColor: Color = .orange
    /// Seconds for the sand to fall when it runs by itself, not counting the turn.
    var duration: TimeInterval = 3
    /// The height of the hourglass, in points. Its width is about two thirds of it.
    var size: CGFloat = 64
    /// What VoiceOver calls the loader.
    var label: LocalizedStringResource = "Loading"

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now
    @State private var restingStep = 0

    private let restingSteps = 4
    private let aspectRatio: CGFloat = 0.64

    private var isStill: Bool {
        if reduceMotion { return true }
        guard let progress else { return false }
        return progress <= 0 || progress >= 1
    }

    var body: some View {
        TimelineView(.animation(paused: isStill)) { context in
            let elapsed = context.date.timeIntervalSince(start)
            let state = progress.map { (progress: $0, turn: 0.0) } ?? HourglassLoaderLogic.cycle(elapsed: elapsed, duration: duration)

            ZStack {
                HourglassLoaderGlass(part: .inside)
                    .fill(glassColor.opacity(0.1))

                if reduceMotion {
                    let resting = progress.map { HourglassLoaderLogic.restingProgress($0, steps: restingSteps) }
                        ?? Double(restingStep) / Double(restingSteps)
                    ZStack {
                        sand(progress: resting)
                            .id(resting)
                            .transition(.opacity)
                    }
                    .animation(.easeInOut(duration: HourglassLoaderLogic.restingFade), value: resting)
                } else {
                    sand(progress: state.progress)
                    stream(progress: state.progress, elapsed: elapsed)
                }

                HourglassLoaderGlass(part: .inside)
                    .stroke(glassColor.opacity(0.6), lineWidth: max(1, size * 0.02))
                HourglassLoaderGlass(part: .caps)
                    .fill(glassColor)
            }
            .rotationEffect(.degrees(reduceMotion ? 0 : state.turn))
        }
        .frame(width: size * aspectRatio, height: size)
        .task(id: reduceMotion && progress == nil) {
            guard reduceMotion, progress == nil else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(HourglassLoaderLogic.restingInterval(duration: duration, steps: restingSteps)))
                guard !Task.isCancelled else { return }
                restingStep = (restingStep + 1) % (restingSteps + 1)
            }
        }
        .accessibilityRepresentation {
            if let progress {
                ProgressView(value: min(max(progress.isNaN ? 0 : progress, 0), 1)) { Text(label) }
            } else {
                ProgressView { Text(label) }
            }
        }
    }

    private func sand(progress: Double) -> some View {
        ZStack {
            HourglassLoaderSand(progress: progress, part: .top)
            HourglassLoaderSand(progress: progress, part: .bottom)
        }
        .foregroundStyle(sandColor)
    }

    private func stream(progress: Double, elapsed: TimeInterval) -> some View {
        let isFlowing = progress > 0 && progress < 1
        return HourglassLoaderSand(progress: progress, part: .stream)
            .stroke(
                sandColor,
                style: StrokeStyle(
                    lineWidth: max(1, size * 0.022),
                    lineCap: .round,
                    dash: [size * 0.035, size * 0.025],
                    dashPhase: -elapsed * size * 0.5
                )
            )
            .opacity(isFlowing ? 1 : 0)
    }
}

// MARK: - Shapes

nonisolated private struct HourglassLoaderFrame {
    let rect: CGRect
    var capHeight: CGFloat { rect.height * 0.08 }
    var halfWidth: CGFloat { rect.width / 2 * 0.86 }
    var bulbHeight: CGFloat { rect.height / 2 - capHeight }

    func point(distance: Double, below: Bool, side: CGFloat) -> CGPoint {
        let dy = bulbHeight * distance
        return CGPoint(
            x: rect.midX + side * halfWidth * HourglassLoaderLogic.width(at: distance),
            y: rect.midY + (below ? dy : -dy)
        )
    }

    var glass: Path {
        let samples = 32
        let down = (0...samples).map { 1 - Double($0) / Double(samples) }
        let left = down.map { point(distance: $0, below: false, side: -1) }
            + down.reversed().dropFirst().map { point(distance: $0, below: true, side: -1) }
        let right = left.reversed().map { CGPoint(x: 2 * rect.midX - $0.x, y: $0.y) }
        var path = Path()
        path.addLines(left + right)
        path.closeSubpath()
        return path
    }
}

nonisolated private enum HourglassLoaderPart {
    case inside, caps, top, bottom, stream
}

nonisolated private struct HourglassLoaderGlass: Shape {
    var part: HourglassLoaderPart

    func path(in rect: CGRect) -> Path {
        let frame = HourglassLoaderFrame(rect: rect)
        guard part == .caps else { return frame.glass }
        let cap = CGSize(width: rect.width, height: frame.capHeight)
        var path = Path()
        path.addRoundedRect(in: CGRect(origin: rect.origin, size: cap), cornerSize: CGSize(width: cap.height / 2, height: cap.height / 2))
        path.addRoundedRect(in: CGRect(x: rect.minX, y: rect.maxY - cap.height, width: cap.width, height: cap.height), cornerSize: CGSize(width: cap.height / 2, height: cap.height / 2))
        return path
    }
}

nonisolated private struct HourglassLoaderSand: Shape {
    var progress: Double
    var part: HourglassLoaderPart

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let frame = HourglassLoaderFrame(rect: rect)
        let volumes = HourglassLoaderLogic.volumes(progress: progress)
        let base = rect.midY + frame.bulbHeight
        let surface = HourglassLoaderLogic.bottomSurface(volume: volumes.bottom)
        let peak = base - frame.bulbHeight * surface.peak

        switch part {
        case .top:
            let height = frame.bulbHeight * HourglassLoaderLogic.topLevel(volume: volumes.top)
            return frame.glass.intersection(Path(CGRect(x: rect.minX, y: rect.midY - height, width: rect.width, height: height)))
        case .bottom:
            let edge = base - frame.bulbHeight * surface.edge
            var heap = Path()
            heap.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            heap.addLine(to: CGPoint(x: rect.midX - frame.halfWidth, y: edge))
            heap.addQuadCurve(to: CGPoint(x: rect.midX + frame.halfWidth, y: edge), control: CGPoint(x: rect.midX, y: 2 * peak - edge))
            heap.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            heap.closeSubpath()
            return frame.glass.intersection(heap)
        default:
            var line = Path()
            line.move(to: CGPoint(x: rect.midX, y: rect.midY))
            line.addLine(to: CGPoint(x: rect.midX, y: peak))
            return line
        }
    }
}

// MARK: - Demo

struct HourglassLoaderDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var upload = 0.2

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                HourglassLoader(glassColor: .brown, sandColor: .orange, duration: 2.2, size: dynamicTypeSize.isAccessibilitySize ? 120 : 180)
                    .padding(.vertical, 24)

                VStack(spacing: 8) {
                    Text("Preparing your album")
                        .font(.title2.bold())
                    Text("Gathering 248 photos from the trip into one album. You can leave this screen.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)

                Divider()

                VStack(spacing: 14) {
                    HStack(spacing: 14) {
                        HourglassLoader(progress: upload, glassColor: .indigo, sandColor: .cyan, size: 44, label: "Sharing with family")

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Sharing with family")
                                .font(.headline)
                            Text(upload, format: .percent.precision(.fractionLength(0)))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .contentTransition(.numericText())
                        }
                        .accessibilityHidden(true)

                        Spacer(minLength: 0)
                    }

                    Slider(value: $upload) { Text("Sharing progress") }
                        .tint(.indigo)
                }
            }
            .padding(24)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 28))
            .padding(20)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(0.9))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if upload >= 1 {
                    upload = 0
                } else {
                    withAnimation(.easeInOut(duration: 0.6)) { upload = min(1, upload + 0.2) }
                }
            }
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
    HourglassLoaderDemo()
}
