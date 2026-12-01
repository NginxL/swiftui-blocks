// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

private let touchTarget: CGFloat = 44

/// A cell of the grid, counted from the top-left corner.
nonisolated struct PixelArtCanvasCell: Hashable, Sendable {
    var column: Int
    var row: Int
}

/// A picture of square pixels: the index of a palette color for every cell, or `nil` where the cell
/// is empty.
///
/// It is `Codable` so it can be saved. Only ``size`` and ``cells`` are saved; the undo history stays
/// behind, and two pictures with the same pixels are equal whatever their history.
nonisolated struct PixelArtCanvasArtwork: Equatable, Codable, Sendable {
    /// How many steps ``undo()`` can take back.
    static let undoLimit = 50

    /// The number of cells on each side of the grid.
    let size: Int
    /// The palette index of every cell, row after row from the top-left corner.
    private(set) var cells: [Int?]
    private var undoStack: [[Int?]] = []
    private var strokeIsRecorded = false

    private enum CodingKeys: String, CodingKey {
        case size, cells
    }

    /// Creates a picture of `size` by `size` cells, empty unless `cells` gives the palette index of
    /// each one, row after row.
    ///
    /// Missing cells are left empty, and cells beyond the grid are dropped.
    init(size: Int = 16, cells: [Int?]? = nil) {
        self.size = max(size, 1)
        let count = self.size * self.size
        let given = (cells ?? []).prefix(count)
        self.cells = Array(given) + Array(repeating: nil, count: count - given.count)
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(size: container.decode(Int.self, forKey: .size), cells: container.decode([Int?].self, forKey: .cells))
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.size == rhs.size && lhs.cells == rhs.cells
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var isEmpty: Bool { cells.allSatisfy { $0 == nil } }
    var paintedCount: Int { cells.count { $0 != nil } }

    /// The palette index of a cell, or `nil` when it is empty or outside the grid.
    func color(at cell: PixelArtCanvasCell) -> Int? {
        index(of: cell).flatMap { cells[$0] }
    }

    /// Paints cells with a palette index, or empties them with `nil`.
    ///
    /// Every call of one stroke is undone as a single step, and a stroke that changes nothing adds
    /// no step.
    ///
    /// - Parameter startsStroke: `true` for the first call of a stroke, `false` for the rest.
    mutating func paint(_ targets: [PixelArtCanvasCell], with color: Int?, startsStroke: Bool) {
        if startsStroke { strokeIsRecorded = false }
        let indices = targets.compactMap(index(of:)).filter { cells[$0] != color }
        guard !indices.isEmpty else { return }
        if !strokeIsRecorded {
            record()
            strokeIsRecorded = true
        }
        for index in indices { cells[index] = color }
    }

    /// Paints the region of one color that touches `start` by its sides, as a paint bucket does.
    ///
    /// It does nothing when the region already has that color.
    mutating func fill(from start: PixelArtCanvasCell, with color: Int?) {
        guard let first = index(of: start), cells[first] != color else { return }
        let target = cells[first]
        record()
        cells[first] = color
        var pending = [start]
        while let cell = pending.popLast() {
            let neighbors = [(1, 0), (-1, 0), (0, 1), (0, -1)].map {
                PixelArtCanvasCell(column: cell.column + $0.0, row: cell.row + $0.1)
            }
            for neighbor in neighbors {
                guard let index = index(of: neighbor), cells[index] == target else { continue }
                cells[index] = color
                pending.append(neighbor)
            }
        }
    }

    mutating func clear() {
        guard !isEmpty else { return }
        record()
        cells = Array(repeating: nil, count: cells.count)
    }

    mutating func undo() {
        guard let previous = undoStack.popLast() else { return }
        cells = previous
        strokeIsRecorded = false
    }

    private mutating func record() {
        undoStack.append(cells)
        if undoStack.count > Self.undoLimit { undoStack.removeFirst() }
        strokeIsRecorded = false
    }

    private func index(of cell: PixelArtCanvasCell) -> Int? {
        guard (0..<size).contains(cell.column), (0..<size).contains(cell.row) else { return nil }
        return cell.row * size + cell.column
    }
}

nonisolated enum PixelArtCanvasLogic {
    /// The cell under a point of a grid `side` points wide, or `nil` outside it. The far edges
    /// belong to the last row and column.
    static func cell(at point: CGPoint, side: CGFloat, size: Int) -> PixelArtCanvasCell? {
        guard size > 0, side > 0, (0...side).contains(point.x), (0...side).contains(point.y) else { return nil }
        return unboundedCell(at: point, side: side, size: size)
    }

    /// Every cell a straight line between two points crosses, both ends included, one cell thin,
    /// leaving out the cells outside the grid.
    static func cells(from start: CGPoint, to end: CGPoint, side: CGFloat, size: Int) -> [PixelArtCanvasCell] {
        guard size > 0, side > 0 else { return [] }
        let from = unboundedCell(at: start, side: side, size: size)
        let to = unboundedCell(at: end, side: side, size: size)
        let deltaColumn = abs(to.column - from.column)
        let deltaRow = -abs(to.row - from.row)
        let stepColumn = from.column < to.column ? 1 : -1
        let stepRow = from.row < to.row ? 1 : -1
        var error = deltaColumn + deltaRow
        var cell = from
        var line: [PixelArtCanvasCell] = []
        while true {
            line.append(cell)
            if cell == to { break }
            let doubled = 2 * error
            if doubled >= deltaRow {
                error += deltaRow
                cell.column += stepColumn
            }
            if doubled <= deltaColumn {
                error += deltaColumn
                cell.row += stepRow
            }
        }
        return line.filter { (0..<size).contains($0.column) && (0..<size).contains($0.row) }
    }

    private static func unboundedCell(at point: CGPoint, side: CGFloat, size: Int) -> PixelArtCanvasCell {
        func index(_ value: CGFloat) -> Int {
            value == side ? size - 1 : Int((value / side * CGFloat(size)).rounded(.down))
        }
        return PixelArtCanvasCell(column: index(point.x), row: index(point.y))
    }
}

/// What a touch on the grid does.
nonisolated enum PixelArtCanvasTool: CaseIterable, Identifiable, Sendable {
    case pencil, eraser, bucket

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .pencil: "Pencil"
        case .eraser: "Eraser"
        case .bucket: "Fill"
        }
    }

    var systemImage: String {
        switch self {
        case .pencil: "pencil"
        case .eraser: "eraser"
        case .bucket: "drop.fill"
        }
    }
}

