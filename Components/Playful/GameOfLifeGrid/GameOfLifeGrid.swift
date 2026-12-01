// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// Conway's Game of Life on a grid of cells that live, die and are born each generation.
///
/// The generation and the population sit above the grid, and below it buttons to play or
/// pause, take one step, fill the grid at random, clear it and place a classic pattern at its
/// center, with a speed slider. Tapping a cell or dragging across cells brings them to life,
/// or kills them when the first one touched was alive. Newborn cells fade in and dying ones
/// fade out; with Reduce Motion they switch at once. The grid wraps around at its edges and
/// stays left to right in a right-to-left layout. VoiceOver reads the grid as a summary of the
/// generation and the population, not cell by cell.
struct GameOfLifeGrid: View {
    @Binding private var board: GameOfLifeGridBoard
    @Binding private var isPlaying: Bool
    private let tint: Color

    @State private var generationsPerSecond: Double
    @State private var gridWidth: CGFloat = 0
    @State private var paintsAlive: Bool?
    @State private var lastPainted: GameOfLifeGridCell?
    @State private var fadeFrom: [Bool] = []
    @State private var fadeTo: [Bool] = []
    @State private var fadeStart = Date.distantPast
    @State private var isFading = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let speedRange = 1.0...30.0
    private let spacing: CGFloat = 16
    private let longestFade = 0.3

    /// Creates a grid that plays a board.
    ///
    /// - Parameters:
    ///   - board: The cells and the generation. The grid writes it as it plays, steps, clears,
    ///     fills at random, places a pattern or is drawn on.
    ///   - isPlaying: Whether it advances a generation by itself at the chosen speed. It turns
    ///     false when every cell has died, and taking one step or clearing pauses it.
    ///   - generationsPerSecond: The starting speed, clamped to 1…30. The person changes it with
    ///     the slider.
    ///   - tint: The color of the living cells and of the controls.
    init(
        board: Binding<GameOfLifeGridBoard>,
        isPlaying: Binding<Bool>,
        generationsPerSecond: Double = 8,
        tint: Color = .green
    ) {
        _board = board
        _isPlaying = isPlaying
        _generationsPerSecond = State(initialValue: min(max(generationsPerSecond, Self.speedRange.lowerBound), Self.speedRange.upperBound))
        self.tint = tint
    }

    var body: some View {
        VStack(spacing: spacing) {
            counters
            grid
            controls
        }
        .onChange(of: board, initial: true) { old, new in
            fadeFrom = old.cells
            fadeTo = new.cells
            guard !reduceMotion, old != new else { return }
            fadeStart = .now
            isFading = true
        }
        .task(id: fadeStart) {
            try? await Task.sleep(for: .seconds(fadeDuration))
            guard !Task.isCancelled else { return }
            isFading = false
        }
        .task(id: isPlaying) {
            while isPlaying {
                try? await Task.sleep(for: .seconds(1 / generationsPerSecond))
                guard !Task.isCancelled, isPlaying else { return }
                board.step()
                if board.isEmpty { isPlaying = false }
            }
        }
    }

    private var fadeDuration: Double {
        min(longestFade, 1 / generationsPerSecond)
    }

    // MARK: - Grid

