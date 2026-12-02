// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A card whose bottom trailing corner peels back like a sticker to reveal what lies beneath it.
///
/// A drag that starts at the corner folds the card along the line halfway between the corner and
/// the finger. The folded part shows its paper back, shaded where it curls, and casts a shadow on
/// what it uncovers. Released past `threshold`, the card peels off; before it, the corner falls
/// back. In a right-to-left layout the corner is the bottom left one. VoiceOver users get a
/// Reveal action, and with Reduce Motion the front fades away instead of folding. To start over,
/// change the view's `id`.
struct CornerPeelReveal<Front: View, Revealed: View>: View {
    /// How far the card has to be peeled when the finger lifts for it to come off, from 0.05 to 1.
    ///
    /// 1 is the whole card folded away.
    var threshold: Double = 0.3
    /// How far the corner rests peeled back, from 0 to 1 on the same scale as `threshold`.
    ///
    /// A small value like 0.04 leaves a curled corner that invites a drag. Changing it inside
    /// `withAnimation` lifts the corner and lets it fall, as a hint. A drag puts the tip under the
    /// finger, so the lift never counts toward `threshold`; keep it small enough that the tip
    /// stays inside `grabSize`. Reduce Motion keeps it flat.
    var lift: Double = 0
    /// The rounding of the card's corners, in points. The card clips itself, so the curl can reach
    /// past its edges.
    var cornerRadius: CGFloat = 24
    /// The color of the back of the card, seen on the folded part.
    var paperColor: Color = Color(white: 0.95)
    /// The side of the square at the corner where a drag can start, in points. At least 44.
    var grabSize: CGFloat = 64
    /// The name of the accessibility action that peels the card off.
    var revealActionName: LocalizedStringResource = "Reveal"
    /// Runs once, when the card starts to peel off, by a drag or by VoiceOver.
    var onReveal: (() -> Void)? = nil
    /// The card itself. It sets the size of the component.
    @ViewBuilder var front: () -> Front
    /// The view under the card, stretched to its size. VoiceOver skips it until it is revealed.
    @ViewBuilder var revealed: () -> Revealed

    @State private var size = CGSize.zero
    @State private var dragPeel: CGSize?
    @GestureState private var isDragging = false
    @State private var offPeel: CGSize?
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var corner: CGPoint { CornerPeelRevealLogic.corner(in: size, layoutDirection: layoutDirection) }
    private var restingPeel: CGSize { reduceMotion ? .zero : CornerPeelRevealLogic.liftPeel(lift, from: corner, in: size) }
    private var isRevealed: Bool { offPeel != nil }

    private var isPastThreshold: Bool {
        guard let dragPeel else { return false }
        return CornerPeelRevealLogic.shouldPeelOff(progress: progress(of: dragPeel), threshold: threshold)
    }

    var body: some View {
        front()
            .onGeometryChange(for: CGSize.self, of: \.size) { size = $0 }
            .accessibilityElement(children: .combine)
            .accessibilityAction(named: Text(revealActionName)) { peelOff() }
            .modifier(
                CornerPeelRevealSurface(
                    peel: offPeel.map { CornerPeelRevealLogic.offPeel($0, from: corner, in: size) } ?? dragPeel ?? restingPeel,
                    corner: corner,
                    size: size,
                    cornerRadius: cornerRadius,
                    paperColor: paperColor,
                    threshold: threshold,
                    folds: !reduceMotion
                )
            )
            .overlay(alignment: .bottomTrailing) {
                Color.clear
                    .frame(width: max(grabSize, 44), height: max(grabSize, 44))
                    .contentShape(.rect)
                    .gesture(drag)
                    .accessibilityHidden(true)
            }
            .coordinateSpace(.named(CornerPeelRevealLogic.space))
            .onChange(of: isDragging) { _, isNowDragging in
                if !isNowDragging, dragPeel != nil, !isRevealed { springBack() }
            }
            .accessibilityHidden(isRevealed)
            .allowsHitTesting(!isRevealed)
            .background {
                revealed()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
                    .accessibilityHidden(!isRevealed)
            }
            .sensoryFeedback(.impact(weight: .light), trigger: isPastThreshold) { _, isNowPast in isNowPast }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named(CornerPeelRevealLogic.space))
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { value in
                guard !isRevealed else { return }
                withAnimation(.interactiveSpring(duration: 0.15)) {
                    dragPeel = CornerPeelRevealLogic.peel(toward: value.location, from: corner, in: size)
                }
            }
            .onEnded { value in
                guard !isRevealed else { return }
                let peel = CornerPeelRevealLogic.peel(toward: value.location, from: corner, in: size)

                if CornerPeelRevealLogic.shouldPeelOff(progress: progress(of: peel), threshold: threshold) {
                    dragPeel = peel
                    peelOff()
                } else {
                    springBack()
                }
            }
    }

    private func springBack() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.25) : .spring(duration: 0.45, bounce: 0)) {
            dragPeel = nil
        }
    }

    private func progress(of peel: CGSize) -> Double {
        CornerPeelRevealLogic.progress(of: peel, from: corner, in: size)
    }

    private func peelOff() {
        guard !isRevealed else { return }
        let target = CornerPeelRevealLogic.offPeel(dragPeel ?? restingPeel, from: corner, in: size)
        withAnimation(reduceMotion ? .easeOut(duration: 0.3) : .easeOut(duration: 0.55)) {
            offPeel = target
            dragPeel = nil
        }
        onReveal?()
    }
}

