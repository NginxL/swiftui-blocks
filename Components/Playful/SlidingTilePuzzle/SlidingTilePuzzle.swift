// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A sliding puzzle of numbered tiles and one gap, with its moves, its clock and the controls to
/// shuffle it or change its size.
///
/// A tap on a tile in the row or the column of the gap slides it, and every tile between, into
/// the gap. The clock starts with the first move and stops when the board is solved, which
/// sets off a wave across the tiles and a tap of the phone. The board keeps its left-to-right
/// order in a right-to-left layout, because the numbers have to read in order. With Reduce
/// Motion the tiles slide without the spring and there is no wave. VoiceOver reads each tile
/// as a button with its number and its row and column, and offers "Slide into the gap" as an
/// action only on the tiles that can move.
struct SlidingTilePuzzle: View {
    /// The tiles, the moves made and the clock. Assign a new board to start again.
    @Binding var board: SlidingTilePuzzleBoard
    /// The color of the tiles and of the Shuffle button. Their text takes white or black from it.
    var tint: Color = .indigo
    /// The sizes the picker offers, as tiles per side, each two or more.
    var sizes: [Int] = [3, 4]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var celebrations = 0

    private let spacing: CGFloat = 6

    var body: some View {
        let stacks = dynamicTypeSize.isAccessibilitySize
        let rows = stacks ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))

        VStack(alignment: .leading, spacing: 20) {
            rows {
                stat("Moves") {
                    Text(board.moves, format: .number)
                        .contentTransition(.numericText(value: Double(board.moves)))
                }

                if !stacks { Spacer(minLength: 0) }

                if isFinished {
                    Label {
                        Text("Solved")
                    } icon: {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(tint)
                    }
                    .font(.headline)
                        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                }

                if !stacks { Spacer(minLength: 0) }

                stat("Time") { clock }
            }

            tiles

            rows {
                Picker("Size", selection: sizeSelection) {
                    ForEach(sizes, id: \.self) { size in
                        Text("\(size) × \(size)").tag(size)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 200)

                if !stacks { Spacer(minLength: 0) }

                Button {
                    withAnimation(slide) { board = .shuffled(size: board.size) }
                } label: {
                    Label("Shuffle", systemImage: "shuffle")
                        .foregroundStyle(SlidingTilePuzzleContrastingForeground(background: tint))
                }
                .buttonStyle(.borderedProminent)
                .tint(tint)
            }
        }
        .animation(reduceMotion ? nil : .smooth, value: isFinished)
        .sensoryFeedback(.success, trigger: isFinished) { old, new in !old && new }
        .onChange(of: isFinished) { _, finished in
            guard finished else { return }
            if !reduceMotion { celebrations += 1 }
            AccessibilityNotification.Announcement(String(localized: "Solved")).post()
        }
    }

    /// Solved by moving, not a board that was handed over already in order.
    private var isFinished: Bool { board.isSolved && board.moves > 0 }

    private var slide: Animation {
        reduceMotion ? .easeInOut(duration: 0.15) : .spring(duration: 0.3, bounce: 0.2)
    }

    private var sizeSelection: Binding<Int> {
        Binding {
            board.size
        } set: { size in
            board = .shuffled(size: size)
        }
    }

    private var tiles: some View {
        GeometryReader { proxy in
            let size = board.size
            let side = min(proxy.size.width, proxy.size.height)
            let cell = (side - spacing * CGFloat(size + 1)) / CGFloat(size)

            ZStack(alignment: .topLeading) {
                ForEach(1..<(size * size), id: \.self) { tile in
                    if let position = board.position(of: tile) {
                        tileButton(tile, at: position, cell: cell)
                            .frame(width: cell, height: cell)
                            .position(center(of: position, cell: cell))
                    }
                }

                if let gap = board.position(of: 0) {
                    Color.clear
                        .frame(width: cell, height: cell)
                        .position(center(of: gap, cell: cell))
                        .accessibilityElement()
                        .accessibilityLabel(Text("Empty space"))
                        .accessibilityValue(Text("Row \(gap.row + 1), column \(gap.column + 1)"))
                        .accessibilitySortPriority(priority(of: gap))
                }
            }
            .frame(width: side, height: side)
            .animation(slide, value: board.tiles)
        }
        .aspectRatio(1, contentMode: .fit)
        .background(.fill.tertiary, in: .rect(cornerRadius: 18))
        .environment(\.layoutDirection, .leftToRight)
        .id(board.size)
        .accessibilityElement(children: .contain)
    }

    private func tileButton(_ tile: Int, at position: SlidingTilePuzzleBoard.Position, cell: CGFloat) -> some View {
        let canMove = board.direction(of: tile) != nil
        let delay = 0.01 + Double(position.row + position.column) * 0.05

        return Button {
            move(tile)
        } label: {
            RoundedRectangle(cornerRadius: cell * 0.2)
                .fill(tint.gradient)
                .overlay {
                    Text(tile, format: .number)
                        .font(.largeTitle.bold())
                        .fontDesign(.rounded)
                        .monospacedDigit()
                        .minimumScaleFactor(0.3)
                        .lineLimit(1)
                        .padding(4)
                        .foregroundStyle(SlidingTilePuzzleContrastingForeground(background: tint))
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .keyframeAnimator(initialValue: 1.0, trigger: celebrations) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(1, duration: delay)
                SpringKeyframe(1.14, duration: 0.18, spring: .snappy)
                SpringKeyframe(1, duration: 0.35, spring: .bouncy)
            }
        }
        .accessibilityLabel(Text("Tile \(tile)"))
        .accessibilityValue(Text("Row \(position.row + 1), column \(position.column + 1)"))
        .accessibilitySortPriority(priority(of: position))
        .accessibilityActions {
            if canMove {
                Button { move(tile) } label: { Text("Slide into the gap") }
            }
        }
    }

    private func move(_ tile: Int) {
        _ = board.move(tile)
    }

    private func center(of position: SlidingTilePuzzleBoard.Position, cell: CGFloat) -> CGPoint {
        CGPoint(
            x: spacing + cell / 2 + CGFloat(position.column) * (cell + spacing),
            y: spacing + cell / 2 + CGFloat(position.row) * (cell + spacing)
        )
    }

    private func priority(of position: SlidingTilePuzzleBoard.Position) -> Double {
        Double(board.tiles.count - (position.row * board.size + position.column))
    }

    @ViewBuilder
    private var clock: some View {
        if let start = board.startDate {
            if let end = board.solvedDate {
                Text(Duration.seconds(end.timeIntervalSince(start)).formatted(.time(pattern: .minuteSecond)))
            } else {
                Text(start, style: .timer)
            }
        } else {
            Text(Duration.zero.formatted(.time(pattern: .minuteSecond)))
        }
    }

    private func stat(_ title: LocalizedStringKey, @ViewBuilder value: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            value()
                .font(.title2.bold().monospacedDigit())
        }
        .accessibilityElement(children: .combine)
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct SlidingTilePuzzleContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

