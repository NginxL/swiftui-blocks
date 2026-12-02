// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A card that tracks an order along its stages, with the time left until it arrives.
///
/// The stages sit as nodes on a line that fills up to ``status``, and a vehicle rides over the
/// line to where the order is. Finished nodes show a checkmark and the current one pulses; once
/// the order reaches the last stage, that node is finished too. Above the line the card names the
/// current stage with its description, and the estimated arrival counts down in whole minutes,
/// rounded up. Changing the status animates the fill and the vehicle. With Reduce Motion nothing
/// pulses and the fill jumps. Right to left, the line fills from the right and the vehicle is
/// mirrored so it still faces forward. With large text the arrival moves above the title when
/// they do not fit side by side, and at accessibility sizes the line turns vertical, with each
/// stage beside its node. VoiceOver reads the card as one summary, like "Stage 3 of 4, On the
/// way, Arriving in 12 minutes".
struct DeliveryTrackerCard: View {
    /// The stages of the delivery, in order. Suits four or five, and needs at least one.
    let stages: [DeliveryTrackerCardStage]
    /// Where the order is: its stage in ``stages`` and how far it has gone toward the next one.
    let status: DeliveryTrackerCardStatus
    /// When the order should arrive, or `nil` to show no estimate. On the last stage the card
    /// says the order was delivered instead.
    var estimatedArrival: Date?
    /// The color of the fill, the finished nodes and the vehicle.
    var tint: Color = .green
    /// The SF Symbol of the vehicle, like `box.truck.fill`.
    ///
    /// Choose one that faces right in its usual form: the card turns it to face forward right to
    /// left.
    var vehicleSymbol: String = "box.truck.fill"

    @ScaledMetric(relativeTo: .footnote) private var scaledNodeSize: CGFloat = 22
    @ScaledMetric(relativeTo: .footnote) private var scaledVehicleSize: CGFloat = 32
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let lineWidth: CGFloat = 4
    private let headerSpacing: CGFloat = 12
    private let vehicleGap: CGFloat = 8
    private let cardBackground = Color(uiColor: .secondarySystemGroupedBackground)

    private var nodeSize: CGFloat {
        min(scaledNodeSize, 40)
    }

    private var vehicleSize: CGFloat {
        min(scaledVehicleSize, 48)
    }

    private var currentIndex: Int {
        DeliveryTrackerCardLogic.clampedStage(status, stageCount: stages.count)
    }

