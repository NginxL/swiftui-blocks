// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// Where each card of the fan sits, apart from the views so it can be tested.
///
/// Every card hangs from a pivot `radius` points below the middle card. Offsets and positions
/// are measured from the center of that middle card, along the direction of reading.
nonisolated struct CardFanHandGeometry: Equatable, Sendable {
    var spacing: Angle
    var maximumSpread: Angle
    var radius: CGFloat

    /// The tilt of a card. Neighbors sit `spacing` apart until the hand would open wider than
    /// `maximumSpread`, and from then on they share it, so a larger hand overlaps more.
    func angle(of index: Int, count: Int) -> Angle {
        guard count > 1 else { return .zero }
        let step = min(max(spacing.degrees, 0), max(maximumSpread.degrees, 0) / Double(count - 1))
        return .degrees((Double(index) - Double(count - 1) / 2) * step)
    }

    /// How far the center of a card is from the center of the middle one.
    func offset(of index: Int, count: Int) -> CGSize {
        let radians = angle(of: index, count: count).radians
        return CGSize(width: radius * sin(radians), height: radius * (1 - cos(radians)))
    }

    /// The rectangle that holds every tilted card of the hand.
    func extent(count: Int, card: CGSize) -> CGRect {
        guard count > 0 else { return .zero }
        return (0..<count).map { index in
            let radians = abs(angle(of: index, count: count).radians)
            let offset = offset(of: index, count: count)
            let halfWidth = (card.width * cos(radians) + card.height * sin(radians)) / 2
            let halfHeight = (card.width * sin(radians) + card.height * cos(radians)) / 2
            return CGRect(x: offset.width - halfWidth, y: offset.height - halfHeight, width: halfWidth * 2, height: halfHeight * 2)
        }
        .reduce(CGRect.null) { $0.union($1) }
    }

    /// The card under a horizontal position, or `nil` past the edges of the hand. Where cards
    /// overlap it is the one drawn on top, the later one.
    func index(at x: CGFloat, count: Int, cardWidth: CGFloat) -> Int? {
        (0..<count).last { abs(x - offset(of: $0, count: count).width) <= cardWidth / 2 }
    }
}

nonisolated private struct CardFanHandLayout: Layout {
    var geometry: CardFanHandGeometry

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let extent = geometry.extent(count: subviews.count, card: cardSize(of: subviews))
        return CGSize(width: proposal.width ?? extent.width, height: extent.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let extent = geometry.extent(count: subviews.count, card: cardSize(of: subviews))
        let middle = CGPoint(x: bounds.midX, y: bounds.minY - extent.minY)

        for (index, subview) in subviews.enumerated() {
            let offset = geometry.offset(of: index, count: subviews.count)
            subview.place(at: CGPoint(x: middle.x + offset.width, y: middle.y + offset.height), anchor: .center, proposal: .unspecified)
        }
    }

    private func cardSize(of subviews: Subviews) -> CGSize {
        subviews.reduce(.zero) { size, subview in
            let card = subview.sizeThatFits(.unspecified)
            return CGSize(width: max(size.width, card.width), height: max(size.height, card.height))
        }
    }
}

/// A hand of cards fanned along an arc, like the bottom of a card game.
///
/// Touching a card lifts it out of the fan and straightens it, and sliding the finger sideways
/// moves the lift along the hand. Dragging the lifted card up by `playDistance` plays it: the
/// hand calls `onPlay`, and once the item leaves `items` the others close the gap. Let go
/// lower and it returns. VoiceOver reads each card with its place in the hand and offers an
/// action to play it.
///
/// Give the cards one size and leave room above the hand for the lifted card. Right to left,
/// the first card sits on the trailing side. With Reduce Motion on, a card keeps its tilt as it
/// lifts and the hand changes without moving.
struct CardFanHand<Item: Identifiable, Card: View>: View {
    /// The cards in the hand, in order from the leading edge.
    let items: [Item]
    /// The angle between two neighbors while the hand has room for it.
    var spacing: Angle = .degrees(7)
    /// The widest angle between the first card and the last. Past it, neighbors move closer.
    var maximumSpread: Angle = .degrees(44)
    /// How far below the middle card the pivot of the fan is, in points. A larger radius gives a flatter arc.
    var radius: CGFloat = 380
    /// How far up in points a card has to be dragged from where the touch began to be played when let go.
    var playDistance: CGFloat = 150
    /// The name of the VoiceOver action that plays a card.
    var playActionName: LocalizedStringResource = "Play"
    /// Called with the item when its card is played. Remove it from `items` there, and the card
    /// fades out where it was let go; if it stays in `items`, the card returns to the hand.
    var onPlay: (Item) -> Void
    /// Builds the card of an item.
    @ViewBuilder var card: (Item) -> Card