/// A pixel art editor: a square grid painted by tapping or dragging, with a palette, an eraser, a
/// paint bucket, undo, clear and a live thumbnail.
///
/// A drag paints every cell it crosses, also the ones between two samples of a fast stroke, and a
/// whole stroke is undone at once. The grid and the thumbnail stay left to right in a right-to-left
/// layout, like any picture. Empty cells sit on a fixed gray checkerboard in light and dark mode, so
/// a dark or a white pixel shows on it. VoiceOver reads the grid as a summary and reaches the tools as
/// buttons.
struct PixelArtCanvas: View {
    /// The picture being edited. Its cells hold indices into ``palette``.
    @Binding var artwork: PixelArtCanvasArtwork
    /// The colors to paint with. A cell whose index has no color here is drawn empty.
    var palette: [Color] = PixelArtCanvas.defaultPalette

    /// Eight fixed colors, from a dark ink and white to six bright hues, that stand out on the gray
    /// backdrop of the grid.
    static let defaultPalette: [Color] = [
        Color(red: 0.13, green: 0.12, blue: 0.2),
        .white,
        Color(red: 0.91, green: 0.25, blue: 0.32),
        Color(red: 0.98, green: 0.58, blue: 0.2),
        Color(red: 0.99, green: 0.84, blue: 0.29),
        Color(red: 0.3, green: 0.75, blue: 0.45),
        Color(red: 0.45, green: 0.72, blue: 0.98),
        Color(red: 0.58, green: 0.42, blue: 0.9),
    ]