    private var fill: Double {
        DeliveryTrackerCardLogic.fillFraction(for: status, stageCount: stages.count)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let arrival = DeliveryTrackerCardLogic.arrival(at: estimatedArrival, now: .now, for: status, stageCount: stages.count)

            VStack(alignment: .leading, spacing: 22) {
                if stages.indices.contains(currentIndex) {
                    header(arrival)

                    if dynamicTypeSize.isAccessibilitySize {
                        verticalTrack
                    } else {
                        horizontalTrack
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(summary(arrival))
        }
        .padding(20)
        .background(cardBackground, in: .rect(cornerRadius: 24))
        .animation(reduceMotion ? nil : .smooth(duration: 0.8), value: status)
    }

    // MARK: - Header

    private func header(_ arrival: DeliveryTrackerCardArrival?) -> some View {
        let titles = stageTexts { Text($0.title).font(.title3.bold()) }

        return VStack(alignment: .leading, spacing: 3) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: headerSpacing) {
                    titles

                    if let arrival {
                        arrivalBadge(arrival)
                    }
                }

                VStack(alignment: .leading, spacing: headerSpacing) {
                    if let arrival {
                        arrivalBadge(arrival)
                    }

                    titles
                }
            }

            stageTexts { Text($0.detail).font(.subheadline).foregroundStyle(.secondary) }
        }
    }

    private func stageTexts(_ text: @escaping (DeliveryTrackerCardStage) -> some View) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(stages.indices, id: \.self) { index in
                text(stages[index])
                    .opacity(index == currentIndex ? 1 : 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: currentIndex)
    }

    private func arrivalBadge(_ arrival: DeliveryTrackerCardArrival) -> some View {
        Label {
            Text(arrival.title)
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
        } icon: {
            Image(systemName: arrival == .delivered ? "checkmark.circle.fill" : "clock.fill")
                .foregroundStyle(tint)
                .contentTransition(.symbolEffect(.replace))
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(tint.opacity(0.14), in: .capsule)
        .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
    }

    // MARK: - Track

    private var horizontalTrack: some View {
        let count = CGFloat(stages.count)
        let fill = fill

        return VStack(spacing: 8) {
            HStack(spacing: 0) {
                ForEach(stages.indices, id: \.self) { index in
                    node(at: index)
                        .frame(maxWidth: .infinity)
                }
            }
            .background {
                GeometryReader { proxy in
                    let column = proxy.size.width / count
                    let length = proxy.size.width - column

                    line(fill: fill, length: length, axis: .horizontal)
                        .frame(width: length, height: lineWidth)
                        .offset(x: column / 2, y: (proxy.size.height - lineWidth) / 2)
                }
            }
            .padding(.top, vehicleSize + 6)
            .overlay(alignment: .topLeading) {
                GeometryReader { proxy in
                    let column = proxy.size.width / count
                    let center = column / 2 + (proxy.size.width - column) * fill

                    vehicle
                        .offset(x: center - vehicleSize / 2)
                }
            }

            HStack(alignment: .top, spacing: 0) {
                ForEach(stages.indices, id: \.self) { index in
                    stageLabel(at: index, font: .caption)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 2)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var verticalTrack: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(stages.indices, id: \.self) { index in
                let isLast = index == stages.count - 1

                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 0) {
                        node(at: index)

                        if !isLast {
                            connector(at: index)
                        }
                    }
                    .frame(width: vehicleSize)

                    stageLabel(at: index, font: .body)
                        .padding(.bottom, isLast ? 0 : 24)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func connector(at index: Int) -> some View {
        let fill = DeliveryTrackerCardLogic.segmentFill(at: index, for: status, stageCount: stages.count)
        let carriesVehicle = index == min(currentIndex, stages.count - 2)
        let vehicleSize = vehicleSize
        let vehicleGap = vehicleGap

        return GeometryReader { proxy in
            line(fill: fill, length: proxy.size.height, axis: .vertical)
                .frame(width: lineWidth)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .top) {
                    if carriesVehicle {
                        vehicle
                            .offset(y: vehicleGap + (proxy.size.height - vehicleSize - 2 * vehicleGap) * fill)
                            .transition(.opacity)
                    }
                }
        }
        .frame(minHeight: vehicleSize * 2, maxHeight: .infinity)
    }

    private func line(fill: Double, length: CGFloat, axis: Axis) -> some View {
        ZStack(alignment: axis == .horizontal ? .leading : .top) {
            Capsule()
                .fill(.fill.tertiary)

            Capsule()
                .fill(tint)
                .frame(
                    width: axis == .horizontal ? length * fill : nil,
                    height: axis == .vertical ? length * fill : nil
                )
        }
    }

    private func stageLabel(at index: Int, font: Font) -> some View {
        let state = DeliveryTrackerCardLogic.nodeState(at: index, for: status, stageCount: stages.count)

        return Text(stages[index].title)
            .font(font)
            .fontWeight(index == currentIndex ? .semibold : .regular)
            .foregroundStyle(state == .upcoming ? .secondary : .primary)
            .animation(nil, value: currentIndex)
    }

    // MARK: - Node and vehicle

    private func node(at index: Int) -> some View {
        let state = DeliveryTrackerCardLogic.nodeState(at: index, for: status, stageCount: stages.count)

        return ZStack {
            switch state {
            case .done:
                Circle()
                    .fill(tint)
                Image(systemName: "checkmark")
                    .font(.system(size: nodeSize * 0.5, weight: .heavy))
                    .foregroundStyle(DeliveryTrackerCardContrastingForeground(background: tint))
            case .current:
                if !reduceMotion {
                    Circle()
                        .fill(tint.opacity(0.35))
                        .phaseAnimator([false, true]) { circle, isExpanded in
                            circle
                                .scaleEffect(isExpanded ? 1.9 : 1)
                                .opacity(isExpanded ? 0 : 1)
                        } animation: { isExpanded in
                            isExpanded ? .easeOut(duration: 1.2) : nil
                        }
                }
                Circle()
                    .fill(cardBackground)
                Circle()
                    .strokeBorder(tint, lineWidth: lineWidth)
                Circle()
                    .fill(tint)
                    .frame(width: nodeSize * 0.36)
            case .upcoming:
                Circle()
                    .fill(cardBackground)
                Circle()
                    .strokeBorder(.tertiary, lineWidth: lineWidth)
            }
        }
        .frame(width: nodeSize, height: nodeSize)
    }

    private var vehicle: some View {
        Image(systemName: vehicleSymbol)
            .font(.system(size: vehicleSize * 0.46, weight: .semibold))
            .environment(\.layoutDirection, .leftToRight)
            .flipsForRightToLeftLayoutDirection(true)
            .foregroundStyle(DeliveryTrackerCardContrastingForeground(background: tint))
            .frame(width: vehicleSize, height: vehicleSize)
            .background(tint, in: .circle)
            .shadow(color: tint.opacity(0.4), radius: 6, y: 3)
    }

    // MARK: - Accessibility

    private func summary(_ arrival: DeliveryTrackerCardArrival?) -> Text {
        guard stages.indices.contains(currentIndex) else { return Text(verbatim: "") }
        let stage = Text("Stage \(currentIndex + 1) of \(stages.count), \(Text(stages[currentIndex].title))")
        guard let arrival, arrival != .delivered else { return stage }
        return Text("\(stage), \(Text(arrival.spokenTitle))")
    }
}

/// A stage of the delivery a ``DeliveryTrackerCard`` tracks.
nonisolated struct DeliveryTrackerCardStage: Identifiable {
    /// The identity of the stage.
    let id: String
    /// The name under its node, and over the line while it is the current stage, like "On the way".
    let title: LocalizedStringResource
    /// The sentence under the title while it is the current stage, like "Your courier is nearby".
    let detail: LocalizedStringResource
}

/// Where an order stands: the stage it has reached and how far it has gone toward the next one.
nonisolated struct DeliveryTrackerCardStatus: Equatable {
    /// The index of the current stage. Out of range, it is taken as the first or the last stage.
    var stage: Int
    /// How far the order has gone from the current stage toward the next, from 0 to 1. It is
    /// ignored on the last stage.
    var progress: Double = 0
}

/// How a node of a ``DeliveryTrackerCard`` is drawn.
nonisolated enum DeliveryTrackerCardNodeState: Equatable {
    /// A stage the order has passed, or the last one once it is reached: a checkmark.
    case done
    /// The stage the order is in: a ring that pulses.
    case current
    /// A stage still to come: an empty ring.
    case upcoming
}

/// What the arrival of a ``DeliveryTrackerCard`` says.
nonisolated enum DeliveryTrackerCardArrival: Equatable {
    /// The order reached the last stage.
    case delivered
    /// The estimated arrival is now or has passed.
    case arrivingNow
    /// The whole minutes left, rounded up.
    case inMinutes(Int)

    /// The short text on the card, like "Arriving in 12 min".
    var title: LocalizedStringResource {
        switch self {
        case .delivered: "Delivered"
        case .arrivingNow: "Arriving now"
        case .inMinutes(let minutes): "Arriving in \(Self.duration(minutes, width: .abbreviated))"
        }
    }

    /// The text VoiceOver reads, like "Arriving in 12 minutes".
    var spokenTitle: LocalizedStringResource {
        switch self {
        case .delivered: "Delivered"
        case .arrivingNow: "Arriving now"
        case .inMinutes(let minutes): "Arriving in \(Self.duration(minutes, width: .wide))"
        }
    }

    private static func duration(_ minutes: Int, width: Duration.UnitsFormatStyle.UnitWidth) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: width))
    }
}