    @State private var liftedID: Item.ID?
    @State private var grabOrigin: CGSize?
    @State private var travel: CGSize = .zero
    @State private var playedID: Item.ID?
    @State private var cardWidth: CGFloat = 0
    @State private var width: CGFloat = 0
    @GestureState private var isTouching = false
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let liftHeight: CGFloat = 30
    private let grabDistance: CGFloat = 20

    private var geometry: CardFanHandGeometry {
        CardFanHandGeometry(spacing: spacing, maximumSpread: maximumSpread, radius: radius)
    }

    private var isPastLine: Bool {
        guard let grabOrigin else { return false }
        return -(grabOrigin.height + travel.height) >= playDistance
    }

    var body: some View {
        CardFanHandLayout(geometry: geometry) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let isLifted = item.id == liftedID

                card(item)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { cardWidth = $0 }
                    .rotationEffect(isLifted && !reduceMotion ? .zero : geometry.angle(of: index, count: items.count))
                    .scaleEffect(isLifted && isPastLine ? 1.08 : 1)
                    .offset(isLifted ? CGSize(width: travel.width, height: travel.height - liftHeight) : .zero)
                    .zIndex(isLifted ? Double(items.count) : Double(index))
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: .offset(y: liftHeight * 3).combined(with: .opacity), removal: .opacity))
                    .accessibilityElement(children: .combine)
                    .accessibilitySortPriority(Double(items.count - index))
                    .accessibilityValue(Text("\(index + 1) of \(items.count)"))
                    .accessibilityAction(named: Text(playActionName)) { onPlay(item) }
            }
        }
        .accessibilityElement(children: .contain)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .contentShape(.rect)
        .gesture(drag)
        .animation(reduceMotion ? nil : .spring(duration: 0.4, bounce: 0.2), value: items.map(\.id))
        .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.25), value: liftedID)
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: isPastLine)
        .sensoryFeedback(.selection, trigger: liftedID)
        .sensoryFeedback(.impact(weight: .medium), trigger: isPastLine) { _, isPast in isPast }
        .onChange(of: isTouching) { _, touching in
            guard !touching else { return }
            if playedID == nil {
                reset()
            } else {
                settlePlayedCard(ids: items.map(\.id))
            }
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, state, _ in state = true }
            .onChanged { value in
                // A gesture reports screen points, and the fan is mirrored in a right-to-left layout.
                let direction: CGFloat = layoutDirection == .rightToLeft ? -1 : 1

                if let grabOrigin {
                    travel = CGSize(width: (value.translation.width - grabOrigin.width) * direction, height: value.translation.height - grabOrigin.height)
                } else if liftedID != nil, -value.translation.height >= grabDistance {
                    grabOrigin = value.translation
                } else {
                    let x = (value.location.x - width / 2) * direction
                    let index = geometry.index(at: x, count: items.count, cardWidth: cardWidth)
                    liftedID = index.map { items[$0].id }
                }
            }
            .onEnded { _ in
                if isPastLine, let item = items.first(where: { $0.id == liftedID }) {
                    playedID = item.id
                    onPlay(item)
                } else {
                    reset()
                }
            }
    }

    private func settlePlayedCard(ids: [Item.ID]) {
        guard let playedID else { return }
        if ids.contains(playedID) {
            reset()
        } else {
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) {
                liftedID = nil
                grabOrigin = nil
                travel = .zero
            }
        }
        self.playedID = nil
    }

    private func reset() {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.2)) {
            liftedID = nil
            grabOrigin = nil
            travel = .zero
        }
    }
}

