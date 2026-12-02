// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A medal that turns over and takes its color when an achievement unlocks.
///
/// The medal is a scalloped badge on a ribbon, with a symbol in the middle. Until it unlocks it is
/// grey with a padlock, and in progress a ring around it fills toward the goal. When `state`
/// becomes unlocked, the medal flips around its vertical axis to show its color, a shine sweeps
/// across it, a ring of sparks bursts out, and the title and description fade in below, in place
/// of the state. VoiceOver announces the achievement and a success haptic plays. A badge that
/// appears already unlocked shows its color without playing anything.
///
/// With Reduce Motion on, the grey medal crossfades to the colored one, with no flip, shine or
/// sparks.
struct AchievementBadgeUnlock: View {
    /// The SF Symbol in the middle of the medal once it unlocks.
    let systemImage: String
    /// The name of the achievement, shown below the medal once it unlocks and read by VoiceOver.
    let title: LocalizedStringResource
    /// What it took to earn it, shown below the title once it unlocks. `nil` shows the title alone.
    var description: LocalizedStringResource? = nil
    /// The color of the unlocked medal and of the ring of progress. The symbol takes white or black
    /// from it.
    var tint: Color = .orange
    /// Whether the achievement is locked, in progress or unlocked. A change to unlocked plays the
    /// unlock.
    var state: AchievementBadgeUnlockState
    /// The diameter of the medal with its ring, in points, before it scales with Dynamic Type. The
    /// ribbon hangs a fifth of it below.
    var size: CGFloat = 120

    @State private var burst = 0.0
    @ScaledMetric(relativeTo: .largeTitle) private var scale = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let largestScale = 1.6

