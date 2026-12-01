// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A cinema seat map where people pick their seats, with a legend and a bar with the total.
///
/// A curved line marks the screen above rows of seats, split by aisles, with the row letter at
/// both ends of each row. Tapping an available seat selects it with a small bounce, and tapping
/// it again deselects it. Taken seats are crossed out and cannot be chosen, and once
/// ``maximum`` seats are selected the other free seats dim until one is deselected. The legend
/// explains the colors and the prices, and a bar at the bottom lists the chosen seats, like
/// "C4, C5", with their total and a Continue button.
///
/// Every seat answers in 44 by 44 points, so seven seats and two aisles fit the width of an
/// iPhone. A wider hall, or larger text, scrolls sideways, and many rows scroll vertically.
/// The map stays left to right in a right-to-left layout, because seat 1 is on the same side of
/// the room in any language, while the legend and the bar mirror. VoiceOver reads each seat as
/// its row, number and kind, with the state as its value, and selects it on a double tap. With
/// Reduce Motion the seats do not bounce.
struct SeatSelectionMap: View {
    /// The rows, aisles, premium rows and taken seats of the room.
    let hall: SeatSelectionMapHall
    /// The ids of the selected seats, like `["C4", "C5"]`. The map writes it as seats are tapped.
    @Binding var selection: Set<String>
    /// The price of a standard seat.
    let standardPrice: Decimal
    /// The price of a seat in a premium row.
    let premiumPrice: Decimal
    /// The ISO 4217 code of the currency the prices are in, like `"USD"`.
    var currencyCode: String = "USD"
    /// The most seats that can be selected at once. At 0 or less, none can.
    var maximum: Int = 6
    /// The color of a selected seat and of the Continue button. Free standard seats take a light
    /// shade of it, and the text on it takes white or black from it.
    var tint: Color = .indigo
    /// The color of the seats in a premium row.
    var premiumColor: Color = .orange
    /// Called with the chosen seats, in row then number order, when Continue is tapped.
    var onContinue: ([SeatSelectionMapSeat]) -> Void = { _ in }

    @ScaledMetric(relativeTo: .caption) private var letterWidth = 16.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let cellSize: CGFloat = 44
    private let aisleWidth: CGFloat = 12
    private let seatWidth: CGFloat = 36
    private let seatHeight: CGFloat = 33
    private let screenCurveHeight: CGFloat = 16
    private let margin: CGFloat = 16