/// `Animatable`, so the fold, the flap and their gradients follow the corner frame by frame:
/// paths and gradients built from state would jump instead.
private struct CornerPeelRevealSurface: ViewModifier, Animatable {
    var peel: CGSize
    let corner: CGPoint
    let size: CGSize
    let cornerRadius: CGFloat
    let paperColor: Color
    let threshold: Double
    let folds: Bool

    private let shadowDepth: CGFloat = 28

    nonisolated var animatableData: CGSize.AnimatableData {
        get { peel.animatableData }
        set { peel.animatableData = newValue }
    }

    func body(content: Content) -> some View {
        let clamped = CornerPeelRevealLogic.peel(peel, from: corner, in: size)
        let progress = CornerPeelRevealLogic.progress(of: clamped, from: corner, in: size)
        let fold = folds ? CornerPeelRevealLogic.fold(corner: corner, peel: clamped) : nil
        let card = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: cornerRadius, style: .continuous)
        let folded = card.intersection(polygon(CornerPeelRevealLogic.foldedPolygon(in: size, fold: fold)))
        let midpoint = fold?.midpoint ?? corner
        let normal = fold?.normal ?? .zero
        let tip = CGPoint(x: corner.x + clamped.width, y: corner.y + clamped.height)
        let shadowEnd = CGPoint(x: midpoint.x - normal.dx * shadowDepth, y: midpoint.y - normal.dy * shadowDepth)

        return content
            .mask {
                card.intersection(polygon(CornerPeelRevealLogic.visiblePolygon(in: size, fold: fold)))
                    .environment(\.layoutDirection, .leftToRight)
            }
            .background {
                folded
                    .fill(LinearGradient(colors: [.black.opacity(0.35), .clear], startPoint: unit(midpoint), endPoint: unit(shadowEnd)))
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityHidden(true)
            }
            .overlay {
                if let fold {
                    let flap = folded.applying(CornerPeelRevealLogic.reflection(across: fold))
                    ZStack {
                        flap.fill(paperColor)
                        flap.fill(
                            LinearGradient(
                                stops: [
                                    .init(color: .black.opacity(0.28), location: 0),
                                    .init(color: .black.opacity(0.04), location: 0.3),
                                    .init(color: .white.opacity(0.5), location: 0.62),
                                    .init(color: .black.opacity(0.1), location: 1),
                                ],
                                startPoint: unit(midpoint),
                                endPoint: unit(tip)
                            )
                        )
                    }
                    .compositingGroup()
                    .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityHidden(true)
                }
            }
            .opacity(CornerPeelRevealLogic.opacity(progress: progress, threshold: threshold, folds: folds))
    }

    private func polygon(_ points: [CGPoint]) -> Path {
        Path { path in
            guard !points.isEmpty else { return }
            path.addLines(points)
            path.closeSubpath()
        }
    }

    private func unit(_ point: CGPoint) -> UnitPoint {
        UnitPoint(x: point.x / max(size.width, 1), y: point.y / max(size.height, 1))
    }
}