    var body: some View {
        let side = max(size, 0) * min(scale, largestScale)
        let isUnlocked = state.isUnlocked
        let ringWidth = side * 0.05

        VStack(spacing: side * 0.1) {
            ZStack {
                AchievementBadgeUnlockSparks(progress: burst, tint: tint, side: side)
                    .opacity(isUnlocked ? 1 : 0)

                ZStack {
                    Circle()
                        .stroke(.quaternary, lineWidth: ringWidth)
                    Circle()
                        .trim(from: 0, to: state.progress)
                        .stroke(tint, style: StrokeStyle(lineWidth: ringWidth, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .padding(ringWidth / 2)
                .environment(\.layoutDirection, .leftToRight)
                .opacity(state.isInProgress ? 1 : 0)
                .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: state)

                AchievementBadgeUnlockFlip(
                    degrees: isUnlocked ? 180 : 0,
                    rotates: !reduceMotion,
                    systemImage: systemImage,
                    tint: tint,
                    side: side
                )
                .animation(reduceMotion ? .easeInOut(duration: 0.5) : .spring(duration: 0.9, bounce: 0.3), value: isUnlocked)

                AchievementBadgeUnlockShine(progress: burst, side: side)
                    .opacity(isUnlocked ? 1 : 0)
            }
            .frame(width: side, height: side)
            .padding(.bottom, side * 0.2)

            ZStack(alignment: .top) {
                Text(state.title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .opacity(isUnlocked ? 0 : 1)

                VStack(spacing: 4) {
                    Text(title)
                        .font(.headline)
                    if let description {
                        Text(description)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .opacity(isUnlocked ? 1 : 0)
                .offset(y: isUnlocked || reduceMotion ? 0 : side * 0.06)
            }
            .multilineTextAlignment(.center)
            .animation(.easeOut(duration: 0.5).delay(isUnlocked ? 0.45 : 0), value: isUnlocked)
        }
        .sensoryFeedback(.success, trigger: isUnlocked) { _, isNowUnlocked in isNowUnlocked }
        .onChange(of: isUnlocked) { _, isNowUnlocked in
            guard isNowUnlocked else { return }
            let name = String(localized: title)
            AccessibilityNotification.Announcement(String(localized: "Achievement unlocked: \(name)")).post()
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1.3).delay(0.35)) { burst += 1 }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(state.title))
        .accessibilityCustomContent(
            AccessibilityCustomContentKey("Description"),
            isUnlocked ? description.map { Text($0) } : nil,
            importance: .high
        )
    }
}

/// Where an achievement stands: locked, on its way to a goal, or unlocked.
nonisolated enum AchievementBadgeUnlockState: Equatable, Sendable {
    case locked
    case inProgress(completed: Int, total: Int)
    case unlocked

    /// The state after `completed` of `total` steps: locked with none done, unlocked at the goal,
    /// and in progress between them. A goal of zero or less stays locked.
    init(completed: Int, of total: Int) {
        if total <= 0 || completed <= 0 {
            self = .locked
        } else if completed >= total {
            self = .unlocked
        } else {
            self = .inProgress(completed: completed, total: total)
        }
    }

    /// How far along it is, from 0 to 1.
    var progress: Double {
        switch self {
        case .locked: 0
        case .unlocked: 1
        case .inProgress(let completed, let total):
            total > 0 ? min(max(Double(completed) / Double(total), 0), 1) : 0
        }
    }

    var isUnlocked: Bool { self == .unlocked }

    var isInProgress: Bool {
        if case .inProgress = self { return true }
        return false
    }

    /// What the badge shows and VoiceOver reads for the state.
    var title: LocalizedStringResource {
        switch self {
        case .locked: "Locked"
        case .unlocked: "Unlocked"
        case .inProgress(let completed, let total): "\(completed) of \(total)"
        }
    }
}

/// A circle with a scalloped edge, the shape of the medal.
nonisolated struct AchievementBadgeUnlockScallop: Shape {
    var count = 12
    var depth = 0.08

    func path(in rect: CGRect) -> Path {
        let points = Self.points(count: count, depth: depth, in: rect)
        var path = Path()
        guard let start = points.last else { return path }
        path.move(to: start)
        for index in stride(from: 0, to: points.count, by: 2) {
            path.addQuadCurve(to: points[index + 1], control: points[index])
        }
        path.closeSubpath()
        return path
    }

    /// The control point of each scallop followed by the valley after it, clockwise from the top.
    ///
    /// - Parameters:
    ///   - count: The number of scallops, at least 3.
    ///   - depth: How far the valleys sit inside the edge, as a fraction of the radius from 0 to 0.5.
    ///   - rect: The square the scallops peak on; a rectangle uses its shorter side.
    /// - Returns: `count * 2` points, alternating control points and valleys.
    static func points(count: Int, depth: Double, in rect: CGRect) -> [CGPoint] {
        let scallops = max(count, 3)
        let radius = min(rect.width, rect.height) / 2
        let valley = radius * (1 - min(max(depth, 0), 0.5))
        let step = Double.pi / Double(scallops)
        let control = 2 * radius - valley * cos(step)
        let center = CGPoint(x: rect.midX, y: rect.midY)

        return (0..<(scallops * 2)).map { index in
            let angle = -Double.pi / 2 + Double(index) * step
            let distance = index.isMultiple(of: 2) ? control : valley
            return CGPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance)
        }
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct AchievementBadgeUnlockContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// Animatable so the face is chosen from the angle on every frame, at the moment the medal is edge-on.
private struct AchievementBadgeUnlockFlip: View, Animatable {
    nonisolated var degrees: Double
    let rotates: Bool
    let systemImage: String
    let tint: Color
    let side: CGFloat

    nonisolated var animatableData: Double {
        get { degrees }
        set { degrees = newValue }
    }

    var body: some View {
        let turned = min(max(degrees / 180, 0), 1)
        let showsColor = rotates ? degrees >= 90 : turned > 0

        ZStack {
            AchievementBadgeUnlockMedal(systemImage: "lock.fill", metal: .gray, side: side)
                .opacity(rotates && showsColor ? 0 : 1)

            AchievementBadgeUnlockMedal(systemImage: systemImage, metal: tint, side: side)
                .rotation3DEffect(.degrees(rotates ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                .opacity(rotates ? (showsColor ? 1 : 0) : turned)
        }
        .rotation3DEffect(.degrees(rotates ? degrees : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
    }
}

private struct AchievementBadgeUnlockMedal: View {
    let systemImage: String
    let metal: Color
    let side: CGFloat

    var body: some View {
        let medal = side * 0.8
        let disc = side * 0.52
        let ribbon = side * 0.6

        ZStack {
            AchievementBadgeUnlockRibbon()
                .fill(LinearGradient(
                    colors: [metal.mix(with: .black, by: 0.15), metal.mix(with: .black, by: 0.4)],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .frame(width: ribbon, height: ribbon)
                .offset(y: side * 0.4)

            AchievementBadgeUnlockScallop()
                .fill(LinearGradient(
                    colors: [
                        metal.mix(with: .white, by: 0.55),
                        metal,
                        metal.mix(with: .black, by: 0.3),
                        metal.mix(with: .white, by: 0.35),
                        metal.mix(with: .black, by: 0.15)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .frame(width: medal, height: medal)
                .shadow(color: .black.opacity(0.25), radius: side * 0.04, y: side * 0.02)

            Circle()
                .fill(LinearGradient(
                    colors: [metal.mix(with: .black, by: 0.25), metal.mix(with: .white, by: 0.1)],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .overlay(Circle().strokeBorder(metal.mix(with: .white, by: 0.6), lineWidth: side * 0.02))
                .frame(width: disc, height: disc)

            Image(systemName: systemImage)
                .font(.system(size: side * 0.22, weight: .bold))
                .foregroundStyle(AchievementBadgeUnlockContrastingForeground(background: metal))
                .shadow(color: .black.opacity(0.2), radius: 1, y: 1)
        }
        .accessibilityHidden(true)
    }
}

nonisolated private struct AchievementBadgeUnlockRibbon: Shape {
    func path(in rect: CGRect) -> Path {
        let tail = [(0.3, 0.0), (0.56, 0.0), (0.44, 1.0), (0.27, 0.84), (0.12, 0.94)]
        var path = Path()
        for isRight in [false, true] {
            path.addLines(tail.map { x, y in
                CGPoint(x: rect.minX + rect.width * (isRight ? 1 - x : x), y: rect.minY + rect.height * y)
            })
            path.closeSubpath()
        }
        return path
    }
}

// Each whole step of `progress` is one burst, so a value with no fraction draws nothing.
private struct AchievementBadgeUnlockSparks: View, Animatable {
    nonisolated var progress: Double
    let tint: Color
    let side: CGFloat

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    private let count = 14

    var body: some View {
        let phase = progress - progress.rounded(.down)
        let distance = side * (0.42 + 0.4 * phase)
        let dot = side * 0.1 * (1 - phase / 2)

        ZStack {
            ForEach(0..<count, id: \.self) { index in
                let angle = (Double(index) + 0.5) / Double(count) * 2 * .pi
                let isSmall = index.isMultiple(of: 2)
                let width = isSmall ? dot * 0.6 : dot
                Circle()
                    .fill(isSmall ? tint.mix(with: .white, by: 0.5) : tint)
                    .frame(width: width, height: width)
                    .offset(x: cos(angle) * distance, y: sin(angle) * distance)
            }
        }
        .opacity(phase > 0 ? min(1, phase * 8) * (1 - phase * phase) : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct AchievementBadgeUnlockShine: View, Animatable {
    nonisolated var progress: Double
    let side: CGFloat

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let phase = progress - progress.rounded(.down)
        let medal = side * 0.8

        LinearGradient(colors: [.clear, .white.opacity(0.8), .clear], startPoint: .leading, endPoint: .trailing)
            .frame(width: medal * 0.35, height: medal * 1.4)
            .rotationEffect(.degrees(20))
            .offset(x: medal * (phase * 1.5 - 0.75))
            .opacity(phase > 0 ? 1 : 0)
            .frame(width: medal, height: medal)
            .clipShape(AchievementBadgeUnlockScallop())
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Demo

struct AchievementBadgeUnlockDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var runs = 2
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let goal = 5

    private var state: AchievementBadgeUnlockState {
        AchievementBadgeUnlockState(completed: runs, of: goal)
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(state.isUnlocked ? 3.2 : 0.9))
                guard !Task.isCancelled, isAutoPlaying else { return }
                runs = state.isUnlocked ? 2 : runs + 1
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Achievements")
                    .font(.largeTitle.bold())
                Text("Small wins, every morning.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 20) {
                AchievementBadgeUnlock(
                    systemImage: "sunrise.fill",
                    title: "Early Bird",
                    description: "Five runs before 7 a.m.",
                    tint: .orange,
                    state: state,
                    size: 150
                )

                Button {
                    runs = state.isUnlocked ? 0 : runs + 1
                } label: {
                    Label(
                        state.isUnlocked ? "Start over" : "Log a run",
                        systemImage: state.isUnlocked ? "arrow.counterclockwise" : "plus"
                    )
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(.orange)
            }
            .padding(.vertical, 28)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 28))

            Text("Your shelf")
                .font(.title3.bold())

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), alignment: .top), count: dynamicTypeSize.isAccessibilitySize ? 2 : 4),
                spacing: 20
            ) {
                AchievementBadgeUnlock(systemImage: "leaf.fill", title: "Green Commute", tint: .green, state: .unlocked, size: 56)
                AchievementBadgeUnlock(systemImage: "figure.run", title: "Marathon", tint: .blue, state: .inProgress(completed: 3, total: 5), size: 56)
                AchievementBadgeUnlock(systemImage: "moon.stars.fill", title: "Night Owl", tint: .purple, state: .locked, size: 56)
                AchievementBadgeUnlock(systemImage: "flame.fill", title: "On Fire", tint: .pink, state: .unlocked, size: 56)
            }
            .padding(.vertical, 20)
            .padding(.horizontal, 12)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 28))
        }
        .padding(20)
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
    AchievementBadgeUnlockDemo()
}
