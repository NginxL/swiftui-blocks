// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A sticker placed on a ``TransformableStickerBoard``.
nonisolated struct TransformableStickerBoardItem<Value>: Identifiable {
    var id = UUID()
    /// What the sticker shows, handed to the board's `sticker` closure.
    var value: Value
    /// The center of the sticker in points, from the top left corner of the board in any layout direction.
    var position: CGPoint
    /// The size, where 1 is the board's `stickerSize`.
    var scale: CGFloat = 1
    /// The turn, clockwise on screen.
    var rotation: Angle = .zero
    /// The stacking order: higher is in front. The board keeps it from 0 to the count minus 1.
    var order: Int = 0
}

extension TransformableStickerBoardItem: Equatable where Value: Equatable {}
extension TransformableStickerBoardItem: Hashable where Value: Hashable {}
extension TransformableStickerBoardItem: Sendable where Value: Sendable {}

nonisolated enum TransformableStickerBoardLogic {
    typealias Item = TransformableStickerBoardItem

    /// The scale and the turn that dragging a point from `start` to `location` gives around `center`.
    ///
    /// The turn takes the short way, between -180 and 180 degrees. A grab within a point of the
    /// center changes nothing, because its distance cannot be divided.
    static func handleTransform(center: CGPoint, start: CGPoint, location: CGPoint) -> (scale: CGFloat, rotation: Angle) {
        let from = CGVector(dx: start.x - center.x, dy: start.y - center.y)
        let to = CGVector(dx: location.x - center.x, dy: location.y - center.y)
        let startDistance = hypot(from.dx, from.dy)
        guard startDistance >= 1 else { return (1, .zero) }
        var turn = atan2(to.dy, to.dx) - atan2(from.dy, from.dx)
        if turn > .pi { turn -= 2 * .pi } else if turn <= -.pi { turn += 2 * .pi }
        return (hypot(to.dx, to.dy) / startDistance, .radians(turn))
    }

    static func clampedScale(_ scale: CGFloat, to range: ClosedRange<CGFloat>) -> CGFloat {
        min(max(scale, range.lowerBound), range.upperBound)
    }

    static func clampedPosition(_ point: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: min(max(point.x, 0), size.width), y: min(max(point.y, 0), size.height))
    }

    /// The rotation in whole degrees from 0 to 359, as VoiceOver reads it.
    static func degrees(_ angle: Angle) -> Int {
        let degrees = Int(angle.degrees.rounded()) % 360
        return degrees < 0 ? degrees + 360 : degrees
    }

    /// The item moved, scaled and turned by a gesture, kept inside the board and the scale range.
    static func applying<Value>(
        translation: CGSize,
        scale: CGFloat,
        rotation: Angle,
        to item: Item<Value>,
        in size: CGSize,
        scaleRange: ClosedRange<CGFloat>
    ) -> Item<Value> {
        var item = item
        item.position = clampedPosition(CGPoint(x: item.position.x + translation.width, y: item.position.y + translation.height), in: size)
        item.scale = clampedScale(item.scale * scale, to: scaleRange)
        item.rotation = .radians(item.rotation.radians + rotation.radians)
        return item
    }

    static func bringToFront<Value>(_ id: UUID, in items: inout [Item<Value>]) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].order = (items.map(\.order).max() ?? 0) + 1
        normalizeOrder(&items)
    }

    static func delete<Value>(_ id: UUID, from items: inout [Item<Value>]) {
        items.removeAll { $0.id == id }
        normalizeOrder(&items)
    }

    /// Adds a sticker in front of the others and returns its identifier.
    static func add<Value>(_ value: Value, at position: CGPoint, to items: inout [Item<Value>]) -> UUID {
        let item = Item(value: value, position: position, order: (items.map(\.order).max() ?? -1) + 1)
        items.append(item)
        normalizeOrder(&items)
        return item.id
    }

    private static func normalizeOrder<Value>(_ items: inout [Item<Value>]) {
        let ranked = items.indices.sorted { (items[$0].order, $0) < (items[$1].order, $1) }
        for (rank, index) in ranked.enumerated() { items[index].order = rank }
    }
}

