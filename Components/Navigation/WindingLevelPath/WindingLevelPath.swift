// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A level map that scrolls up a path winding from side to side, grouped in units.
///
/// Levels before `progress` are finished and show a checkmark, the level at `progress` is the
/// current one, larger, bouncing and marked with a Start bubble, and the rest are locked and
/// grey. Tapping the current level or a finished one calls `onSelect`; tapping a locked one
/// shakes it. The map opens on the current level and scrolls to it again when `progress`
/// changes, and a floating button brings it back once it is scrolled away.
///
/// The sway is a pure function of the index, so any number of levels works. Right-to-left
/// mirrors it. With Reduce Motion the current level does not bounce, a locked one does not
/// shake and the map jumps instead of scrolling. VoiceOver reads each level as its number,
/// its state and its unit.
struct WindingLevelPath: View {
    /// The units, in order. Their levels are numbered one after another, from 1.
    let units: [WindingLevelPathUnit]
    /// How many levels are finished, which makes the next one current. Past the last level,
    /// every level is finished and none is current.
    let progress: Int
    /// How far, in points, the path swings to each side of the center. It shrinks to fit a
    /// narrow width or large text.
    var sway: CGFloat = 84
    /// Called with the index of a finished or the current level when it is tapped.
    let onSelect: (Int) -> Void

    @State private var position = ScrollPosition(idType: Int.self)
    @State private var viewport = CGSize.zero
    @State private var currentEdge: VerticalEdge?
    @ScaledMetric(relativeTo: .title) private var nodeSize = 64.0
    @ScaledMetric(relativeTo: .title3) private var buttonSize = 52.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let currentScale = 1.22
    private let trailWidth: CGFloat = 9
    private let margin: CGFloat = 16

    private var unitSizes: [Int] { units.map(\.levelCount) }

    private var current: Int? {
        WindingLevelPathLogic.currentLevel(progress: progress, levelCount: unitSizes.reduce(0, +))
    }

    private var rowHeight: CGFloat { nodeSize * 1.75 }

    private var amplitude: CGFloat {
        guard viewport.width > 0 else { return sway }
        let room = (viewport.width - nodeSize * currentScale) / 2 - margin * 2
        return max(0, min(sway, room))
    }

    private var returnEdge: VerticalEdge? {
        current == nil ? nil : currentEdge
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(units.indices, id: \.self) { unit in
                    banner(unit)
                        .padding(.top, unit == 0 ? 12 : 36)
                        .padding(.bottom, 32)

                    levels(of: unit)
                }
            }
            .padding(.horizontal, margin)
            .padding(.bottom, 48)
        }
        .scrollPosition($position)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { viewport = $0 }
        .overlay(alignment: .bottomTrailing) {
            ZStack {
                if let returnEdge {
                    returnButton(returnEdge)
                        .padding(20)
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.4, bounce: 0.35), value: returnEdge)
        }
        .onAppear {
            if let current { position.scrollTo(id: current, anchor: .center) }
        }
        .onChange(of: current) {
            currentEdge = nil
            scrollToCurrent()
        }
    }

    private func banner(_ unit: Int) -> some View {
        let color = units[unit].color

        return VStack(alignment: .leading, spacing: 4) {
            Text("Unit \(unit + 1)")
                .font(.footnote.weight(.heavy))
                .textCase(.uppercase)
                .opacity(0.8)
            Text(units[unit].title)
                .font(.title3.bold())
        }
        .foregroundStyle(WindingLevelPathContrastingForeground(background: color))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(color.gradient, in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func levels(of unit: Int) -> some View {
        let range = WindingLevelPathLogic.levels(inUnit: unit, unitSizes: unitSizes)
        let offsets = range.map { amplitude * CGFloat(WindingLevelPathLogic.sway(at: $0)) }
        let finished = max(0, min(progress, range.upperBound) - range.lowerBound)
        let lastSegment = max(0, range.count - 1)
        let color = units[unit].color

        return VStack(spacing: 0) {
            ForEach(range, id: \.self) { index in
                levelRow(index, unit: unit, offset: offsets[index - range.lowerBound])
            }
        }
        .scrollTargetLayout()
        .background(alignment: .top) {
            ZStack {
                WindingLevelPathTrail(offsets: offsets, rowHeight: rowHeight, segments: min(finished, lastSegment)..<lastSegment)
                    .stroke(Color(.systemGray4), style: trailStyle)
                WindingLevelPathTrail(offsets: offsets, rowHeight: rowHeight, segments: 0..<min(finished, lastSegment))
                    .stroke(color, style: trailStyle)
            }
            .accessibilityHidden(true)
        }
    }

    private var trailStyle: StrokeStyle {
        StrokeStyle(lineWidth: trailWidth, lineCap: .round, dash: [0, trailWidth * 2.2])
    }

    private func levelRow(_ index: Int, unit: Int, offset: CGFloat) -> some View {
        let state = WindingLevelPathLogic.state(of: index, progress: progress)
        let viewportHeight = viewport.height

        return WindingLevelPathNode(
            level: index + 1,
            unit: unit + 1,
            state: state,
            color: units[unit].color,
            size: nodeSize,
            currentScale: currentScale
        ) {
            onSelect(index)
        }
        .offset(x: offset)
        .animation(nil, value: offset)
        .frame(maxWidth: .infinity)
        .frame(height: rowHeight)
        .zIndex(state == .current ? 1 : 0)
        .onGeometryChange(for: VerticalEdge?.self) { proxy in
            WindingLevelPathLogic.edge(ofLevelAt: proxy.frame(in: .scrollView).midY, viewportHeight: viewportHeight)
        } action: { edge in
            if state == .current { currentEdge = edge }
        }
        .id(index)
    }

    private func returnButton(_ edge: VerticalEdge) -> some View {
        let color = current.flatMap { WindingLevelPathLogic.unit(of: $0, unitSizes: unitSizes) }.map { units[$0].color } ?? .accentColor

        return Button(action: scrollToCurrent) {
            Image(systemName: edge == .top ? "arrow.up" : "arrow.down")
                .font(.title3.bold())
                .foregroundStyle(WindingLevelPathContrastingForeground(background: color))
                .frame(width: buttonSize, height: buttonSize)
                .background(color.gradient, in: .circle)
                .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Back to current level")
    }

    private func scrollToCurrent() {
        guard let current else { return }
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.6)) {
            position.scrollTo(id: current, anchor: .center)
        }
    }
}