    private let thumbnailSide: CGFloat = 56
    private let cornerRadius: CGFloat = 12

    @State private var tool = PixelArtCanvasTool.pencil
    @State private var colorIndex = 0
    @State private var lastPoint: CGPoint?
    @GestureState private var isTouching = false

    var body: some View {
        VStack(spacing: 16) {
            header
            grid
            paletteRow
            toolRow
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            PixelArtCanvasPixels(artwork: artwork, palette: palette, showsGrid: false)
                .frame(width: thumbnailSide, height: thumbnailSide)
                .clipShape(.rect(cornerRadius: 6))
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityHidden(true)

            Text("\(artwork.size) × \(artwork.size)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)

            Spacer(minLength: 0)

            Button("Undo", systemImage: "arrow.uturn.backward") { artwork.undo() }
                .disabled(!artwork.canUndo)

            Button("Clear", systemImage: "trash") { artwork.clear() }
                .disabled(artwork.isEmpty)
        }
        .buttonStyle(PixelArtCanvasButtonStyle(cornerRadius: cornerRadius))
    }

    private var grid: some View {
        GeometryReader { proxy in
            let side = proxy.size.width
            PixelArtCanvasPixels(artwork: artwork, palette: palette, showsGrid: true)
                .contentShape(.rect)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .updating($isTouching) { _, state, _ in state = true }
                        .onChanged { stroke(to: $0.location, side: side) }
                        .onEnded { _ in lastPoint = nil }
                )
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(.rect(cornerRadius: cornerRadius))
        .environment(\.layoutDirection, .leftToRight)
        .onChange(of: isTouching) { _, touching in
            if !touching { lastPoint = nil }
        }
        .accessibilityElement()
        .accessibilityLabel("Pixel canvas")
        .accessibilityValue("\(artwork.paintedCount) of \(artwork.cells.count) pixels painted")
    }

    private var paletteRow: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: touchTarget), spacing: 0)], spacing: 0) {
            ForEach(palette.indices, id: \.self) { index in
                Button {
                    colorIndex = index
                    if tool == .eraser { tool = .pencil }
                } label: {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(palette[index])
                        .strokeBorder(.primary.opacity(0.2))
                        .padding(5)
                        .overlay {
                            if index == colorIndex {
                                RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.primary, lineWidth: 2.5)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: touchTarget, maxHeight: touchTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Color \(index + 1)")
                .accessibilityAddTraits(index == colorIndex ? .isSelected : [])
            }
        }
    }

    private var toolRow: some View {
        HStack(spacing: 10) {
            ForEach(PixelArtCanvasTool.allCases) { option in
                Button {
                    tool = option
                } label: {
                    Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                }
                .buttonStyle(PixelArtCanvasButtonStyle(cornerRadius: cornerRadius, isSelected: tool == option))
                .accessibilityAddTraits(tool == option ? .isSelected : [])
            }
        }
    }

    private func stroke(to point: CGPoint, side: CGFloat) {
        let startsStroke = lastPoint == nil
        let color = palette.indices.contains(colorIndex) ? colorIndex : nil
        defer { lastPoint = point }
        switch tool {
        case .bucket:
            guard startsStroke, let cell = PixelArtCanvasLogic.cell(at: point, side: side, size: artwork.size) else { return }
            artwork.fill(from: cell, with: color)
        case .pencil, .eraser:
            let cells = PixelArtCanvasLogic.cells(from: lastPoint ?? point, to: point, side: side, size: artwork.size)
            artwork.paint(cells, with: tool == .eraser ? nil : color, startsStroke: startsStroke)
        }
    }
}

private struct PixelArtCanvasPixels: View {
    let artwork: PixelArtCanvasArtwork
    let palette: [Color]
    let showsGrid: Bool

