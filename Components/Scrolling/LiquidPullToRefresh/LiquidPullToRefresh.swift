// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

// MARK: - Logic

/// Where a pull to refresh is, from resting to settling after a refresh.
nonisolated enum LiquidPullToRefreshPhase: Equatable, Sendable {
    case idle, pulling, armed, refreshing, finishing
}

/// Something that moves a pull to refresh from one phase to the next.
nonisolated enum LiquidPullToRefreshEvent: Equatable, Sendable {
    case pulled(CGFloat, isTouching: Bool)
    case released
    case requested
    case finished
    case settled
}

/// The geometry of the drop for one pull distance, in points from the top edge.
nonisolated struct LiquidPullToRefreshDrop: Equatable {
    var headCenterY: CGFloat
    var headRadius: CGFloat
    var neckY: CGFloat
    var neckHalfWidth: CGFloat
    var baseHalfWidth: CGFloat
}

/// The animated part of the drop: each value goes from 0 to 1.
nonisolated struct LiquidPullToRefreshPose: Equatable {
    var separation: CGFloat = 0
    var ring: CGFloat = 0
    var hold: CGFloat = 0
    var melt: CGFloat = 0
}

nonisolated enum LiquidPullToRefreshLogic {
    static let headGap: CGFloat = 12

    static func pullDistance(contentOffsetY: CGFloat, topInset: CGFloat) -> CGFloat {
        max(0, -(contentOffsetY + topInset))
    }

    static func progress(pull: CGFloat, threshold: CGFloat) -> CGFloat {
        guard threshold > 0 else { return pull > 0 ? 1 : 0 }
        return min(max(pull / threshold, 0), 1)
    }

    /// The space the content moves down by while it refreshes, with the ring in its middle.
    static func holdHeight(radius: CGFloat) -> CGFloat {
        (radius + headGap) * 2
    }

    static func drop(pull: CGFloat, threshold: CGFloat, radius: CGFloat) -> LiquidPullToRefreshDrop {
        let progress = progress(pull: pull, threshold: threshold)
        let headCenterY = pull * (radius * 2 + headGap) / holdHeight(radius: radius) - radius
        return LiquidPullToRefreshDrop(
            headCenterY: headCenterY,
            headRadius: radius,
            neckY: max(0, headCenterY - radius) / 2,
            neckHalfWidth: radius * (0.9 - 0.75 * progress),
            baseHalfWidth: radius * (1.3 + 0.5 * progress)
        )
    }

    static func pose(for phase: LiquidPullToRefreshPhase) -> LiquidPullToRefreshPose {
        switch phase {
        case .idle, .pulling: LiquidPullToRefreshPose()
        case .armed: LiquidPullToRefreshPose(separation: 1)
        case .refreshing: LiquidPullToRefreshPose(separation: 1, ring: 1, hold: 1)
        case .finishing: LiquidPullToRefreshPose(hold: 1, melt: 1)
        }
    }

    /// The pull the drop is drawn at: the finger's, the held space, or nothing as it melts.
    static func drawnPull(live: CGFloat, holdHeight: CGFloat, pose: LiquidPullToRefreshPose) -> CGFloat {
        (live + (holdHeight - live) * pose.hold) * (1 - pose.melt)
    }

    static func next(
        _ phase: LiquidPullToRefreshPhase,
        on event: LiquidPullToRefreshEvent,
        threshold: CGFloat
    ) -> LiquidPullToRefreshPhase {
        switch (phase, event) {
        case (.refreshing, .finished): .finishing
        case (.refreshing, _): .refreshing
        case (.finishing, .settled): .idle
        case (.finishing, _): .finishing
        case (_, .requested): .refreshing
        case (.armed, .released): .refreshing
        case (.pulling, .released): .idle
        case (.armed, .pulled(let pull, _)): pull > 0 ? .armed : .idle
        case (_, .pulled(let pull, let isTouching)):
            if !isTouching || pull <= 0 {
                .idle
            } else {
                progress(pull: pull, threshold: threshold) >= 1 ? .armed : .pulling
            }
        default: phase
        }
    }
}

