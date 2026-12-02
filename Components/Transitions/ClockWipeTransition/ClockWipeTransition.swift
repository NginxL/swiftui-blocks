// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A transition that reveals or hides a view with a radial sweep, like the hand of a clock.
/// Use it as `.transition(.clockWipe)` or `.transition(.clockWipe(from: .degrees(90), clockwise: false))`.
///
/// An inserted view appears behind the hand as it turns, and a removed view disappears in front of
/// it, so the two views of an `if`-`else` or a `switch` meet along the hand with no gap. The slice
/// reaches the corners of a view of any aspect ratio, and well past them, so a shadow or a glow
/// drawn outside the view is swept with it and never clipped at rest. It follows whatever animation
/// drives the change. A sweep interrupted by another change goes on from where its hands are, with
/// no jump, though until it settles a wedge from the start angle can show what is behind the views.
///
/// The sweep keeps its direction in a right-to-left layout, the way a clock does. With Reduce
/// Motion on, the view fades instead.
struct ClockWipeTransition: Transition {
    /// Where the hand starts, measured clockwise from twelve o'clock: `.degrees(90)` is three o'clock.
    var startAngle: Angle = .zero
    /// Whether the hand turns clockwise, or counterclockwise when `false`.
    var clockwise = true

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(
            ClockWipeEffect(
                startAngle: startAngle,
                clockwise: clockwise,
                isIdentity: phase.isIdentity,
                hands: ClockWipeTransitionLogic.hands(for: phase)
            )
        )
    }
}

extension Transition where Self == ClockWipeTransition {
    /// A clock wipe that starts at twelve o'clock and turns clockwise.
    static var clockWipe: ClockWipeTransition { ClockWipeTransition() }

    /// A clock wipe that starts at `startAngle`, measured clockwise from twelve o'clock.
    ///
    /// - Parameters:
    ///   - startAngle: Where the hand starts: `.degrees(90)` is three o'clock.
    ///   - clockwise: Whether the hand turns clockwise, or counterclockwise when `false`.
    static func clockWipe(from startAngle: Angle, clockwise: Bool = true) -> ClockWipeTransition {
        ClockWipeTransition(startAngle: startAngle, clockwise: clockwise)
    }
}

nonisolated enum ClockWipeTransitionLogic {
    /// How far past the corners of the view the slice reaches, in points.
    static let overflow: CGFloat = 1000

    /// The two hands that bound the visible slice for a phase, in turns from the start angle.
    ///
    /// The view shows the arc from the `trailing` hand to the `leading` one: an appearing view goes
    /// from (0, 0) to (1, 0) and a disappearing one from (1, 0) to (1, 1). A view whose change is
    /// reversed halfway animates on from the hands it has, so it never jumps.
    static func hands(for phase: TransitionPhase) -> (leading: Double, trailing: Double) {
        if phase.isIdentity { return (1, 0) }
        return phase == .didDisappear ? (1, 1) : (0, 0)
    }

    /// The angle the hand has reached, clockwise from twelve o'clock, after turning `progress` of a full turn.
    static func endAngle(progress: Double, startAngle: Angle, clockwise: Bool) -> Angle {
        let sweep = 360 * min(max(progress, 0), 1)
        return .degrees(startAngle.degrees + (clockwise ? sweep : -sweep))
    }

    /// The radius of the smallest circle centered on `size` that covers its four corners.
    static func coverRadius(in size: CGSize) -> CGFloat {
        hypot(size.width, size.height) / 2
    }

    /// The visible part of a view: the arc from the `trailing` hand to the `leading` one, both in turns.
    static func slice(in rect: CGRect, leading: Double, trailing: Double, startAngle: Angle, clockwise: Bool) -> Path {
        let lead = min(max(leading, 0), 1)
        let trail = min(max(trailing, 0), 1)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = coverRadius(in: rect.size) + overflow
        guard lead > trail else { return Path() }
        guard lead - trail < 1 else {
            return Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        }

        let from = endAngle(progress: trail, startAngle: startAngle, clockwise: clockwise)
        let to = endAngle(progress: lead, startAngle: startAngle, clockwise: clockwise)
        let twelveOClock = Angle.degrees(90)
        var path = Path()
        path.move(to: center)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: min(from, to) - twelveOClock,
            endAngle: max(from, to) - twelveOClock,
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

private struct ClockWipeEffect: ViewModifier {
    let startAngle: Angle
    let clockwise: Bool
    let isIdentity: Bool
    let hands: (leading: Double, trailing: Double)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .clipShape(
                ClockWipeShape(
                    startAngle: startAngle,
                    clockwise: clockwise,
                    leading: reduceMotion ? 1 : hands.leading,
                    trailing: reduceMotion ? 0 : hands.trailing
                )
            )
            .opacity(reduceMotion && !isIdentity ? 0 : 1)
    }
}

nonisolated private struct ClockWipeShape: Shape {
    let startAngle: Angle
    let clockwise: Bool
    var leading: Double
    var trailing: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(leading, trailing) }
        set {
            leading = newValue.first
            trailing = newValue.second
        }
    }

    var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }

    func path(in rect: CGRect) -> Path {
        ClockWipeTransitionLogic.slice(in: rect, leading: leading, trailing: trailing, startAngle: startAngle, clockwise: clockwise)
    }
}