/// A board of stickers that are moved, resized and rotated by touch.
///
/// One finger drags a sticker, and two fingers on it pinch and twist it at once. A tap selects a
/// sticker and brings it to the front with a dashed frame and two handles: the top one deletes it,
/// and dragging the bottom one around the center resizes and rotates it with a single finger. A
/// tap on the empty board clears the selection, and the tray at the bottom adds stickers.
///
/// Stickers are clipped to the board, in the shape `containerShape(_:)` gives it, or a rectangle.
/// The frame and its handles are not, so a handle past the edge of the board still answers. A
/// sticker in a corner can push a handle off screen: drag the sticker back in to reach it.
///
/// The board stays left to right, so positions mean the same in any layout; the stickers and the
/// tray keep the caller's direction. VoiceOver reads each sticker with its size and turn and
/// offers Bigger, Smaller, Rotate, Bring to front and Delete. With Reduce Motion on, stickers and
/// the frame fade in and out instead of growing.
struct TransformableStickerBoard<Value: Hashable, Sticker: View>: View {
    private struct Live {
        var id: UUID?
        var translation = CGSize.zero
        var scale: CGFloat = 1
        var rotation = Angle.zero
    }

    /// The stickers. The board writes them when a gesture ends, a sticker is added or deleted, or a VoiceOver action runs.
    @Binding var items: [TransformableStickerBoardItem<Value>]
    /// The identifier of the selected sticker, or `nil` when none is.
    @Binding var selection: UUID?
    /// The values the tray offers. An empty tray is not shown.
    var tray: [Value] = []
    /// The side of the square each sticker is drawn in at a scale of 1, in points. The tray shows them at 48 points.
    var stickerSize: CGFloat = 96
    /// The smallest and the largest scale a sticker can take.
    var scaleRange: ClosedRange<CGFloat> = 0.5...3
    /// The view of a sticker, drawn in a square of `stickerSize`. Give it an accessibility label when it is not text or a symbol.
    @ViewBuilder var sticker: (Value) -> Sticker

    @State private var boardSize = CGSize.zero
    @State private var touch = Live()
    @State private var handle = Live()
    @GestureState private var isDragging = false
    @GestureState private var isPinching = false
    @GestureState private var isTwisting = false
    @GestureState private var isHandling = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    private let space = "TransformableStickerBoard"
    private let handleSize: CGFloat = 30
    private let handleTouch: CGFloat = 44
    private let traySize: CGFloat = 48
    private let scaleStep: CGFloat = 1.25
    private let rotationStep = Angle.degrees(15)