/// The tiles of a sliding puzzle and its rules, without any view.
///
/// The tiles are listed row by row from the top-left corner, with `0` for the gap. A board is
/// solved when the numbers run in order and the gap is last, and once solved it ignores moves
/// until a new board takes its place.
nonisolated struct SlidingTilePuzzleBoard: Equatable, Sendable {
    /// A cell of the board, counted from 0 at the top-left corner.
    struct Position: Equatable, Sendable {
        /// The row, from the top.
        let row: Int
        /// The column, from the left.
        let column: Int
    }

    /// The way a tile slides into the gap, as seen on screen.
    enum Direction: Sendable {
        case up, down, left, right
    }

    /// The tiles per side.
    let size: Int
    /// The tiles row by row, with `0` for the gap.
    private(set) var tiles: [Int]
    /// How many tiles have slid, so sliding a line of three counts three moves.
    private(set) var moves = 0
    /// When the first move was made, or `nil` before it.
    private(set) var startDate: Date?
    /// When the move that solved the board was made, or `nil` while it is not solved.
    private(set) var solvedDate: Date?

    /// Creates a solved board with `size` tiles per side.
    ///
    /// - Important: `size` must be two or more.
    init(size: Int) {
        precondition(size >= 2, "A board has two or more tiles per side.")
        self.size = size
        tiles = Array(1..<(size * size)) + [0]
    }

    /// Creates a board with these tiles, row by row, with `0` for the gap.
    ///
    /// - Important: `tiles` must hold every number from 0 to `size * size - 1` once.
    init(size: Int, tiles: [Int]) {
        precondition(tiles.sorted() == Array(0..<(size * size)), "Every tile from 0 to size * size - 1, once.")
        self.size = size
        self.tiles = tiles
    }

    /// A board in a random order that can be solved and is not solved yet.
    ///
    /// - Important: `size` must be two or more.
    static func shuffled<Generator: RandomNumberGenerator>(size: Int, using generator: inout Generator) -> Self {
        var board = Self(size: size)
        while board.isSolved {
            board.tiles.shuffle(using: &generator)
            if !board.isSolvable {
                let numbered = board.tiles.indices.filter { board.tiles[$0] != 0 }
                board.tiles.swapAt(numbered[0], numbered[1])
            }
        }
        return board
    }

    /// A board in a random order that can be solved and is not solved yet.
    ///
    /// - Important: `size` must be two or more.
    static func shuffled(size: Int) -> Self {
        var generator = SystemRandomNumberGenerator()
        return shuffled(size: size, using: &generator)
    }

    /// Whether the numbers run in order with the gap last.
    var isSolved: Bool {
        tiles == Array(1..<(size * size)) + [0]
    }

    /// Whether moves can put the tiles in order.
    ///
    /// Each move keeps the parity of the inversions, the pairs of numbers out of order, together
    /// with the row of the gap when the side is even. The solved board has none, with the gap
    /// in the bottom row.
    var isSolvable: Bool {
        let numbers = tiles.filter { $0 != 0 }
        var inversions = 0
        for (index, number) in numbers.enumerated() {
            inversions += numbers[(index + 1)...].filter { $0 < number }.count
        }
        guard size.isMultiple(of: 2), let gap = tiles.firstIndex(of: 0) else {
            return inversions.isMultiple(of: 2)
        }
        let rowFromBottom = size - gap / size
        return !(inversions + rowFromBottom).isMultiple(of: 2)
    }

    /// The cell of a tile, or of the gap for `0`, or `nil` when the board has no such tile.
    func position(of tile: Int) -> Position? {
        tiles.firstIndex(of: tile).map { Position(row: $0 / size, column: $0 % size) }
    }

    /// The way a tile would slide, or `nil` when it is the gap, is off the row and the column of
    /// the gap, or the board is solved.
    func direction(of tile: Int) -> Direction? {
        guard tile != 0, !isSolved, let gap = position(of: 0), let cell = position(of: tile) else { return nil }
        if cell.row == gap.row {
            return cell.column < gap.column ? .right : .left
        }
        if cell.column == gap.column {
            return cell.row < gap.row ? .down : .up
        }
        return nil
    }

    /// Slides a tile, and every tile between it and the gap, one cell toward the gap.
    ///
    /// - Parameters:
    ///   - tile: The number on the tile.
    ///   - date: When the move is made, which starts or stops the clock.
    /// - Returns: How many tiles slid: 0 when the tile cannot move.
    @discardableResult
    mutating func move(_ tile: Int, at date: Date = .now) -> Int {
        guard direction(of: tile) != nil,
              var gap = tiles.firstIndex(of: 0),
              let target = tiles.firstIndex(of: tile)
        else { return 0 }

        let step = gap / size == target / size ? (target > gap ? 1 : -1) : (target > gap ? size : -size)
        var slid = 0
        while gap != target {
            tiles.swapAt(gap, gap + step)
            gap += step
            slid += 1
        }

        moves += slid
        if startDate == nil { startDate = date }
        if isSolved { solvedDate = date }
        return slid
    }
}

// MARK: - Demo

struct SlidingTilePuzzleDemo: View {
    private static let scrambled = SlidingTilePuzzleBoard(size: 4, tiles: [2, 3, 7, 4, 1, 6, 11, 8, 5, 10, 0, 12, 9, 13, 14, 15])
    private static let solution = [7, 2, 9, 15]

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var board = scrambled
    @State private var step = 0

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content
                    .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(board.isSolved ? 2.4 : 0.6))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if board.isSolved {
                    board = Self.scrambled
                    step = 0
                } else if step < Self.solution.count {
                    board.move(Self.solution[step])
                    step += 1
                }
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Fifteen")
                    .font(.largeTitle.bold())

                Text("Slide the tiles back into order. Tap a tile in line with the gap to move the whole row or column.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            SlidingTilePuzzle(board: $board)
        }
        .padding(20)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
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
    SlidingTilePuzzleDemo()
}