/// The rules of a ``DeliveryTrackerCard`` that do not need a view.
nonisolated enum DeliveryTrackerCardLogic {
    /// The stage of a status, kept inside the stages.
    static func clampedStage(_ status: DeliveryTrackerCardStatus, stageCount: Int) -> Int {
        min(max(status.stage, 0), max(stageCount - 1, 0))
    }

    /// Whether the order has reached the last stage.
    static func isDelivered(_ status: DeliveryTrackerCardStatus, stageCount: Int) -> Bool {
        status.stage >= stageCount - 1
    }

    /// How much of the line is filled, from 0 at the first node to 1 at the last.
    static func fillFraction(for status: DeliveryTrackerCardStatus, stageCount: Int) -> Double {
        guard stageCount > 1 else { return 1 }
        return min(position(of: status, stageCount: stageCount) / Double(stageCount - 1), 1)
    }

    /// How much of the segment after a node is filled, from 0 to 1.
    static func segmentFill(at index: Int, for status: DeliveryTrackerCardStatus, stageCount: Int) -> Double {
        min(max(position(of: status, stageCount: stageCount) - Double(index), 0), 1)
    }

    /// How the node of a stage is drawn.
    static func nodeState(at index: Int, for status: DeliveryTrackerCardStatus, stageCount: Int) -> DeliveryTrackerCardNodeState {
        let stage = clampedStage(status, stageCount: stageCount)
        if index < stage || isDelivered(status, stageCount: stageCount) && index == stage { return .done }
        return index == stage ? .current : .upcoming
    }

    /// What the arrival says at a moment, or `nil` when there is no estimate to show.
    static func arrival(at estimate: Date?, now: Date, for status: DeliveryTrackerCardStatus, stageCount: Int) -> DeliveryTrackerCardArrival? {
        if isDelivered(status, stageCount: stageCount) { return .delivered }
        guard let estimate else { return nil }
        let seconds = estimate.timeIntervalSince(now)
        return seconds <= 0 ? .arrivingNow : .inMinutes(Int((seconds / 60).rounded(.up)))
    }

    private static func position(of status: DeliveryTrackerCardStatus, stageCount: Int) -> Double {
        let stage = clampedStage(status, stageCount: stageCount)
        let progress = stage < stageCount - 1 ? min(max(status.progress, 0), 1) : 0
        return Double(stage) + progress
    }
}