    var body: some View {
        let artwork = artwork
        let palette = palette
        let showsGrid = showsGrid
        Canvas { context, size in
            let count = artwork.size
            let length = size.width / CGFloat(count)
            var checks = Path()
            var lines = Path()
            var paths = Array(repeating: Path(), count: palette.count)
            for row in 0..<count {
                for column in 0..<count {
                    let rect = CGRect(x: CGFloat(column) * length, y: CGFloat(row) * length, width: length, height: length)
                    if let index = artwork.color(at: PixelArtCanvasCell(column: column, row: row)), paths.indices.contains(index) {
                        paths[index].addRect(rect)
                    } else if (row + column).isMultiple(of: 2) {
                        checks.addRect(rect)
                    }
                }
            }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(white: 0.8))
            if showsGrid {
                context.fill(checks, with: .color(white: 0.74))
                for step in 1..<count {
                    let offset = CGFloat(step) * length
                    lines.move(to: CGPoint(x: offset, y: 0))
                    lines.addLine(to: CGPoint(x: offset, y: size.height))
                    lines.move(to: CGPoint(x: 0, y: offset))
                    lines.addLine(to: CGPoint(x: size.width, y: offset))
                }
            }
            for (path, color) in zip(paths, palette) {
                context.fill(path, with: .color(color))
            }
            if showsGrid {
                context.stroke(lines, with: .color(.black.opacity(0.12)), lineWidth: 0.5)
            }
        }
    }
}

private struct PixelArtCanvasButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat
    var isSelected = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.title3.weight(.semibold))
            .padding(6)
            .frame(minWidth: touchTarget, minHeight: touchTarget)
            .foregroundStyle(isSelected ? AnyShapeStyle(.background) : AnyShapeStyle(.primary))
            .background(isSelected ? AnyShapeStyle(.primary) : AnyShapeStyle(.fill.tertiary), in: .rect(cornerRadius: cornerRadius))
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.35)
            .accessibilityShowsLargeContentViewer()
    }
}

// MARK: - Demo

struct PixelArtCanvasDemo: View {
    private enum Step {
        case paint([PixelArtCanvasCell], color: Int, startsStroke: Bool)
        case fill(PixelArtCanvasCell, color: Int)
        case undo
    }

    private static let heart: [Int?] = [
        "................",
        "................",
        "...000....000...",
        "..02220..02220..",
        ".02222200222220.",
        ".02222222222220.",
        ".02222222222220.",
        ".02222222222220.",
        "..022222222220..",
        "...0222222220...",
        "....02222220....",
        ".....022220.....",
        "......0220......",
        ".......00.......",
        "................",
        "................",
    ].flatMap { row in row.map(\.wholeNumberValue) }

    private static let script: [(delay: Double, step: Step)] = {
        func stroke(after pause: Double, _ cells: [(Int, Int)], color: Int) -> [(delay: Double, step: Step)] {
            cells.enumerated().map { index, cell in
                (index == 0 ? pause : 0.15, .paint([PixelArtCanvasCell(column: cell.0, row: cell.1)], color: color, startsStroke: index == 0))
            }
        }
        return stroke(after: 0.8, [(3, 6), (3, 5), (4, 4), (5, 4)], color: 1)
            + [(0.5, .fill(PixelArtCanvasCell(column: 0, row: 0), color: 6))]
            + stroke(after: 0.5, [(13, 12), (13, 13), (13, 14), (12, 13), (14, 13)], color: 4)
            + [(1.2, .undo), (0.5, .undo), (0.5, .undo)]
    }()

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var artwork = PixelArtCanvasArtwork(size: 16, cells: heart)
    @State private var stepIndex = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Sprite Editor")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))

                Text("Little heart")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            PixelArtCanvas(artwork: $artwork)
        }
        .padding(16)
        .frame(maxHeight: .infinity)
        .background(
            LinearGradient(colors: [.pink.opacity(0.14), .indigo.opacity(0.12)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                let (delay, step) = Self.script[stepIndex]
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled, isAutoPlaying else { return }
                switch step {
                case let .paint(cells, color, startsStroke):
                    artwork.paint(cells, with: color, startsStroke: startsStroke)
                case let .fill(cell, color):
                    artwork.fill(from: cell, with: color)
                case .undo:
                    artwork.undo()
                }
                stepIndex = (stepIndex + 1) % Self.script.count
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
    PixelArtCanvasDemo()
}