// MARK: - Shape

private nonisolated struct LiquidPullToRefreshBlob: Shape {
    var pull: CGFloat
    var holdHeight: CGFloat
    var threshold: CGFloat
    var radius: CGFloat
    var pose: LiquidPullToRefreshPose
    var spin: Angle

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(AnimatablePair(pose.separation, pose.ring), AnimatablePair(pose.hold, pose.melt)) }
        set {
            pose = LiquidPullToRefreshPose(
                separation: newValue.first.first,
                ring: newValue.first.second,
                hold: newValue.second.first,
                melt: newValue.second.second
            )
        }
    }

    func path(in rect: CGRect) -> Path {
        let drawn = LiquidPullToRefreshLogic.drawnPull(live: pull, holdHeight: holdHeight, pose: pose)
        let drop = LiquidPullToRefreshLogic.drop(pull: drawn, threshold: threshold, radius: radius)
        let separation = min(max(pose.separation, 0), 1)
        let ring = min(max(pose.ring, 0), 1)
        guard separation > 0 || ring > 0 else { return attached(drop, x: rect.midX) }

        let center = CGPoint(x: rect.midX, y: drop.headCenterY)
        var head = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        if ring > 0 {
            let lineWidth = radius * (1 - 0.6 * ring)
            var arc = Path()
            arc.addArc(
                center: center,
                radius: radius - lineWidth / 2,
                startAngle: spin,
                endAngle: spin + .degrees(360 - 90 * ring),
                clockwise: false
            )
            head = arc.strokedPath(StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        }

        let depth = drop.neckY * (1 - separation)
        guard depth > 0.5 else { return head }
        var remnant = Path()
        remnant.move(to: CGPoint(x: rect.midX - drop.baseHalfWidth, y: 0))
        remnant.addQuadCurve(
            to: CGPoint(x: rect.midX + drop.baseHalfWidth, y: 0),
            control: CGPoint(x: rect.midX, y: depth * 2)
        )
        remnant.closeSubpath()
        return remnant.union(head)
    }

    private func attached(_ drop: LiquidPullToRefreshDrop, x: CGFloat) -> Path {
        let base = drop.baseHalfWidth
        let neck = drop.neckHalfWidth
        let neckY = drop.neckY
        let headY = drop.headCenterY
        let shoulder = headY - radius / 2
        let waist = neckY + (headY - neckY) / 2

        var path = Path()
        path.move(to: CGPoint(x: x - base, y: 0))
        path.addCurve(
            to: CGPoint(x: x - neck, y: neckY),
            control1: CGPoint(x: x - neck - (base - neck) * 0.3, y: 0),
            control2: CGPoint(x: x - neck, y: neckY / 2)
        )
        path.addCurve(
            to: CGPoint(x: x - radius, y: headY),
            control1: CGPoint(x: x - neck, y: waist),
            control2: CGPoint(x: x - radius, y: shoulder)
        )
        path.addArc(
            center: CGPoint(x: x, y: headY),
            radius: radius,
            startAngle: .degrees(180),
            endAngle: .zero,
            clockwise: true
        )
        path.addCurve(
            to: CGPoint(x: x + neck, y: neckY),
            control1: CGPoint(x: x + radius, y: shoulder),
            control2: CGPoint(x: x + neck, y: waist)
        )
        path.addCurve(
            to: CGPoint(x: x + base, y: 0),
            control1: CGPoint(x: x + neck, y: neckY / 2),
            control2: CGPoint(x: x + neck + (base - neck) * 0.3, y: 0)
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - View

/// A scroll view with a liquid pull to refresh: a drop stretches from its top edge and comes off
/// as a spinning ring.
///
/// Pulling the content down stretches a drop whose neck thins as the pull grows. Past
/// ``threshold`` the drop snaps off with a light haptic, and releasing it turns the drop into a
/// spinning ring that holds the content down while ``action`` runs; then the ring melts back up.
/// A pull during a refresh does nothing. The drop hangs from the top of the scroll view, or from
/// an inline navigation bar, so place it under a bar of the same ``tint`` for the look of a drip.
/// A large navigation title moves down with the pull and would sit under the drop: use an inline
/// title. VoiceOver finds a Refresh button at the top, with an announcement when the refresh
/// ends. With Reduce Motion the drop is a plain ring that fills with the pull.
/// It does not use the system refresh control.
struct LiquidPullToRefresh<Content: View>: View {
    /// The color of the drop and the ring.
    var tint: Color = .accentColor
    /// How far, in points, the content must be pulled for the drop to come off and a release to
    /// refresh. Values from about 70 read best.
    var threshold: CGFloat = 100
    /// The work to run on a refresh. The ring spins until it returns.
    let action: @MainActor () async -> Void
    /// The content of the scroll view.
    @ViewBuilder var content: () -> Content

    @State private var phase = LiquidPullToRefreshPhase.idle
    @State private var reading = LiquidPullToRefreshReading()
    @State private var isTouching = false
    @State private var refreshToken: Int?
    @ScaledMetric(relativeTo: .title3) private var radius = 17.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var holdHeight: CGFloat { LiquidPullToRefreshLogic.holdHeight(radius: radius) }

    private var pull: CGFloat {
        LiquidPullToRefreshLogic.pullDistance(contentOffsetY: reading.offsetY, topInset: reading.topInset)
    }

    var body: some View {
        let cap = holdHeight

        ScrollView {
            VStack(spacing: 0) {
                Color.clear
                    .frame(height: phase == .refreshing ? holdHeight : 0)
                    .accessibilityHidden(true)

                content()
            }
        }
        .onScrollGeometryChange(for: LiquidPullToRefreshReading.self) { geometry in
            let inset = geometry.contentInsets.top
            return LiquidPullToRefreshReading(offsetY: min(geometry.contentOffset.y, cap - inset), topInset: inset)
        } action: { _, newValue in
            reading = newValue
            send(.pulled(pull, isTouching: isTouching))
        }
        .onScrollPhaseChange { oldPhase, newPhase in
            isTouching = newPhase == .interacting
            if oldPhase == .interacting, !isTouching {
                send(.released)
            }
        }
        .overlay(alignment: .top) {
            indicator
                .offset(y: -max(0, reading.offsetY + reading.topInset))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .clipped()
        }
        .sensoryFeedback(.impact(weight: .light), trigger: phase) { _, newPhase in newPhase == .armed }
        .task(id: refreshToken) {
            guard refreshToken != nil else { return }
            await action()
            send(.finished)
            AccessibilityNotification.Announcement(String(localized: "Refreshed")).post()
            try? await Task.sleep(for: .seconds(0.6))
            send(.settled)
            refreshToken = nil
        }
    }

    @ViewBuilder private var liquid: some View {
        let pull = pull
        let holdHeight = holdHeight
        let threshold = threshold
        let radius = radius
        let pose = LiquidPullToRefreshLogic.pose(for: phase)

        TimelineView(.animation(paused: phase != .refreshing)) { context in
            let seconds = context.date.timeIntervalSinceReferenceDate
            LiquidPullToRefreshBlob(
                pull: pull,
                holdHeight: holdHeight,
                threshold: threshold,
                radius: radius,
                pose: pose,
                spin: .degrees(seconds.truncatingRemainder(dividingBy: 1) * 360)
            )
        }
    }

    private var plainRing: some View {
        ZStack {
            if phase == .refreshing {
                ProgressView()
                    .tint(tint)
            } else {
                Circle()
                    .trim(from: 0, to: LiquidPullToRefreshLogic.progress(pull: pull, threshold: threshold))
                    .stroke(tint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: radius * 2, height: radius * 2)
        .opacity(phase == .finishing ? 0 : 1)
        .animation(phase == .finishing ? nil : .easeInOut(duration: 0.25), value: phase)
        .frame(height: phase == .refreshing ? holdHeight : max(radius * 2, min(pull, holdHeight)))
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var indicator: some View {
        Group {
            if reduceMotion {
                plainRing
            } else {
                liquid.foregroundStyle(tint)
            }
        }
        .frame(width: radius * 4, height: holdHeight)
        .contentShape(.accessibility, .rect)
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel(phase == .refreshing || phase == .finishing ? "Refreshing" : "Refresh")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { send(.requested) }
        .accessibilitySortPriority(1)
    }

    private func send(_ event: LiquidPullToRefreshEvent) {
        let next = LiquidPullToRefreshLogic.next(phase, on: event, threshold: threshold)
        guard next != phase else { return }
        let animation: Animation? = if reduceMotion || next == .idle && phase == .finishing {
            nil
        } else if next == .armed {
            .bouncy(duration: 0.3, extraBounce: 0.2)
        } else {
            .smooth(duration: 0.5)
        }
        withAnimation(animation) { phase = next }
        if next == .refreshing {
            refreshToken = (refreshToken ?? 0) + 1
        }
    }
}

private nonisolated struct LiquidPullToRefreshReading: Equatable {
    var offsetY: CGFloat = 0
    var topInset: CGFloat = 0
}

// MARK: - Demo

private struct LiquidPullToRefreshDemoMessage: Identifiable {
    let id = UUID()
    let sender: String
    let text: String
    let time: String
    let hue: Double
}

struct LiquidPullToRefreshDemo: View {
    @State private var messages = Self.inbox
    @State private var arrivals = 0

    var body: some View {
        VStack(spacing: 0) {
            header

            LiquidPullToRefresh(tint: .indigo) {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled else { return }
                let next = Self.incoming[arrivals % Self.incoming.count]
                arrivals += 1
                withAnimation(.smooth) {
                    messages.insert(.init(sender: next.sender, text: next.text, time: next.time, hue: next.hue), at: 0)
                }
            } content: {
                LazyVStack(spacing: 0) {
                    ForEach(messages) { message in
                        row(message)
                        Divider().padding(.leading, 76)
                    }
                }
            }
        }
        .background(Color(.systemBackground))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Messages")
                .font(.largeTitle.bold())

            Text("Pull down to check for new ones")
                .font(.subheadline)
                .opacity(0.8)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 16)
        .background(.indigo, ignoresSafeAreaEdges: .top)
    }

    private func row(_ message: LiquidPullToRefreshDemoMessage) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(String(message.sender.prefix(1)))
                .font(.headline)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color(hue: message.hue, saturation: 0.55, brightness: 0.8), in: .circle)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(message.sender)
                        .font(.headline)

                    Spacer()

                    Text(message.time)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Text(message.text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private static let inbox: [LiquidPullToRefreshDemoMessage] = [
        .init(sender: "Maya", text: "The photos from Saturday are up, take a look when you can.", time: "9:12", hue: 0.02),
        .init(sender: "Theo", text: "Running ten minutes late, save me a seat.", time: "8:47", hue: 0.33),
        .init(sender: "Iris", text: "Can you send me the notes from the meeting?", time: "8:30", hue: 0.58),
        .init(sender: "Jonah", text: "Dinner on Friday still works for me.", time: "Yesterday", hue: 0.12),
        .init(sender: "Lena", text: "I found the recipe, it needs way more garlic than I thought.", time: "Yesterday", hue: 0.8),
        .init(sender: "Omar", text: "Tickets are booked, see you at the station.", time: "Monday", hue: 0.45),
        .init(sender: "Rosa", text: "Thanks for the plant, it already has a new leaf.", time: "Sunday", hue: 0.92),
        .init(sender: "Felix", text: "The bike is fixed, you can pick it up any time.", time: "Saturday", hue: 0.2),
        .init(sender: "Nadia", text: "Happy to help with the move next weekend.", time: "Friday", hue: 0.66),
    ]

    private static let incoming: [LiquidPullToRefreshDemoMessage] = [
        .init(sender: "Sam", text: "Just landed, heading home now.", time: "Now", hue: 0.5),
        .init(sender: "Ines", text: "Coffee tomorrow morning?", time: "Now", hue: 0.08),
        .init(sender: "Kai", text: "The package arrived, thank you!", time: "Now", hue: 0.75),
    ]
}

#Preview {
    LiquidPullToRefreshDemo()
}