/// A unit of a ``WindingLevelPath``: a banner and the levels under it.
struct WindingLevelPathUnit {
    /// The name shown on the banner, under the unit number.
    var title: LocalizedStringResource
    /// How many levels the unit has.
    var levelCount: Int
    /// The color of its banner, its finished levels and its trail.
    var color: Color
}

/// Where a level of a ``WindingLevelPath`` stands.
nonisolated enum WindingLevelPathState: Equatable {
    /// Done, and can be played again.
    case finished
    /// The next level to play.
    case current
    /// Not reachable yet.
    case locked

    /// The state as VoiceOver reads it.
    var title: LocalizedStringResource {
        switch self {
        case .finished: "Finished"
        case .current: "Current"
        case .locked: "Locked"
        }
    }

    /// The SF Symbol drawn on the level.
    var symbol: String {
        switch self {
        case .finished: "checkmark"
        case .current: "star.fill"
        case .locked: "lock.fill"
        }
    }
}

/// The rules of a ``WindingLevelPath`` that do not need a view.
nonisolated enum WindingLevelPathLogic {
    /// How many levels one full swing, there and back, takes.
    static let period = 8

    /// The horizontal position of a level, from -1 on one side to 1 on the other, 0 at the
    /// first level. It repeats every `period` levels.
    static func sway(at index: Int, period: Int = period) -> Double {
        let period = max(period, 1)
        let phase = ((index % period) + period) % period
        return sin(2 * .pi * Double(phase) / Double(period))
    }

    /// The state of a level when `progress` levels are finished.
    static func state(of index: Int, progress: Int) -> WindingLevelPathState {
        let progress = max(progress, 0)
        return if index < progress { .finished } else if index == progress { .current } else { .locked }
    }

    /// The index of the current level, or `nil` when every level is finished.
    static func currentLevel(progress: Int, levelCount: Int) -> Int? {
        let current = max(progress, 0)
        return current < levelCount ? current : nil
    }

    /// The unit a level belongs to, or `nil` when no unit counts it.
    static func unit(of index: Int, unitSizes: [Int]) -> Int? {
        unitSizes.indices.first { levels(inUnit: $0, unitSizes: unitSizes).contains(index) }
    }

    /// The indices of the levels of a unit.
    static func levels(inUnit unit: Int, unitSizes: [Int]) -> Range<Int> {
        let start = unitSizes.prefix(unit).reduce(0) { $0 + max($1, 0) }
        return start..<(start + max(unitSizes[unit], 0))
    }

    /// The edge of the viewport past which a level has scrolled, or `nil` while its center
    /// is on screen.
    static func edge(ofLevelAt midY: CGFloat, viewportHeight: CGFloat) -> VerticalEdge? {
        if midY < 0 { .top } else if midY > viewportHeight { .bottom } else { nil }
    }
}

/// The dotted trail between the levels of a unit, drawn through the center of each row.
nonisolated struct WindingLevelPathTrail: Shape {
    let offsets: [CGFloat]
    let rowHeight: CGFloat
    let segments: Range<Int>

    func path(in rect: CGRect) -> Path {
        Path { path in
            guard !segments.isEmpty, segments.upperBound < offsets.count else { return }
            let point = { (row: Int) in
                CGPoint(x: rect.midX + offsets[row], y: rowHeight * (CGFloat(row) + 0.5))
            }
            path.move(to: point(segments.lowerBound))
            for row in segments {
                let start = point(row)
                let end = point(row + 1)
                path.addCurve(
                    to: end,
                    control1: CGPoint(x: start.x, y: start.y + rowHeight / 2),
                    control2: CGPoint(x: end.x, y: end.y - rowHeight / 2)
                )
            }
        }
    }
}