/// The geometry of the peel. Points are in the card's own space, unmirrored: in a right-to-left
/// layout the corner is at the bottom left.
nonisolated enum CornerPeelRevealLogic {
    /// The line the card folds along.
    struct Fold: Equatable {
        /// The point halfway between the corner and where it was dragged.
        var midpoint: CGPoint
        /// A unit vector from the corner toward where it was dragged. The corner's side folds over.
        var normal: CGVector

        func side(of point: CGPoint) -> CGFloat {
            (point.x - midpoint.x) * normal.dx + (point.y - midpoint.y) * normal.dy
        }
    }

    private static let fadeSpan = 0.3
    static let space = "CornerPeelRevealCard"

    static func corner(in size: CGSize, layoutDirection: LayoutDirection) -> CGPoint {
        CGPoint(x: layoutDirection == .rightToLeft ? 0 : size.width, y: size.height)
    }

    /// The peel that puts the tip of the corner under the finger, whatever the corner rested at.
    static func peel(toward location: CGPoint, from corner: CGPoint, in size: CGSize) -> CGSize {
        peel(CGSize(width: location.x - corner.x, height: location.y - corner.y), from: corner, in: size)
    }

    /// Keeps a drag pointed into the card, and no longer than the drag that folds all of it away.
    static func peel(_ translation: CGSize, from corner: CGPoint, in size: CGSize) -> CGSize {
        let inwardX: CGFloat = corner.x > size.width / 2 ? -1 : 1
        let inwardY: CGFloat = corner.y > size.height / 2 ? -1 : 1
        let peel = CGSize(width: inwardX * max(translation.width * inwardX, 0), height: inwardY * max(translation.height * inwardY, 0))
        let length = hypot(peel.width, peel.height)
        let off = offPeel(peel, from: corner, in: size)
        let limit = hypot(off.width, off.height)
        guard length > limit, length > 0 else { return peel }
        return CGSize(width: peel.width * limit / length, height: peel.height * limit / length)
    }

    /// The fold for a corner dragged by `peel`: the perpendicular bisector of the drag.
    static func fold(corner: CGPoint, peel: CGSize) -> Fold? {
        let length = hypot(peel.width, peel.height)
        guard length > 0.001 else { return nil }
        return Fold(
            midpoint: CGPoint(x: corner.x + peel.width / 2, y: corner.y + peel.height / 2),
            normal: CGVector(dx: peel.width / length, dy: peel.height / length)
        )
    }

    /// The mirror image across the fold, which carries the corner onto the point it was dragged to.
    static func reflection(across fold: Fold) -> CGAffineTransform {
        let (x, y) = (fold.normal.dx, fold.normal.dy)
        let offset = 2 * (fold.midpoint.x * x + fold.midpoint.y * y)
        return CGAffineTransform(a: 1 - 2 * x * x, b: -2 * x * y, c: -2 * x * y, d: 1 - 2 * y * y, tx: offset * x, ty: offset * y)
    }

    /// The part of the card that stays flat, clockwise from the top left.
    static func visiblePolygon(in size: CGSize, fold: Fold?) -> [CGPoint] {
        guard let fold else { return rectangle(size) }
        return clip(rectangle(size), by: fold, keeping: 1)
    }

    /// The part of the card that folds over, before its reflection.
    static func foldedPolygon(in size: CGSize, fold: Fold?) -> [CGPoint] {
        guard let fold else { return [] }
        return clip(rectangle(size), by: fold, keeping: -1)
    }

    /// The drag that folds the whole card away, in the direction of `peel`, or along the diagonal.
    static func offPeel(_ peel: CGSize, from corner: CGPoint, in size: CGSize) -> CGSize {
        let direction = unit(peel) ?? diagonal(from: corner, in: size)
        let distance = 2 * reach(along: direction, from: corner, in: size) + 1
        return CGSize(width: direction.dx * distance, height: direction.dy * distance)
    }

    /// The drag that rests the corner `amount` of the way along the diagonal.
    static func liftPeel(_ amount: Double, from corner: CGPoint, in size: CGSize) -> CGSize {
        let direction = diagonal(from: corner, in: size)
        let distance = 2 * reach(along: direction, from: corner, in: size) * min(max(amount, 0), 1)
        return CGSize(width: direction.dx * distance, height: direction.dy * distance)
    }

    /// How far the fold has crossed the card, from 0 to 1, where 1 leaves nothing of it flat.
    static func progress(of peel: CGSize, from corner: CGPoint, in size: CGSize) -> Double {
        guard let direction = unit(peel) else { return 0 }
        let reach = reach(along: direction, from: corner, in: size)
        guard reach > 0 else { return 0 }
        return min(hypot(peel.width, peel.height) / (2 * reach), 1)
    }

    static func shouldPeelOff(progress: Double, threshold: Double) -> Bool {
        progress >= min(max(threshold, 0.05), 1)
    }

    /// A folding front fades only as the last of it goes. Without the fold, with Reduce Motion, it
    /// fades with the drag, to half at the threshold.
    static func opacity(progress: Double, threshold: Double, folds: Bool) -> Double {
        if folds { return min(max((1 - progress) / fadeSpan, 0), 1) }
        return max(1 - progress / (2 * min(max(threshold, 0.05), 1)), 0)
    }

    private static func rectangle(_ size: CGSize) -> [CGPoint] {
        [.zero, CGPoint(x: size.width, y: 0), CGPoint(x: size.width, y: size.height), CGPoint(x: 0, y: size.height)]
    }

    private static func clip(_ polygon: [CGPoint], by fold: Fold, keeping sign: CGFloat) -> [CGPoint] {
        var result: [CGPoint] = []
        for (index, point) in polygon.enumerated() {
            let next = polygon[(index + 1) % polygon.count]
            let here = fold.side(of: point) * sign
            let there = fold.side(of: next) * sign
            if here >= 0 { result.append(point) }
            if (here > 0 && there < 0) || (here < 0 && there > 0) {
                let t = here / (here - there)
                result.append(CGPoint(x: point.x + (next.x - point.x) * t, y: point.y + (next.y - point.y) * t))
            }
        }
        return result
    }

    private static func unit(_ vector: CGSize) -> CGVector? {
        let length = hypot(vector.width, vector.height)
        guard length > 0.001 else { return nil }
        return CGVector(dx: vector.width / length, dy: vector.height / length)
    }

    private static func diagonal(from corner: CGPoint, in size: CGSize) -> CGVector {
        unit(CGSize(width: size.width - 2 * corner.x, height: size.height - 2 * corner.y)) ?? CGVector(dx: 0, dy: -1)
    }

    /// How far along `direction` the farthest point of the card lies from the corner.
    private static func reach(along direction: CGVector, from corner: CGPoint, in size: CGSize) -> CGFloat {
        rectangle(size).map { ($0.x - corner.x) * direction.dx + ($0.y - corner.y) * direction.dy }.max() ?? 0
    }
}