    private var grid: some View {
        let columns = board.columns
        let rows = board.rows
        let cells = board.cells
        let isPending = fadeTo.count == cells.count && fadeTo != cells
        let from = isPending ? fadeTo : fadeFrom
        let animates = !reduceMotion && (isPending || isFading) && from.count == cells.count
        let previous = animates ? from : cells
        let start = fadeStart
        let duration = fadeDuration
        let tint = tint

        return TimelineView(.animation(paused: !animates)) { timeline in
            let elapsed = isPending ? 0 : timeline.date.timeIntervalSince(start) / duration
            let progress = animates ? min(max(elapsed, 0), 1) : 1

            Canvas { context, size in
                let side = size.width / CGFloat(columns)
                let inset = max(side * 0.08, 0.5)
                let radius = side * 0.25
                var empty = Path()
                var steady = Path()
                var appearing = Path()
                var disappearing = Path()

                for index in cells.indices {
                    let rect = CGRect(x: CGFloat(index % columns) * side, y: CGFloat(index / columns) * side, width: side, height: side)
                        .insetBy(dx: inset, dy: inset)
                    switch (previous[index], cells[index]) {
                    case (true, true): steady.addRoundedRect(in: rect, cornerSize: CGSize(width: radius, height: radius))
                    case (false, true): appearing.addRoundedRect(in: rect, cornerSize: CGSize(width: radius, height: radius))
                    case (true, false): disappearing.addRoundedRect(in: rect, cornerSize: CGSize(width: radius, height: radius))
                    case (false, false): empty.addRoundedRect(in: rect, cornerSize: CGSize(width: radius, height: radius))
                    }
                }

                empty.addPath(appearing)
                empty.addPath(disappearing)
                context.fill(empty, with: .color(.primary.opacity(0.07)))
                context.fill(steady, with: .color(tint))
                context.fill(appearing, with: .color(tint.opacity(progress)))
                context.fill(disappearing, with: .color(tint.opacity(1 - progress)))
            }
        }
        .aspectRatio(CGFloat(columns) / CGFloat(rows), contentMode: .fit)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gridWidth = $0 }
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in paint(at: value.location) }
                .onEnded { _ in
                    paintsAlive = nil
                    lastPainted = nil
                }
        )
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement()
        .accessibilityLabel(Text("Game of Life grid"))
        .accessibilityValue(Text("Generation \(board.generation), population \(board.population)"))
        .frame(maxWidth: .infinity)
    }

    private func paint(at location: CGPoint) {
        guard gridWidth > 0 else { return }
        let side = gridWidth / CGFloat(board.columns)
        let column = Int((location.x / side).rounded(.down))
        let row = Int((location.y / side).rounded(.down))
        let isInside = (0..<board.columns).contains(column) && (0..<board.rows).contains(row)
        let cell = GameOfLifeGridCell(column: min(max(column, 0), board.columns - 1), row: min(max(row, 0), board.rows - 1))
        guard isInside || lastPainted != nil else { return }

        if cell != lastPainted {
            let alive = paintsAlive ?? !board.isAlive(column: cell.column, row: cell.row)
            paintsAlive = alive
            for step in (lastPainted ?? cell).line(to: cell) {
                board.setAlive(alive, column: step.column, row: step.row)
            }
        }
        lastPainted = isInside ? cell : nil
    }

    // MARK: - Counters

    private var counters: some View {
        HStack(alignment: .firstTextBaseline) {
            counter("Generation", value: board.generation)
            Spacer()
            counter("Population", value: board.population)
        }
    }

    private func counter(_ title: LocalizedStringResource, value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value, format: .number)
                .font(.title3.monospacedDigit().weight(.semibold))
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Controls

    private var controls: some View {
        VStack(spacing: spacing) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    playButton
                    toolButtons
                }
                VStack(spacing: 10) {
                    playButton
                    HStack(spacing: 10) { toolButtons }
                }
            }
            .controlSize(.large)
            .buttonStyle(.bordered)

            speedSlider
        }
        .tint(tint)
    }

    private var playButton: some View {
        Button {
            isPlaying.toggle()
        } label: {
            Label(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .buttonBorderShape(.capsule)
        .disabled(board.isEmpty && !isPlaying)
    }

    @ViewBuilder private var toolButtons: some View {
        Group {
            Button {
                isPlaying = false
                board.step()
            } label: {
                Label("Step", systemImage: "forward.frame.fill")
            }
            .disabled(board.isEmpty)

            Button {
                board.randomize()
            } label: {
                Label("Random", systemImage: "dice.fill")
            }

            Button {
                isPlaying = false
                board.clear()
            } label: {
                Label("Clear", systemImage: "trash")
            }
            .disabled(board.isEmpty)

            Menu {
                ForEach(GameOfLifeGridPattern.allCases) { pattern in
                    Button {
                        board.clear()
                        board.stamp(pattern)
                    } label: {
                        Text(pattern.title)
                    }
                }
            } label: {
                Label("Patterns", systemImage: "square.grid.3x3.fill")
            }
        }
        .labelStyle(.iconOnly)
        .buttonBorderShape(.circle)
    }

    private var speedSlider: some View {
        Slider(value: $generationsPerSecond, in: Self.speedRange) {
            Text("Speed")
        } minimumValueLabel: {
            Image(systemName: "tortoise.fill").accessibilityHidden(true)
        } maximumValueLabel: {
            Image(systemName: "hare.fill").accessibilityHidden(true)
        }
        .foregroundStyle(.secondary)
        .accessibilityValue(Text("\(Int(generationsPerSecond.rounded())) per second"))
    }
}

// MARK: - Logic

/// The position of one cell on a board, counted from the top left from 0.
nonisolated struct GameOfLifeGridCell: Hashable, Sendable {
    /// The column, from the left.
    let column: Int
    /// The row, from the top.
    let row: Int

    /// The cells on a straight line from this cell to another, both included, each one next to
    /// the one before, so a fast stroke leaves no gaps.
    func line(to end: GameOfLifeGridCell) -> [GameOfLifeGridCell] {
        let width = abs(end.column - column)
        let height = abs(end.row - row)
        let columnStep = end.column >= column ? 1 : -1
        let rowStep = end.row >= row ? 1 : -1
        var error = width - height
        var current = self
        var cells = [current]
        while current != end {
            let doubled = 2 * error
            var nextColumn = current.column
            var nextRow = current.row
            if doubled > -height {
                error -= height
                nextColumn += columnStep
            }
            if doubled < width {
                error += width
                nextRow += rowStep
            }
            current = GameOfLifeGridCell(column: nextColumn, row: nextRow)
            cells.append(current)
        }
        return cells
    }
}

/// A classic pattern that ``GameOfLifeGridBoard/stamp(_:)`` places at the center of a board.
nonisolated enum GameOfLifeGridPattern: String, CaseIterable, Identifiable, Sendable {
    /// Five cells that travel one cell diagonally every four generations.
    case glider
    /// Three cells in a line that turn on the spot every generation.
    case blinker
    /// Forty-eight cells that repeat every three generations.
    case pulsar
    /// The Gosper glider gun, which sends out a glider every thirty generations.
    case gliderGun

    var id: Self { self }

    /// The name shown in the menu.
    var title: LocalizedStringResource {
        switch self {
        case .glider: "Glider"
        case .blinker: "Blinker"
        case .pulsar: "Pulsar"
        case .gliderGun: "Glider gun"
        }
    }

    /// The width of the pattern, in cells.
    var width: Int { picture.map(\.count).max() ?? 0 }
    /// The height of the pattern, in cells.
    var height: Int { picture.count }

    /// The living cells, counted from the top left corner of the pattern.
    var cells: [GameOfLifeGridCell] {
        picture.enumerated().flatMap { row, line in
            line.enumerated().compactMap { column, mark in
                mark == "O" ? GameOfLifeGridCell(column: column, row: row) : nil
            }
        }
    }

    private var picture: [String] {
        switch self {
        case .glider:
            [".O.", "..O", "OOO"]
        case .blinker:
            ["OOO"]
        case .pulsar:
            [
                "..OOO...OOO..",
                ".............",
                "O....O.O....O",
                "O....O.O....O",
                "O....O.O....O",
                "..OOO...OOO..",
                ".............",
                "..OOO...OOO..",
                "O....O.O....O",
                "O....O.O....O",
                "O....O.O....O",
                ".............",
                "..OOO...OOO..",
            ]
        case .gliderGun:
            [
                "........................O...........",
                "......................O.O...........",
                "............OO......OO............OO",
                "...........O...O....OO............OO",
                "OO........O.....O...OO..............",
                "OO........O...O.OO....O.O...........",
                "..........O.....O.......O...........",
                "...........O...O....................",
                "............OO......................",
            ]
        }
    }
}

/// The cells of a Game of Life and its rules, without any view.
///
/// The board wraps around: a cell on the right edge has the cells of the left edge as
/// neighbours, and the top row has the bottom one. Any column or row passed in wraps the same
/// way.
nonisolated struct GameOfLifeGridBoard: Equatable, Sendable {
    /// How many cells there are across.
    let columns: Int
    /// How many cells there are down.
    let rows: Int
    /// Whether each cell is alive, row after row from the top left.
    private(set) var cells: [Bool]
    /// How many generations have passed since the board was cleared or filled at random.
    private(set) var generation = 0

    /// How many cells are alive.
    var population: Int { cells.count(where: \.self) }
    /// Whether every cell is dead.
    var isEmpty: Bool { !cells.contains(true) }
    /// The living cells, row after row from the top left.
    var livingCells: [GameOfLifeGridCell] {
        cells.indices.filter { cells[$0] }.map { GameOfLifeGridCell(column: $0 % columns, row: $0 / columns) }
    }

    /// Creates an empty board of at least one cell.
    init(columns: Int, rows: Int) {
        self.columns = max(columns, 1)
        self.rows = max(rows, 1)
        cells = Array(repeating: false, count: self.columns * self.rows)
    }

    /// Whether a cell lives in the next generation, given whether it lives now and how many of
    /// its eight neighbours do: a living cell survives with two or three, and a dead one is born
    /// with exactly three.
    static func isAliveNext(isAlive: Bool, livingNeighbours: Int) -> Bool {
        livingNeighbours == 3 || (isAlive && livingNeighbours == 2)
    }

    /// Whether the cell at a column and a row is alive.
    func isAlive(column: Int, row: Int) -> Bool {
        cells[index(column: column, row: row)]
    }

    /// How many of the eight cells around a cell are alive, across the edges.
    func livingNeighbours(column: Int, row: Int) -> Int {
        var count = 0
        for rowOffset in -1...1 {
            for columnOffset in -1...1 where (rowOffset, columnOffset) != (0, 0) {
                if isAlive(column: column + columnOffset, row: row + rowOffset) { count += 1 }
            }
        }
        return count
    }

    /// Advances the board one generation.
    mutating func step() {
        var next = cells
        for row in 0..<rows {
            for column in 0..<columns {
                next[row * columns + column] = Self.isAliveNext(
                    isAlive: cells[row * columns + column],
                    livingNeighbours: livingNeighbours(column: column, row: row)
                )
            }
        }
        cells = next
        generation += 1
    }

    /// Brings a cell to life or kills it.
    mutating func setAlive(_ isAlive: Bool, column: Int, row: Int) {
        cells[index(column: column, row: row)] = isAlive
    }

    /// Kills a living cell, or brings a dead one to life.
    mutating func toggle(column: Int, row: Int) {
        cells[index(column: column, row: row)].toggle()
    }

    /// Kills every cell and starts counting the generations again.
    mutating func clear() {
        cells = Array(repeating: false, count: cells.count)
        generation = 0
    }

    /// Brings each cell to life with a probability, from 0 to 1, and starts counting the
    /// generations again.
    mutating func randomize<Generator: RandomNumberGenerator>(density: Double = 0.3, using generator: inout Generator) {
        cells = cells.map { _ in Double.random(in: 0..<1, using: &generator) < density }
        generation = 0
    }

    /// Brings each cell to life with a probability, from 0 to 1, and starts counting the
    /// generations again.
    mutating func randomize(density: Double = 0.3) {
        var generator = SystemRandomNumberGenerator()
        randomize(density: density, using: &generator)
    }

    /// Brings to life the cells of a pattern placed at the center, and leaves the others as they
    /// are. A pattern larger than the board wraps around it.
    mutating func stamp(_ pattern: GameOfLifeGridPattern) {
        let left = (columns - pattern.width) / 2
        let top = (rows - pattern.height) / 2
        for cell in pattern.cells {
            setAlive(true, column: left + cell.column, row: top + cell.row)
        }
    }

    private func index(column: Int, row: Int) -> Int {
        let column = (column % columns + columns) % columns
        let row = (row % rows + rows) % rows
        return row * columns + column
    }
}

// MARK: - Demo

struct GameOfLifeGridDemo: View {
    private static let restartGeneration = 150

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var board = Self.gun
    @State private var isPlaying = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static var gun: GameOfLifeGridBoard {
        var board = GameOfLifeGridBoard(columns: 40, rows: 50)
        board.stamp(.gliderGun)
        return board
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                ScrollView { content }
            } else {
                content
            }
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            isPlaying = !reduceMotion
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(0.5))
                guard !Task.isCancelled, isAutoPlaying else { return }
                guard board.generation >= Self.restartGeneration else { continue }
                board = Self.gun
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Life")
                    .font(.largeTitle.bold())
                Text("Draw on the grid or pick a pattern, then watch the cells live, die and multiply.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            GameOfLifeGrid(board: $board, isPlaying: $isPlaying, generationsPerSecond: 12, tint: .teal)
        }
        .padding(20)
        .frame(maxHeight: .infinity, alignment: .top)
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
    GameOfLifeGridDemo()
}