/// White or black, whichever reads better on `background`. Black only on a light color, so the
/// system's own colors keep white.
nonisolated struct DeliveryTrackerCardContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct DeliveryTrackerCardDemo: View {
    private struct Item: Identifiable {
        let id: String
        let symbol: String
        let name: LocalizedStringResource
        let quantity: Int
        let price: Double
    }

    private let stages = [
        DeliveryTrackerCardStage(id: "confirmed", title: "Confirmed", detail: "The store has your order"),
        DeliveryTrackerCardStage(id: "preparing", title: "Preparing", detail: "Your groceries are being packed"),
        DeliveryTrackerCardStage(id: "on-the-way", title: "On the way", detail: "Your courier is heading to you"),
        DeliveryTrackerCardStage(id: "delivered", title: "Delivered", detail: "Left at your front door"),
    ]
    private let items = [
        Item(id: "carrots", symbol: "carrot.fill", name: "Carrots, 1 kg", quantity: 1, price: 2.49),
        Item(id: "spinach", symbol: "leaf.fill", name: "Baby spinach", quantity: 2, price: 3.20),
        Item(id: "coffee", symbol: "cup.and.saucer.fill", name: "Coffee beans", quantity: 1, price: 8.90),
        Item(id: "cake", symbol: "birthday.cake.fill", name: "Lemon cake", quantity: 1, price: 6.50),
    ]
    private let script: [DeliveryTrackerCardStatus] = [
        .init(stage: 1), .init(stage: 1, progress: 0.5), .init(stage: 2), .init(stage: 2, progress: 0.5),
        .init(stage: 3), .init(stage: 3), .init(stage: 3), .init(stage: 0), .init(stage: 0, progress: 0.5),
    ]
    private let tint = Color(red: 0.12, green: 0.62, blue: 0.42)

    @State private var status = DeliveryTrackerCardStatus(stage: 0, progress: 0.5)
    @State private var arrival = Date.now.addingTimeInterval(20 * 60)
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @ScaledMetric(relativeTo: .title3) private var iconWidth: CGFloat = 28
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var total: Double {
        items.reduce(0) { $0 + Double($1.quantity) * $1.price }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Order 4821")
                        .font(.largeTitle.bold())

                    Text("Groceries · \(items.count) items")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)

                DeliveryTrackerCard(stages: stages, status: status, estimatedArrival: arrival, tint: tint)

                VStack(spacing: 0) {
                    ForEach(items) { item in
                        itemRow(item)

                        if item.id != items.last?.id {
                            Divider()
                                .padding(.leading, iconWidth + 28)
                        }
                    }
                }
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))

                HStack {
                    Text("Total")
                        .font(.headline)

                    Spacer()

                    Text(total, format: .currency(code: "USD"))
                        .font(.headline)
                        .monospacedDigit()
                }
                .padding(.horizontal, 4)
                .accessibilityElement(children: .combine)

                Button {
                    advance()
                } label: {
                    Label("Advance the order", systemImage: "arrow.forward")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.bordered)
                .tint(tint)
            }
            .padding(20)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .background(Color(uiColor: .systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                show(script[step % script.count])
                step += 1
            }
        }
    }

    private func itemRow(_ item: Item) -> some View {
        HStack(spacing: 14) {
            Image(systemName: item.symbol)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: iconWidth)
                .accessibilityHidden(true)

            ViewThatFits(in: .horizontal) {
                HStack {
                    Text(item.name)

                    Spacer(minLength: 8)

                    itemAmount(item)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name)

                    itemAmount(item)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private func itemAmount(_ item: Item) -> some View {
        HStack {
            Text("×\(item.quantity)")
                .foregroundStyle(.secondary)

            Text(Double(item.quantity) * item.price, format: .currency(code: "USD"))
                .monospacedDigit()
        }
    }

    private func advance() {
        let position = Double(status.stage) + status.progress + 0.5
        show(position > Double(stages.count - 1) ? .init(stage: 0) : .init(stage: Int(position), progress: position.truncatingRemainder(dividingBy: 1)))
    }

    private func show(_ next: DeliveryTrackerCardStatus) {
        status = next
        let stagesLeft = Double(stages.count - 1 - next.stage) - next.progress
        arrival = .now.addingTimeInterval(stagesLeft * 8 * 60)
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
    DeliveryTrackerCardDemo()
}