// MARK: - Demo

struct CornerPeelRevealDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var lift = 0.0
    @State private var coupon = 0
    @State private var isRevealed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()

            VStack(spacing: 28) {
                VStack(spacing: 8) {
                    Text(isRevealed ? "Here is your code" : "A treat for you")
                        .font(.largeTitle.bold())
                    Text(isRevealed ? "Show it at checkout before Sunday." : "Peel back the corner of the coupon.")
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)

                CornerPeelReveal(lift: lift, onReveal: { isRevealed = true }) {
                    couponFront
                } revealed: {
                    couponCode
                }
                .fixedSize(horizontal: false, vertical: true)
                .id(coupon)
                .shadow(color: .black.opacity(0.12), radius: 14, y: 8)

                Button("New coupon", systemImage: "arrow.counterclockwise") {
                    coupon += 1
                    withAnimation { isRevealed = false }
                }
                .buttonStyle(.bordered)
                .opacity(isRevealed ? 1 : 0)
                .disabled(!isRevealed)
                .accessibilityHidden(!isRevealed)
            }
            .padding(24)
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .onChange(of: isAutoPlaying) {
            withAnimation(.spring(duration: 0.4, bounce: 0)) { lift = 0 }
        }
        .task {
            guard !reduceMotion else { return }
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                withAnimation(.easeInOut(duration: 0.8)) { lift = lift == 0 ? 0.08 : 0 }
            }
        }
    }

    private var couponFront: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Weekend treat", systemImage: "gift.fill")
                .font(.headline)
            Spacer(minLength: 12)
            Text("30% off")
                .font(.system(.largeTitle, design: .rounded, weight: .heavy))
            Text("your next order")
                .font(.subheadline.weight(.medium))
            Spacer(minLength: 12)
            HStack(spacing: 4) {
                Spacer()
                Text("Peel here")
                Image(systemName: "arrow.up.backward")
                    .accessibilityHidden(true)
            }
            .font(.footnote.weight(.semibold))
        }
        .foregroundStyle(.white)
        .padding(26)
        .frame(maxWidth: .infinity, minHeight: 220, alignment: .leading)
        .background(LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.55), style: StrokeStyle(lineWidth: 2, dash: [7, 6]))
                .padding(10)
        }
    }

    private var couponCode: some View {
        VStack(spacing: 10) {
            Text("Your code")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(verbatim: "TREAT-4821")
                .font(.system(.title, design: .monospaced, weight: .bold))
                .minimumScaleFactor(0.5)
            Label("Valid until Sunday", systemImage: "clock")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.orange.opacity(0.14))
        .background(Color(.secondarySystemGroupedBackground))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [7, 6]))
                .padding(10)
        }
        .accessibilityElement(children: .combine)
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
    CornerPeelRevealDemo()
}