// MARK: - Demo

struct ClockWipeTransitionDemo: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var showsNight = false

    private let examples: [(start: Angle, clockwise: Bool, title: LocalizedStringKey, label: LocalizedStringKey)] = [
        (.zero, true, "12 o'clock", "Starts at 12 o'clock, clockwise"),
        (.degrees(90), false, "3 o'clock", "Starts at 3 o'clock, counterclockwise"),
        (.degrees(270), true, "9 o'clock", "Starts at 9 o'clock, clockwise"),
    ]

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 6) {
                        Text("Pine Ridge")
                            .font(.largeTitle.bold())

                        Text(showsNight ? "Photo 2 of 2" : "Photo 1 of 2")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText())
                    }

                    ZStack {
                        if showsNight {
                            ClockWipeTransitionDemoPicture(isNight: true)
                                .transition(.clockWipe)
                        } else {
                            ClockWipeTransitionDemoPicture(isNight: false)
                                .transition(.clockWipe)
                        }
                    }
                    .aspectRatio(0.95, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: 28))
                    .shadow(color: .black.opacity(0.18), radius: 18, y: 10)

                    Button(action: toggle) {
                        Label("Next picture", systemImage: "forward.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    examplesRow
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying, !reduceMotion else { return }
                toggle()
            }
        }
    }

    private var examplesRow: some View {
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            ForEach(examples.indices, id: \.self) { index in
                let example = examples[index]
                VStack(spacing: 8) {
                    ZStack {
                        if showsNight {
                            tile(colors: [.indigo, .purple], systemImage: "moon.fill")
                                .transition(.clockWipe(from: example.start, clockwise: example.clockwise))
                        } else {
                            tile(colors: [.orange, .pink], systemImage: "sun.max.fill")
                                .transition(.clockWipe(from: example.start, clockwise: example.clockwise))
                        }
                    }
                    .frame(width: 72, height: 72)
                    .clipShape(.rect(cornerRadius: 18))
                    .accessibilityHidden(true)

                    Label(example.title, systemImage: example.clockwise ? "arrow.clockwise" : "arrow.counterclockwise")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(example.label))
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
    }

    private func tile(colors: [Color], systemImage: String) -> some View {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                Image(systemName: systemImage)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.white)
            }
    }

    private func toggle() {
        withAnimation(.easeInOut(duration: 0.9)) { showsNight.toggle() }
    }
}

private struct ClockWipeTransitionDemoPicture: View {
    let isNight: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: isNight ? [Color(red: 0.05, green: 0.06, blue: 0.2), .indigo] : [.orange, .pink, .purple.opacity(0.8)],
                startPoint: .top,
                endPoint: .bottom
            )

            Image(systemName: isNight ? "moon.stars.fill" : "sun.max.fill")
                .font(.system(size: 64, weight: .semibold))
                .foregroundStyle(isNight ? .yellow.opacity(0.9) : .yellow)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 40)

            Image(systemName: "mountain.2.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(isNight ? Color(white: 0.12) : Color(red: 0.45, green: 0.18, blue: 0.32))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .offset(y: 12)

            VStack(alignment: .leading, spacing: 2) {
                Text(isNight ? "Night" : "Sunrise")
                    .font(.title2.bold())

                Text(isNight ? "11:40 PM" : "6:12 AM")
                    .font(.subheadline)
                    .opacity(0.85)
            }
            .foregroundStyle(.white)
            .padding(20)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isNight ? "Mountain ridge at night" : "Mountain ridge at sunrise")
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
    ClockWipeTransitionDemo()
}