    private var chosen: [SeatSelectionMapSeat] {
        SeatSelectionMapLogic.chosenSeats(selection, in: hall)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                ViewThatFits(in: .horizontal) {
                    map
                    ScrollView(.horizontal) { map }
                }
                legend
            }
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center, for: .alignment)
        .safeAreaInset(edge: .bottom, spacing: 0) { bar }
        .sensoryFeedback(.selection, trigger: selection)
    }

    // MARK: - Map

    private var map: some View {
        VStack(spacing: 0) {
            screenLabel

            ForEach(hall.rows, id: \.self) { row in
                HStack(spacing: 0) {
                    rowLetter(row)

                    ForEach(Array(SeatSelectionMapLogic.blocks(ofRow: row, in: hall).enumerated()), id: \.offset) { index, block in
                        if index > 0 {
                            Color.clear.frame(width: aisleWidth)
                        }

                        ForEach(block) { seat in
                            seatButton(seat)
                        }
                    }

                    rowLetter(row)
                }
            }
        }
        .overlay(alignment: .top) { screenCurve }
        .padding(.horizontal, 4)
        .environment(\.layoutDirection, .leftToRight)
    }

    private var screenCurve: some View {
        SeatSelectionMapScreenShape()
            .stroke(tint.gradient, style: StrokeStyle(lineWidth: 4, lineCap: .round))
            .shadow(color: tint.opacity(0.5), radius: 8, y: 6)
            .frame(height: screenCurveHeight)
            .padding(.horizontal, letterWidth)
            .accessibilityHidden(true)
    }

    private var screenLabel: some View {
        Text("Screen")
            .font(.caption2.weight(.semibold))
            .textCase(.uppercase)
            .kerning(3)
            .foregroundStyle(.secondary)
            .padding(.top, screenCurveHeight + 6)
            .padding(.bottom, 17)
            .accessibilityLabel("Screen")
    }

    private func rowLetter(_ row: String) -> some View {
        Text(row)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: letterWidth)
            .accessibilityHidden(true)
    }

    private func seatButton(_ seat: SeatSelectionMapSeat) -> some View {
        let state = SeatSelectionMapLogic.state(of: seat, in: selection)
        let canToggle = SeatSelectionMapLogic.canToggle(seat, in: selection, hall: hall, maximum: maximum)
        let bounces = !reduceMotion

        return Button {
            selection = SeatSelectionMapLogic.toggling(seat, in: selection, hall: hall, maximum: maximum)
        } label: {
            seatShape(kind: seat.kind, state: state) {
                if state == .taken {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.bold))
                } else {
                    Text(seat.number, format: .number)
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
            }
            .keyframeAnimator(initialValue: 1.0, trigger: state == .selected) { content, scale in
                content.scaleEffect(bounces ? scale : 1)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(0.85, duration: 0.08)
                    SpringKeyframe(1.15, duration: 0.14, spring: .bouncy)
                    SpringKeyframe(1, duration: 0.24, spring: .bouncy)
                }
            }
            .frame(width: cellSize, height: cellSize)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!canToggle)
        .opacity(state == .available && !canToggle ? 0.4 : 1)
        .accessibilityLabel(Text(seat.accessibilityLabel))
        .accessibilityValue(Text(state.title))
    }

    private func seatShape(kind: SeatSelectionMapKind, state: SeatSelectionMapState, @ViewBuilder label: () -> some View) -> some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 11, bottomLeadingRadius: 5, bottomTrailingRadius: 5, topTrailingRadius: 11)
        let color = kind == .premium ? premiumColor : tint

        return label()
            .frame(width: seatWidth, height: seatHeight)
            .foregroundStyle(foreground(for: state))
            .background {
                switch state {
                case .available: shape.fill(color.opacity(0.16)).overlay { shape.strokeBorder(color.opacity(0.7), lineWidth: 1.5) }
                case .selected: shape.fill(tint.gradient)
                case .taken: shape.fill(.fill.secondary)
                }
            }
    }

    private func foreground(for state: SeatSelectionMapState) -> AnyShapeStyle {
        switch state {
        case .available: AnyShapeStyle(.primary)
        case .selected: AnyShapeStyle(SeatSelectionMapContrastingForeground(background: tint))
        case .taken: AnyShapeStyle(.tertiary)
        }
    }

    // MARK: - Legend and bar

    private var legend: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: margin))

        return layout {
            legendItem("Standard", price: standardPrice, kind: .standard, state: .available)
            if !hall.premiumRows.isEmpty {
                legendItem("Premium", price: premiumPrice, kind: .premium, state: .available)
            }
            legendItem("Selected", kind: .standard, state: .selected)
            legendItem("Taken", kind: .standard, state: .taken)
        }
        .font(.caption)
        .padding(.horizontal, margin)
    }

    private func legendItem(_ title: LocalizedStringResource, price: Decimal? = nil, kind: SeatSelectionMapKind, state: SeatSelectionMapState) -> some View {
        HStack(alignment: .top, spacing: 6) {
            seatShape(kind: kind, state: state) { Color.clear }
                .scaleEffect(0.5)
                .frame(width: seatWidth / 2, height: seatHeight / 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)

                if let price {
                    Text(price, format: .currency(code: currencyCode))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var bar: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        let total = SeatSelectionMapLogic.total(of: chosen, standardPrice: standardPrice, premiumPrice: premiumPrice)

        return layout {
            VStack(alignment: .leading, spacing: 2) {
                if chosen.isEmpty {
                    Text("Choose your seats")
                        .font(.headline)
                } else {
                    Text(SeatSelectionMapLogic.summary(of: chosen))
                        .font(.headline)
                        .accessibilityLabel(Text("Seats \(SeatSelectionMapLogic.summary(of: chosen))"))
                }

                Text(total, format: .currency(code: currencyCode))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .animation(reduceMotion ? nil : .snappy, value: total)
                    .accessibilityLabel(Text("Total \(total, format: .currency(code: currencyCode))"))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                onContinue(chosen)
            } label: {
                Text("Continue")
                    .font(.headline)
                    .foregroundStyle(chosen.isEmpty ? AnyShapeStyle(.secondary) : AnyShapeStyle(SeatSelectionMapContrastingForeground(background: tint)))
                    .padding(.horizontal, 24)
                    .frame(minHeight: cellSize)
                    .background(chosen.isEmpty ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(tint.gradient), in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .disabled(chosen.isEmpty)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }
}

/// The room a ``SeatSelectionMap`` draws: its rows and aisles, and which seats are premium or taken.
nonisolated struct SeatSelectionMapHall: Equatable {
    /// The letters of the rows, from the screen back, like `["A", "B", "C"]`.
    let rows: [String]
    /// The number of seats in each block of a row, from left to right, with an aisle between two
    /// blocks. `[2, 3, 2]` is a row of seven seats with two aisles. Seats are numbered from 1 on
    /// the left, across the aisles.
    let blocks: [Int]
    /// The letters of the rows whose seats are premium.
    var premiumRows: Set<String> = []
    /// The ids of the seats already taken, like `["C4"]`.
    var takenSeats: Set<String> = []
}

/// One seat of a ``SeatSelectionMapHall``.
nonisolated struct SeatSelectionMapSeat: Identifiable, Hashable {
    /// The letter of its row.
    let row: String
    /// Its number in the row, from 1 on the left.
    let number: Int
    /// Whether it is a standard or a premium seat.
    let kind: SeatSelectionMapKind
    /// Whether someone already has it.
    let isTaken: Bool

    /// The short name of the seat, its row and number, like "C4".
    var id: String { "\(row)\(number)" }

    /// What VoiceOver reads for the seat, like "Row C, seat 4, Premium".
    var accessibilityLabel: LocalizedStringResource {
        "Row \(row), seat \(number), \(kind.title)"
    }
}

/// The kind of a seat, which sets its color and its price.
nonisolated enum SeatSelectionMapKind: Hashable {
    case standard
    case premium

    /// The name of the kind, in the language of the app.
    var title: LocalizedStringResource {
        switch self {
        case .standard: "Standard"
        case .premium: "Premium"
        }
    }
}

/// Whether a seat can be chosen, is chosen or belongs to someone else.
nonisolated enum SeatSelectionMapState: Hashable {
    case available
    case selected
    case taken

    /// The name of the state, in the language of the app.
    var title: LocalizedStringResource {
        switch self {
        case .available: "Available"
        case .selected: "Selected"
        case .taken: "Taken"
        }
    }
}

/// The rules of a ``SeatSelectionMap`` that do not need a view.
nonisolated enum SeatSelectionMapLogic {
    /// The seats of one row, grouped in its blocks, numbered from 1 on the left across the aisles.
    static func blocks(ofRow row: String, in hall: SeatSelectionMapHall) -> [[SeatSelectionMapSeat]] {
        let kind: SeatSelectionMapKind = hall.premiumRows.contains(row) ? .premium : .standard
        var number = 0

        return hall.blocks.map { count in
            (0..<max(count, 0)).map { _ in
                number += 1
                return SeatSelectionMapSeat(row: row, number: number, kind: kind, isTaken: hall.takenSeats.contains("\(row)\(number)"))
            }
        }
    }

    /// Every seat of the hall, in row then number order.
    static func seats(in hall: SeatSelectionMapHall) -> [SeatSelectionMapSeat] {
        hall.rows.flatMap { blocks(ofRow: $0, in: hall).joined() }
    }

    /// The state of a seat for a selection.
    static func state(of seat: SeatSelectionMapSeat, in selection: Set<String>) -> SeatSelectionMapState {
        if seat.isTaken { return .taken }
        return selection.contains(seat.id) ? .selected : .available
    }

    /// Whether tapping a seat changes the selection: a selected seat can always be deselected, and
    /// a free one selected while fewer than `maximum` are chosen. Selected ids that
    /// ``chosenSeats(_:in:)`` leaves out, a seat taken since or one not in `hall`, do not count.
    static func canToggle(_ seat: SeatSelectionMapSeat, in selection: Set<String>, hall: SeatSelectionMapHall, maximum: Int) -> Bool {
        if seat.isTaken { return false }
        return selection.contains(seat.id) || chosenSeats(selection, in: hall).count < maximum
    }

    /// The selection after tapping a seat, unchanged when ``canToggle(_:in:hall:maximum:)`` is false.
    static func toggling(_ seat: SeatSelectionMapSeat, in selection: Set<String>, hall: SeatSelectionMapHall, maximum: Int) -> Set<String> {
        guard canToggle(seat, in: selection, hall: hall, maximum: maximum) else { return selection }
        var result = selection
        if result.remove(seat.id) == nil {
            result.insert(seat.id)
        }
        return result
    }

    /// The free seats of the hall whose ids are selected, in row then number order. A seat taken
    /// after it was selected is left out, so it is neither listed nor charged.
    static func chosenSeats(_ selection: Set<String>, in hall: SeatSelectionMapHall) -> [SeatSelectionMapSeat] {
        seats(in: hall).filter { !$0.isTaken && selection.contains($0.id) }
    }

    /// The price of the seats together.
    static func total(of seats: [SeatSelectionMapSeat], standardPrice: Decimal, premiumPrice: Decimal) -> Decimal {
        seats.reduce(0) { $0 + ($1.kind == .premium ? premiumPrice : standardPrice) }
    }

    /// The short names of the seats, like "C4, C5".
    static func summary(of seats: [SeatSelectionMapSeat]) -> String {
        seats.map(\.id).joined(separator: ", ")
    }
}

/// The curved line that marks the screen, bowing away from the seats.
nonisolated struct SeatSelectionMapScreenShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.minY - rect.height))
        return path
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct SeatSelectionMapContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct SeatSelectionMapDemo: View {
    private let hall = SeatSelectionMapHall(
        rows: ["A", "B", "C", "D", "E", "F", "G", "H"],
        blocks: [2, 3, 2],
        premiumRows: ["F", "G"],
        takenSeats: ["A1", "A2", "B4", "C6", "C7", "D3", "E1", "E2", "E5", "F4", "G6", "H3", "H4", "H5"]
    )
    private let script: [(seat: String, delay: Duration)] = [("E4", .seconds(1)), ("E3", .seconds(1)), ("E4", .seconds(2.5)), ("E3", .seconds(1))]

    @State private var selection: Set<String> = []
    @State private var reserved: [SeatSelectionMapSeat] = []
    @State private var isShowingReservation = false
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true

    var body: some View {
        NavigationStack {
            SeatSelectionMap(hall: hall, selection: $selection, standardPrice: 12, premiumPrice: 18, maximum: 4) { seats in
                reserved = seats
                isShowingReservation = true
            }
            .navigationTitle("Night Train")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text("Night Train")
                            .font(.headline)
                        Text("Today, 7:30 PM · Hall 3")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .alert("Seats held", isPresented: $isShowingReservation) {
                Button("OK") { selection = [] }
            } message: {
                Text("We are holding \(SeatSelectionMapLogic.summary(of: reserved)) for you for 10 minutes.")
            }
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            var step = 0
            while isAutoPlaying {
                let next = script[step % script.count]
                try? await Task.sleep(for: next.delay)
                guard !Task.isCancelled, isAutoPlaying else { return }
                if let seat = SeatSelectionMapLogic.seats(in: hall).first(where: { $0.id == next.seat }) {
                    selection = SeatSelectionMapLogic.toggling(seat, in: selection, hall: hall, maximum: 4)
                }
                step += 1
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
    SeatSelectionMapDemo()
}