// MARK: - Demo

private enum CardFanHandDemoShape: CaseIterable {
    case circle, triangle, square, diamond, star

    var symbol: String {
        switch self {
        case .circle: "circle.fill"
        case .triangle: "triangle.fill"
        case .square: "square.fill"
        case .diamond: "diamond.fill"
        case .star: "star.fill"
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .circle: "circle"
        case .triangle: "triangle"
        case .square: "square"
        case .diamond: "diamond"
        case .star: "star"
        }
    }

    var color: Color {
        switch self {
        case .circle: .pink
        case .triangle: .orange
        case .square: .teal
        case .diamond: .indigo
        case .star: .purple
        }
    }
}

private struct CardFanHandDemoCard: Identifiable {
    let id: Int
    var number: Int { id * 4 % 9 + 1 }
    var shape: CardFanHandDemoShape { CardFanHandDemoShape.allCases[id * 3 % CardFanHandDemoShape.allCases.count] }
}

struct CardFanHandDemo: View {
    private let largestHand = 10

    @State private var hand = (0..<7).map(CardFanHandDemoCard.init)
    @State private var table: [CardFanHandDemoCard] = []
    @State private var nextID = 7
    @ScaledMetric(relativeTo: .title) private var scaledCardWidth = 74.0

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var cardWidth: CGFloat { min(scaledCardWidth, 84) }

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 4) {
                Text("Your turn")
                    .font(.title2.bold())
                Text("Drag a card up to the table to play it")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding(.top, 24)

            tableArea

            Button("Draw a card", systemImage: "plus.rectangle.on.rectangle", action: draw)
                .buttonStyle(.bordered)
                .disabled(hand.count >= largestHand)

            CardFanHand(items: hand, onPlay: play) { card in
                face(of: card)
            }
            .frame(height: cardWidth * 1.9, alignment: .top)
            .padding(.top, 36)
            .padding(.bottom, 16)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            var playsNext = true
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.6))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if playsNext, let card = hand.dropFirst(2).first {
                    play(card)
                } else {
                    draw()
                }
                playsNext.toggle()
            }
        }
    }

    private var tableArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28)
                .fill(LinearGradient(colors: [.teal.opacity(0.35), .green.opacity(0.25)], startPoint: .top, endPoint: .bottom))
                .overlay {
                    RoundedRectangle(cornerRadius: 28)
                        .strokeBorder(.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                }

            if table.isEmpty {
                Label("Table", systemImage: "square.stack")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }

            ForEach(table.suffix(4)) { card in
                face(of: card)
                    .rotationEffect(.degrees(Double(card.id * 37 % 21 - 10)))
                    .transition(reduceMotion ? .opacity : .scale(scale: 1.25).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Table")
        .accessibilityValue(table.last.map { Text("\($0.number) \(Text($0.shape.title))") } ?? Text("Empty"))
    }

    private func face(of card: CardFanHandDemoCard) -> some View {
        VStack {
            Text("\(card.number)")
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            Image(systemName: card.shape.symbol)
                .font(.system(size: cardWidth * 0.42))
                .foregroundStyle(card.shape.color.gradient)
            Spacer(minLength: 0)
            Image(systemName: card.shape.symbol)
                .font(.system(size: cardWidth * 0.16))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: cardWidth * 0.24, weight: .bold, design: .rounded))
        .foregroundStyle(card.shape.color)
        .padding(8)
        .frame(width: cardWidth, height: cardWidth * 1.42)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(.separator, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(card.number) \(Text(card.shape.title))"))
    }

    private func play(_ card: CardFanHandDemoCard) {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.25)) {
            hand.removeAll { $0.id == card.id }
            table.append(card)
        }
    }

    private func draw() {
        guard hand.count < largestHand else { return }
        withAnimation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.2)) {
            hand.append(CardFanHandDemoCard(id: nextID))
            nextID += 1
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
    CardFanHandDemo()
}
