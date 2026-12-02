// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A game of noughts and crosses, with its score, a picker of the opponent and a button for a
/// new round.
///
/// Each mark draws itself where it is tapped. A win strikes a line through the three in a row
/// and bounces them, and a draw shakes the board. Against the computer the person plays
/// crosses and the computer, which never loses, answers after ``computerDelay``. The board
/// keeps its layout right to left. With Reduce Motion the marks appear without drawing and
/// nothing bounces or shakes. VoiceOver reads each cell by its row and column with its mark,
/// and announces the cell the computer plays, whose turn it is and how a round ends.
struct TicTacToeBoard: View {
    /// The game: its board, its score and its opponent. Change ``TicTacToeBoardGame/mode`` to
    /// switch opponents, or call ``TicTacToeBoardGame/newRound()`` to play again.
    @Binding var game: TicTacToeBoardGame
    /// The color of the crosses.
    var crossColor: Color = .blue
    /// The color of the noughts.
    var noughtColor: Color = .orange
    /// How long the computer waits before it plays.
    var computerDelay: Duration = .seconds(0.5)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var computerMove: Int?

    private let drawDuration = 0.3
    private let lineWidth: CGFloat = 10

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                score(of: .cross)
                Spacer()
                score(of: nil)
                Spacer()
                score(of: .nought)
            }

            Text(game.status)
                .font(.headline)
                .contentTransition(.opacity)
                .animation(.default, value: game.outcome)

            board

            controls
        }
        .frame(maxWidth: 420)
        .sensoryFeedback(.selection, trigger: game.cells)
        .onChange(of: game.outcome) {
            AccessibilityNotification.Announcement(game.announcement(afterComputerMove: computerMove)).post()
            computerMove = nil
        }
        .task(id: game) {
            guard game.isComputerTurn else { return }
            try? await Task.sleep(for: computerDelay)
            guard !Task.isCancelled else { return }
            computerMove = game.playComputer()
        }
    }

    private var board: some View {
        let winningLine: [Int] = if case .won(_, let line) = game.outcome { line } else { [] }

        let size = TicTacToeBoardGame.size

        return VStack(spacing: 0) {
            ForEach(0..<size, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<size, id: \.self) { column in
                        cell(row * size + column, row: row, column: column, bounces: winningLine.contains(row * size + column))
                    }
                }
            }
        }
        .background {
            TicTacToeBoardGrid()
                .stroke(.tertiary, style: StrokeStyle(lineWidth: lineWidth / 2, lineCap: .round))
        }
        .overlay {
            if let first = winningLine.first, let last = winningLine.last {
                TicTacToeBoardStroke(shape: TicTacToeBoardStrike(from: first, to: last), color: .primary.opacity(0.8), lineWidth: lineWidth, delay: drawDuration, duration: drawDuration)
                    .allowsHitTesting(false)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(.smooth(duration: drawDuration), value: game.cells)
        .keyframeAnimator(initialValue: 0.0, trigger: game.draws) { [reduceMotion] content, offset in
            content.offset(x: reduceMotion ? 0 : offset)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(0, duration: drawDuration)
                CubicKeyframe(-12, duration: 0.07)
                CubicKeyframe(10, duration: 0.09)
                CubicKeyframe(-6, duration: 0.09)
                CubicKeyframe(3, duration: 0.08)
                CubicKeyframe(0, duration: 0.07)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func cell(_ index: Int, row: Int, column: Int, bounces: Bool) -> some View {
        let mark = game.cells[index]

        return Button {
            game.play(index)
        } label: {
            ZStack {
                Color.clear

                switch mark {
                case .cross:
                    TicTacToeBoardStroke(shape: TicTacToeBoardCross(), color: crossColor, lineWidth: lineWidth, delay: 0, duration: drawDuration)
                        .transition(.asymmetric(insertion: .identity, removal: .opacity))
                case .nought:
                    TicTacToeBoardStroke(shape: TicTacToeBoardNought(), color: noughtColor, lineWidth: lineWidth, delay: 0, duration: drawDuration)
                        .transition(.asymmetric(insertion: .identity, removal: .opacity))
                case nil:
                    EmptyView()
                }
            }
            .contentShape(.rect)
            .keyframeAnimator(initialValue: 1.0, trigger: game.crossWins + game.noughtWins) { [reduceMotion] content, scale in
                content.scaleEffect(bounces && !reduceMotion ? scale : 1)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(1, duration: drawDuration * 2)
                    SpringKeyframe(1.3, duration: 0.16)
                    SpringKeyframe(0.92, duration: 0.16)
                    SpringKeyframe(1, duration: 0.3)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Row \(row + 1), column \(column + 1)"))
        .accessibilityValue(mark.map { Text($0.title) } ?? Text("Empty"))
    }

    private func score(of mark: TicTacToeBoardMark?) -> some View {
        let wins = switch mark {
        case .cross: game.crossWins
        case .nought: game.noughtWins
        case nil: game.draws
        }

        return VStack(spacing: 2) {
            Text(wins, format: .number)
                .font(.title.bold().monospacedDigit())
                .foregroundStyle(mark == .cross ? crossColor : mark == .nought ? noughtColor : .secondary)
                .contentTransition(.numericText(value: Double(wins)))
                .animation(.default, value: wins)

            Text(game.player(of: mark))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 64)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(game.player(of: mark)))
        .accessibilityValue(Text(wins, format: .number))
    }

    private var controls: some View {
        let picker = Picker(selection: $game.mode) {
            ForEach(TicTacToeBoardMode.allCases) { mode in
                Text(mode.title).tag(mode)
            }
        } label: {
            Text("Opponent")
        }

        return VStack(spacing: 12) {
            if dynamicTypeSize.isAccessibilitySize {
                picker.pickerStyle(.menu)
            } else {
                picker.pickerStyle(.segmented)
            }

            Button {
                game.newRound()
            } label: {
                Label("New round", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }
}

/// A mark that draws itself when it appears, or appears whole with Reduce Motion.
private struct TicTacToeBoardStroke<Outline: Shape>: View {
    let shape: Outline
    let color: Color
    let lineWidth: CGFloat
    let delay: Double
    let duration: Double

    @State private var drawn: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        shape
            .trim(from: 0, to: drawn)
            .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            .onAppear {
                if reduceMotion {
                    drawn = 1
                } else {
                    withAnimation(.easeOut(duration: duration).delay(delay)) { drawn = 1 }
                }
            }
    }
}

private nonisolated struct TicTacToeBoardGrid: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            for line in 1..<TicTacToeBoardGame.size {
                let fraction = Double(line) / Double(TicTacToeBoardGame.size)
                path.move(to: CGPoint(x: rect.width * fraction, y: 0))
                path.addLine(to: CGPoint(x: rect.width * fraction, y: rect.height))
                path.move(to: CGPoint(x: 0, y: rect.height * fraction))
                path.addLine(to: CGPoint(x: rect.width, y: rect.height * fraction))
            }
        }
    }
}

private nonisolated struct TicTacToeBoardCross: Shape {
    func path(in rect: CGRect) -> Path {
        let box = rect.insetBy(dx: rect.width * 0.28, dy: rect.height * 0.28)
        return Path { path in
            path.move(to: CGPoint(x: box.minX, y: box.minY))
            path.addLine(to: CGPoint(x: box.maxX, y: box.maxY))
            path.move(to: CGPoint(x: box.maxX, y: box.minY))
            path.addLine(to: CGPoint(x: box.minX, y: box.maxY))
        }
    }
}

private nonisolated struct TicTacToeBoardNought: Shape {
    func path(in rect: CGRect) -> Path {
        let box = rect.insetBy(dx: rect.width * 0.25, dy: rect.height * 0.25)
        return Path { path in
            path.addArc(center: CGPoint(x: box.midX, y: box.midY), radius: box.width / 2, startAngle: .degrees(-90), endAngle: .degrees(270), clockwise: false)
        }
    }
}

private nonisolated struct TicTacToeBoardStrike: Shape {
    let from: Int
    let to: Int

    func path(in rect: CGRect) -> Path {
        let size = Double(TicTacToeBoardGame.size)
        func center(_ cell: Int) -> CGPoint {
            CGPoint(
                x: rect.width * (Double(cell % TicTacToeBoardGame.size) + 0.5) / size,
                y: rect.height * (Double(cell / TicTacToeBoardGame.size) + 0.5) / size
            )
        }
        let start = center(from), end = center(to)
        let overshoot = 0.2
        return Path { path in
            path.move(to: CGPoint(x: start.x - (end.x - start.x) * overshoot, y: start.y - (end.y - start.y) * overshoot))
            path.addLine(to: CGPoint(x: end.x + (end.x - start.x) * overshoot, y: end.y + (end.y - start.y) * overshoot))
        }
    }
}

// MARK: - Logic

/// A mark of noughts and crosses.
nonisolated enum TicTacToeBoardMark: String, CaseIterable, Sendable {
    case cross, nought

    /// The mark of the other side.
    var other: Self { self == .cross ? .nought : .cross }

    /// The name VoiceOver reads and the score shows.
    var title: LocalizedStringResource {
        switch self {
        case .cross: "Cross"
        case .nought: "Nought"
        }
    }
}

/// Who plays the noughts.
nonisolated enum TicTacToeBoardMode: String, CaseIterable, Identifiable, Sendable {
    /// Two people share the board.
    case twoPlayers
    /// The computer plays ``TicTacToeBoardGame/computerMark``.
    case computer

    var id: Self { self }

    /// The name the picker shows.
    var title: LocalizedStringResource {
        switch self {
        case .twoPlayers: "Two players"
        case .computer: "Computer"
        }
    }
}

/// Where a round stands.
nonisolated enum TicTacToeBoardOutcome: Equatable, Sendable {
    /// The round goes on, and it is this mark's turn.
    case playing(TicTacToeBoardMark)
    /// A mark has three in a row, at these cells.
    case won(TicTacToeBoardMark, line: [Int])
    /// The board is full without a line.
    case draw
}

/// The rules, the score and the opponent of noughts and crosses, without any view.
///
/// Cells are numbered 0 to 8, row by row from the top leading corner.
nonisolated struct TicTacToeBoardGame: Equatable, Sendable {
    /// The cells on each side of the board.
    static let size = 3
    /// The eight lines of three cells that win: the rows, the columns and the two diagonals.
    static let lines: [[Int]] = {
        let steps = 0..<size
        let rows = steps.map { row in steps.map { row * size + $0 } }
        let columns = steps.map { column in steps.map { $0 * size + column } }
        return rows + columns + [steps.map { $0 * (size + 1) }, steps.map { ($0 + 1) * (size - 1) }]
    }()
    /// The cells that lie on more lines first: the centre, then the corners, then the edges.
    private static let searchOrder = (0..<size * size).sorted { cell, other in
        lines.count { $0.contains(cell) } > lines.count { $0.contains(other) }
    }

    /// Who plays against the person. The current round goes on with the new opponent.
    var mode: TicTacToeBoardMode
    /// The mark the computer plays.
    var computerMark: TicTacToeBoardMark = .nought
    /// The mark in each cell, or `nil` where the cell is empty.
    private(set) var cells: [TicTacToeBoardMark?] = Array(repeating: nil, count: size * size)
    /// The mark that played first in this round.
    private(set) var starter: TicTacToeBoardMark
    /// The rounds won by crosses, by noughts, and drawn.
    private(set) var crossWins = 0, noughtWins = 0, draws = 0

    /// Creates an empty board.
    init(starter: TicTacToeBoardMark = .cross, mode: TicTacToeBoardMode = .computer) {
        self.starter = starter
        self.mode = mode
    }

    /// Where the round stands.
    var outcome: TicTacToeBoardOutcome {
        if let line = Self.winningLine(in: cells), let mark = cells[line[0]] {
            return .won(mark, line: line)
        }
        let played = cells.compactMap(\.self).count
        if played == cells.count { return .draw }
        return .playing(played.isMultiple(of: 2) ? starter : starter.other)
    }

    /// The mark to play next, or `nil` when the round is over.
    var turn: TicTacToeBoardMark? {
        if case .playing(let mark) = outcome { mark } else { nil }
    }

    /// Whether the computer is the one to play.
    var isComputerTurn: Bool { mode == .computer && turn == computerMark }

    /// What the board says above it: whose turn it is or how the round ended.
    var status: LocalizedStringResource {
        switch (outcome, mode) {
        case (.playing(let mark), .computer): mark == computerMark ? "Computer's turn" : "Your turn"
        case (.won(let mark, _), .computer): mark == computerMark ? "Computer wins" : "You win"
        case (.playing(.cross), _): "Cross to play"
        case (.playing(.nought), _): "Nought to play"
        case (.won(.cross, _), _): "Cross wins"
        case (.won(.nought, _), _): "Nought wins"
        case (.draw, _): "It's a draw"
        }
    }

    /// What VoiceOver announces when the round changes: the cell the computer just played, when
    /// there is one, and then ``status``.
    func announcement(afterComputerMove cell: Int?) -> String {
        let status = String(localized: status)
        guard let cell else { return status }
        return String(localized: "Computer played row \(cell / Self.size + 1), column \(cell % Self.size + 1). \(status)")
    }

    /// The name of a side under its score, or of the draws when `mark` is `nil`.
    func player(of mark: TicTacToeBoardMark?) -> LocalizedStringResource {
        guard let mark else { return "Draws" }
        guard mode == .computer else { return mark.title }
        return mark == computerMark ? "Computer" : "You"
    }

    /// Whether the person may play in a cell: it is empty, the round goes on, and it is not
    /// the computer's turn.
    func canPlay(_ cell: Int) -> Bool {
        cells.indices.contains(cell) && cells[cell] == nil && turn != nil && !isComputerTurn
    }

    /// Plays the person's move, and counts the round when it ends it.
    @discardableResult mutating func play(_ cell: Int) -> Bool {
        guard canPlay(cell) else { return false }
        place(cell)
        return true
    }

    /// Plays the computer's move when it is its turn, and returns the cell.
    @discardableResult mutating func playComputer() -> Int? {
        guard isComputerTurn, let cell = bestMove() else { return nil }
        place(cell)
        return cell
    }

    /// The best cell for the mark to play: the fastest win, else a draw, else the slowest loss.
    func bestMove() -> Int? {
        guard let turn else { return nil }
        var best: (cell: Int, score: Int)?
        for cell in Self.searchOrder where cells[cell] == nil {
            var next = cells
            next[cell] = turn
            let score = -Self.score(of: next, turn: turn.other, alpha: -cells.count - 1, beta: cells.count + 1)
            if score > best?.score ?? Int.min { best = (cell, score) }
        }
        return best?.cell
    }

    /// Clears the board for a new round, started by the side that did not start this one.
    mutating func newRound() {
        cells = Array(repeating: nil, count: cells.count)
        starter = starter.other
    }

    private mutating func place(_ cell: Int) {
        cells[cell] = turn
        switch outcome {
        case .won(.cross, _): crossWins += 1
        case .won(.nought, _): noughtWins += 1
        case .draw: draws += 1
        case .playing: break
        }
    }

    private static func winningLine(in cells: [TicTacToeBoardMark?]) -> [Int]? {
        lines.first { line in cells[line[0]] != nil && line.allSatisfy { cells[$0] == cells[line[0]] } }
    }

    private static func score(of cells: [TicTacToeBoardMark?], turn: TicTacToeBoardMark, alpha: Int, beta: Int) -> Int {
        let empty = cells.filter { $0 == nil }.count
        if winningLine(in: cells) != nil { return -(empty + 1) }
        if empty == 0 { return 0 }
        var alpha = alpha
        for cell in searchOrder where cells[cell] == nil {
            var next = cells
            next[cell] = turn
            alpha = max(alpha, -score(of: next, turn: turn.other, alpha: -beta, beta: -alpha))
            if alpha >= beta { break }
        }
        return alpha
    }
}

// MARK: - Demo

struct TicTacToeBoardDemo: View {
    private static let openingMoves = [1, 3]

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var game = TicTacToeBoardGame(starter: .nought)

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 28) {
                    VStack(spacing: 4) {
                        Text("Tic Tac Toe")
                            .font(.largeTitle.bold())
                        Text("Three in a row wins")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    TicTacToeBoard(game: $game, crossColor: .indigo, noughtColor: .pink)
                        .padding(20)
                        .background(.background, in: .rect(cornerRadius: 28))
                        .shadow(color: .black.opacity(0.08), radius: 20, y: 8)
                }
                .padding(20)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background {
            LinearGradient(colors: [.indigo.opacity(0.18), .pink.opacity(0.12)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            var opening = Self.openingMoves
            while isAutoPlaying {
                let isWaiting = game.isComputerTurn
                try? await Task.sleep(for: .seconds(isWaiting ? 0.1 : 0.6))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if isWaiting || game.isComputerTurn { continue }
                if game.turn == nil {
                    try? await Task.sleep(for: .seconds(1.8))
                    guard !Task.isCancelled, isAutoPlaying else { return }
                    game.newRound()
                    continue
                }
                let random = game.cells.indices.filter { game.canPlay($0) }.randomElement()
                let move = opening.isEmpty ? (Bool.random() ? game.bestMove() : random) : opening.removeFirst()
                if let move {
                    game.play(move)
                }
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
    TicTacToeBoardDemo()
}