private struct WindingLevelPathNode: View {
    let level: Int
    let unit: Int
    let state: WindingLevelPathState
    let color: Color
    let size: CGFloat
    let currentScale: CGFloat
    let action: () -> Void

    @State private var shakes = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var face: Color { state == .locked ? Color(.systemGray4) : color }

    var body: some View {
        let canShake = !reduceMotion

        Button {
            if state == .locked {
                self.shakes += 1
            } else {
                action()
            }
        } label: {
            ZStack {
                Circle()
                    .fill(face.mix(with: .black, by: 0.28))
                    .offset(y: size * 0.09)
                Circle()
                    .fill(face.gradient)
                Image(systemName: state.symbol)
                    .font(.system(size: size * 0.36, weight: .black))
                    .foregroundStyle(state == .locked ? AnyShapeStyle(Color(.systemGray)) : AnyShapeStyle(WindingLevelPathContrastingForeground(background: color)))
            }
            .frame(width: size, height: size)
            .background {
                if state == .current {
                    Circle()
                        .stroke(color.opacity(0.3), lineWidth: size * 0.1)
                        .padding(-size * 0.14)
                }
            }
        }
        .buttonStyle(WindingLevelPathPressStyle())
        .scaleEffect(state == .current ? currentScale : 1)
        .overlay(alignment: .top) {
            if state == .current {
                bubble
                    .frame(height: 0, alignment: .bottom)
                    .offset(y: -size * 0.28)
                    .transition(.scale(scale: 0.6, anchor: .bottom).combined(with: .opacity))
            }
        }
        .modifier(WindingLevelPathBounce(isOn: state == .current && !reduceMotion, height: size * 0.1))
        .keyframeAnimator(initialValue: 0.0, trigger: self.shakes) { content, offset in
            content.offset(x: canShake ? offset : 0)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-10, duration: 0.06)
                CubicKeyframe(9, duration: 0.08)
                CubicKeyframe(-6, duration: 0.08)
                CubicKeyframe(3, duration: 0.07)
                CubicKeyframe(0, duration: 0.06)
            }
        }
        .sensoryFeedback(.error, trigger: self.shakes)
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.4), value: state)
        .accessibilityLabel(Text("Level \(level)"))
        .accessibilityValue(Text("\(Text(state.title)), unit \(unit)"))
    }

    private var bubble: some View {
        Text("Start")
            .font(.subheadline.weight(.heavy))
            .textCase(.uppercase)
            .foregroundStyle(color)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color(.tertiarySystemBackground), in: .capsule)
            .background(alignment: .bottom) {
                Rectangle()
                    .fill(Color(.tertiarySystemBackground))
                    .frame(width: 12, height: 12)
                    .rotationEffect(.degrees(45))
                    .offset(y: 5)
            }
            .compositingGroup()
            .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
            .fixedSize()
            .accessibilityHidden(true)
    }
}

private struct WindingLevelPathPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

private struct WindingLevelPathBounce: ViewModifier {
    let isOn: Bool
    let height: CGFloat

    func body(content: Content) -> some View {
        if isOn {
            content.phaseAnimator([0, -height]) { content, offset in
                content.offset(y: offset)
            } animation: { _ in
                .easeInOut(duration: 0.7)
            }
        } else {
            content
        }
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct WindingLevelPathContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct WindingLevelPathDemo: View {
    private let units = [
        WindingLevelPathUnit(title: "Greetings and basics", levelCount: 10, color: .green),
        WindingLevelPathUnit(title: "Food and drink", levelCount: 10, color: .blue),
        WindingLevelPathUnit(title: "Travel and directions", levelCount: 10, color: .purple),
    ]
    private let levelCount = 30

    @State private var progress = 7
    @State private var replayed: Int?
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true

    var body: some View {
        WindingLevelPath(units: units, progress: progress) { index in
            if index == progress {
                progress += 1
                replayed = nil
            } else {
                replayed = index
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            header
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying, progress < levelCount - 1 {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                progress += 1
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Course map")
                    .font(.title2.bold())

                Spacer()

                Label("\(progress)", systemImage: "flame.fill")
                    .font(.headline)
                    .foregroundStyle(.orange)
                    .contentTransition(.numericText(value: Double(progress)))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(progress) of \(levelCount) levels finished")
            }

            ProgressView(value: Double(progress), total: Double(levelCount))
                .tint(.green)

            HStack {
                Group {
                    if let replayed {
                        Text("Replaying level \(replayed + 1)")
                    } else if progress >= levelCount {
                        Text("Course complete")
                    } else {
                        Text("Tap the current level to finish it")
                    }
                }
                .foregroundStyle(.secondary)

                Spacer()

                if progress >= levelCount {
                    Button {
                        progress = 7
                        replayed = nil
                    } label: {
                        Text("Start over")
                            .bold()
                            .padding(13)
                            .contentShape(.rect)
                            .padding(-13)
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
        .animation(.snappy, value: progress)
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
    WindingLevelPathDemo()
}