    private var animation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .snappy(duration: 0.3)
    }

    private var appearance: AnyTransition {
        reduceMotion ? .opacity : .scale.combined(with: .opacity)
    }

    var body: some View {
        ZStack {
            ZStack {
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture { withAnimation(animation) { selection = nil } }
                    .accessibilityHidden(true)

                ForEach(items) { item in
                    stickerView(item)
                }
            }
            .clipShape(ContainerRelativeShape())

            if let item = items.first(where: { $0.id == selection }) {
                selectionFrame(item)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .coordinateSpace(.named(space))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { boardSize = $0 }
        .onChange(of: isDragging || isPinching || isTwisting) { _, touching in
            if !touching { touch = commit(touch) }
        }
        .onChange(of: isHandling) { _, handling in
            if !handling { handle = commit(handle) }
        }
        .environment(\.layoutDirection, .leftToRight)
        .overlay(alignment: .bottom) {
            if !tray.isEmpty { trayView }
        }
    }

    // MARK: - Stickers

    private func stickerView(_ item: TransformableStickerBoardItem<Value>) -> some View {
        let shown = displayed(item)
        return sticker(item.value)
            .environment(\.layoutDirection, layoutDirection)
            .frame(width: stickerSize, height: stickerSize)
            .contentShape(.rect)
            .scaleEffect(shown.scale)
            .rotationEffect(shown.rotation)
            .onTapGesture { select(item.id) }
            .gesture(dragGesture(item.id))
            .simultaneousGesture(pinchGesture(item.id))
            .simultaneousGesture(twistGesture(item.id))
            .accessibilityElement(children: .combine)
            .accessibilityValue(Text("\(Int((shown.scale * 100).rounded())) percent, \(TransformableStickerBoardLogic.degrees(shown.rotation)) degrees"))
            .accessibilityAddTraits(selection == item.id ? .isSelected : [])
            .accessibilityAction(named: "Bigger") { resize(item.id, by: scaleStep) }
            .accessibilityAction(named: "Smaller") { resize(item.id, by: 1 / scaleStep) }
            .accessibilityAction(named: "Rotate") { rotate(item.id) }
            .accessibilityAction(named: "Bring to front") { select(item.id) }
            .accessibilityAction(named: "Delete") { delete(item.id) }
            .position(shown.position)
            .zIndex(Double(item.order))
            .transition(appearance)
    }

    private func displayed(_ item: TransformableStickerBoardItem<Value>) -> TransformableStickerBoardItem<Value> {
        var item = item
        for live in [touch, handle] where live.id == item.id {
            item = TransformableStickerBoardLogic.applying(
                translation: live.translation,
                scale: live.scale,
                rotation: live.rotation,
                to: item,
                in: boardSize,
                scaleRange: scaleRange
            )
        }
        return item
    }

    /// Drag, pinch and twist are separate gestures, so one that never starts cannot keep the
    /// others from ending. Their changes are committed together once the last one ends.
    private func dragGesture(_ id: UUID) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named(space))
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { value in follow(id) { $0.translation = value.translation } }
    }

    private func pinchGesture(_ id: UUID) -> some Gesture {
        MagnifyGesture()
            .updating($isPinching) { _, state, _ in state = true }
            .onChanged { value in follow(id) { $0.scale = value.magnification } }
    }

    private func twistGesture(_ id: UUID) -> some Gesture {
        // With the default threshold, a pinch that never turned left the rotation waiting and deaf to the next twist.
        RotateGesture(minimumAngleDelta: .zero)
            .updating($isTwisting) { _, state, _ in state = true }
            .onChanged { value in follow(id) { $0.rotation = value.rotation } }
    }

    private func follow(_ id: UUID, _ change: (inout Live) -> Void) {
        if touch.id != id { touch = Live(id: id) }
        change(&touch)
    }

    // MARK: - Selection

    private func selectionFrame(_ item: TransformableStickerBoardItem<Value>) -> some View {
        let shown = displayed(item)
        let side = stickerSize * shown.scale + handleSize / 2
        return Color.clear
            .frame(width: side, height: side)
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(.white, style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                    .shadow(color: .black.opacity(0.35), radius: 2)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .topLeading) {
                Button { delete(item.id) } label: {
                    handleLabel("xmark", rotation: shown.rotation)
                        .foregroundStyle(.white)
                        .background(.red, in: .circle)
                        .frame(width: handleTouch, height: handleTouch)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete")
                .offset(x: -handleTouch / 2, y: -handleTouch / 2)
            }
            .overlay(alignment: .bottomTrailing) {
                handleLabel("arrow.up.left.and.arrow.down.right", rotation: shown.rotation)
                    .foregroundStyle(.black)
                    .background(.white, in: .circle)
                    .shadow(color: .black.opacity(0.3), radius: 3, y: 1)
                    .frame(width: handleTouch, height: handleTouch)
                    .contentShape(.circle)
                    .offset(x: handleTouch / 2, y: handleTouch / 2)
                    .gesture(handleGesture(item))
                    .accessibilityHidden(true)
            }
            .rotationEffect(shown.rotation)
            .position(shown.position)
    }

    /// A round handle whose symbol stays upright while the frame turns.
    private func handleLabel(_ symbol: String, rotation: Angle) -> some View {
        Image(systemName: symbol)
            .font(.system(size: handleSize * 0.42, weight: .bold))
            .rotationEffect(.radians(-rotation.radians))
            .frame(width: handleSize, height: handleSize)
    }

    private func handleGesture(_ item: TransformableStickerBoardItem<Value>) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(space))
            .updating($isHandling) { _, state, _ in state = true }
            .onChanged { value in
                let change = TransformableStickerBoardLogic.handleTransform(
                    center: item.position,
                    start: value.startLocation,
                    location: value.location
                )
                handle = Live(id: item.id, scale: change.scale, rotation: change.rotation)
            }
            .onEnded { _ in handle = commit(handle) }
    }

    // MARK: - Tray

    private var trayView: some View {
        let row = HStack(spacing: 8) {
            ForEach(tray, id: \.self) { value in
                Button { add(value) } label: {
                    sticker(value)
                        .frame(width: stickerSize, height: stickerSize)
                        .scaleEffect(traySize / max(stickerSize, 1))
                        .frame(width: traySize, height: traySize)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Adds it to the board")
            }
        }
        .padding(8)

        return ViewThatFits(in: .horizontal) {
            row
            ScrollView(.horizontal, showsIndicators: false) { row }
        }
        .background(.ultraThinMaterial, in: .capsule)
        .padding(12)
    }

    // MARK: - Changes

    /// Commits a finished gesture and returns the empty state to keep. A gesture the system
    /// cancels skips `onEnded`, so this also runs when its flag resets. Running it twice changes nothing.
    private func commit(_ live: Live) -> Live {
        guard let id = live.id, let index = items.firstIndex(where: { $0.id == id }) else { return Live() }
        items[index] = TransformableStickerBoardLogic.applying(
            translation: live.translation,
            scale: live.scale,
            rotation: live.rotation,
            to: items[index],
            in: boardSize,
            scaleRange: scaleRange
        )
        TransformableStickerBoardLogic.bringToFront(id, in: &items)
        selection = id
        return Live()
    }

    private func select(_ id: UUID) {
        withAnimation(animation) {
            TransformableStickerBoardLogic.bringToFront(id, in: &items)
            selection = id
        }
    }

    private func delete(_ id: UUID) {
        withAnimation(animation) {
            TransformableStickerBoardLogic.delete(id, from: &items)
            if selection == id { selection = nil }
        }
    }

    private func add(_ value: Value) {
        let nudge = CGFloat(items.count % 3 - 1) * stickerSize / 4
        let center = CGPoint(x: boardSize.width / 2 + nudge, y: boardSize.height * 0.45 + nudge)
        withAnimation(animation) {
            selection = TransformableStickerBoardLogic.add(value, at: center, to: &items)
        }
    }

    private func resize(_ id: UUID, by factor: CGFloat) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(animation) {
            items[index].scale = TransformableStickerBoardLogic.clampedScale(items[index].scale * factor, to: scaleRange)
        }
    }

    private func rotate(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(animation) {
            items[index].rotation = .radians(items[index].rotation.radians + rotationStep.radians)
        }
    }
}

// MARK: - Demo

private enum TransformableStickerBoardDemoSticker: Hashable {
    case emoji(String)
    case symbol(String, Color)
}

struct TransformableStickerBoardDemo: View {
    @State private var stickers: [TransformableStickerBoardItem<TransformableStickerBoardDemoSticker>] = [
        .init(value: .emoji("😎"), position: CGPoint(x: 110, y: 130), scale: 1.1, rotation: .degrees(-12), order: 0),
        .init(value: .symbol("heart.fill", .pink), position: CGPoint(x: 280, y: 210), scale: 0.8, rotation: .degrees(14), order: 1),
        .init(value: .emoji("🌴"), position: CGPoint(x: 140, y: 340), scale: 1.2, rotation: .degrees(-6), order: 2),
    ]
    @State private var selection: UUID?
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let tray: [TransformableStickerBoardDemoSticker] = [
        .emoji("🌺"), .symbol("star.fill", .yellow), .emoji("🍉"), .symbol("bolt.fill", .orange), .emoji("🐚"), .symbol("sparkles", .cyan),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Decorate")
                    .font(.largeTitle.bold())
                Text("Drag, pinch or twist a sticker. Tap one for its handles.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)

            TransformableStickerBoard(items: $stickers, selection: $selection, tray: tray) { sticker in
                stickerView(sticker)
            }
            .background { scene.clipShape(.rect(cornerRadius: 24)) }
            .containerShape(.rect(cornerRadius: 24))
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task { await autoPlay() }
    }

    @ViewBuilder
    private func stickerView(_ sticker: TransformableStickerBoardDemoSticker) -> some View {
        Group {
            switch sticker {
            case .emoji(let emoji):
                Text(emoji)
                    .font(.system(size: 64))
            case .symbol(let name, let color):
                Image(systemName: name)
                    .font(.system(size: 60, weight: .bold))
                    .foregroundStyle(color.gradient)
            }
        }
        .shadow(color: .black.opacity(0.3), radius: 6, y: 4)
    }

    private var scene: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [.indigo, .purple, .pink, .orange], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 0) {
                Circle()
                    .fill(.yellow.gradient)
                    .frame(width: 140, height: 140)
                    .blur(radius: 2)
                    .offset(y: 60)
                LinearGradient(colors: [.teal, .blue, .indigo], startPoint: .top, endPoint: .bottom)
                    .containerRelativeFrame(.vertical) { height, _ in height * 0.38 }
            }
        }
        .accessibilityHidden(true)
    }

    private func autoPlay() async {
        guard !reduceMotion, let id = stickers.last?.id else { return }
        selection = id
        let poses: [(CGPoint, CGFloat, Angle)] = [
            (CGPoint(x: 240, y: 330), 1.5, .degrees(18)),
            (CGPoint(x: 190, y: 250), 0.9, .degrees(-20)),
            (CGPoint(x: 140, y: 340), 1.2, .degrees(-6)),
        ]
        var step = 0
        while isAutoPlaying {
            try? await Task.sleep(for: .seconds(1.3))
            guard !Task.isCancelled, isAutoPlaying, let index = stickers.firstIndex(where: { $0.id == id }) else { return }
            let pose = poses[step % poses.count]
            withAnimation(.spring(duration: 0.9, bounce: 0.25)) {
                stickers[index].position = pose.0
                stickers[index].scale = pose.1
                stickers[index].rotation = pose.2
            }
            step += 1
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
    TransformableStickerBoardDemo()
}
