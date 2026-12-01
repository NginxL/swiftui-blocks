// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// Bars of different heights that a sorting algorithm puts in order, one step at a time.
///
/// The two bars being compared take `highlightTint`, a swap slides them past each other, and
/// the bars already in their place take `sortedTint`; insertion sort tints instead the part
/// sorted so far, whose bars may still move. Below the chart sit a counter of comparisons and
/// swaps, a picker of the algorithm, a speed slider, and buttons to play or pause, take one
/// step and shuffle. With Reduce Motion the bars change places without sliding.
/// The chart stays left to right in a right-to-left layout. VoiceOver reads the chart as a
/// summary of the state and its heights.
struct SortingVisualizer: View {
    @Binding private var run: SortingVisualizerRun
    @Binding private var isPlaying: Bool
    private let tint: Color
    private let highlightTint: Color
    private let sortedTint: Color
    private let chartHeight: CGFloat

    @State private var stepsPerSecond: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let speedRange = 2.0...30.0
    private let spacing: CGFloat = 16

    /// Creates a visualizer of a run.
    ///
    /// - Parameters:
    ///   - run: The values, the algorithm and how far it has gone. The visualizer writes it as it
    ///     plays, steps, shuffles or changes the algorithm.
    ///   - isPlaying: Whether it takes a step by itself at the chosen speed. It turns false when
    ///     the run ends, and taking one step by hand pauses it.
    ///   - stepsPerSecond: The starting speed, clamped to 2…30. The person changes it with the
    ///     slider.
    ///   - tint: The color of the bars waiting to be sorted.
    ///   - highlightTint: The color of the two bars being compared or swapped.
    ///   - sortedTint: The color of the bars already sorted: in their place, or for insertion
    ///     sort in the part sorted so far.
    ///   - chartHeight: The height of the chart, in points.
    init(
        run: Binding<SortingVisualizerRun>,
        isPlaying: Binding<Bool>,
        stepsPerSecond: Double = 8,
        tint: Color = .indigo,
        highlightTint: Color = .orange,
        sortedTint: Color = .mint,
        chartHeight: CGFloat = 240
    ) {
        _run = run
        _isPlaying = isPlaying
        _stepsPerSecond = State(initialValue: min(max(stepsPerSecond, Self.speedRange.lowerBound), Self.speedRange.upperBound))
        self.tint = tint
        self.highlightTint = highlightTint
        self.sortedTint = sortedTint
        self.chartHeight = chartHeight
    }

    var body: some View {
        VStack(spacing: spacing) {
            chart
            counters
            algorithmPicker
            speedSlider
            buttons
        }
        .sensoryFeedback(.success, trigger: run.isFinished) { old, new in !old && new }
        .task(id: isPlaying) {
            while isPlaying, !run.isFinished {
                try? await Task.sleep(for: .seconds(1 / stepsPerSecond))
                guard !Task.isCancelled, isPlaying else { return }
                advance()
            }
            isPlaying = false
        }
    }

    // MARK: - Chart

    private var chart: some View {
        let largest = max(run.bars.map(\.value).max() ?? 1, 1)

        return GeometryReader { proxy in
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(run.bars.enumerated()), id: \.element.id) { index, bar in
                    UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)
                        .fill(color(at: index))
                        .animation(nil, value: color(at: index))
                        .frame(height: max(proxy.size.height * Double(bar.value) / Double(largest), 4))
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: chartHeight)
        .padding(12)
        .background(.fill.quinary, in: .rect(cornerRadius: 16))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Bars sorted by \(Text(run.algorithm.title))"))
        .accessibilityValue(summary)
    }

    private func color(at index: Int) -> Color {
        if run.highlighted.contains(index) { return highlightTint }
        return run.sorted.contains(index) ? sortedTint : tint
    }

    private var summary: Text {
        let heights = run.values.map { $0.formatted() }.formatted(.list(type: .and, width: .narrow))
        if run.isFinished {
            return Text("Sorted: \(heights)")
        }
        return Text("Step \(run.position) of \(run.steps.count), \(run.sorted.count) of \(run.bars.count) bars sorted:\(heights)")
    }

    // MARK: - Controls

    private var counters: some View {
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())

        return layout {
            counter("Comparisons") {
                Text(run.comparisons, format: .number)
                    .contentTransition(.numericText(value: Double(run.comparisons)))
            }
            counter("Swaps") {
                Text(run.swaps, format: .number)
                    .contentTransition(.numericText(value: Double(run.swaps)))
            }
            counter("Step") {
                if run.isFinished {
                    Text("Done")
                } else {
                    Text("\(run.position) / \(run.steps.count)")
                }
            }
        }
    }

    private func counter(_ title: LocalizedStringResource, @ViewBuilder value: () -> some View) -> some View {
        let label = Text(title)
            .font(.caption)
            .foregroundStyle(.secondary)
        let number = value()
            .font(.title3.monospacedDigit().weight(.semibold))

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                HStack {
                    label
                    Spacer()
                    number
                }
            } else {
                VStack(spacing: 2) {
                    label
                    number
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var algorithmPicker: some View {
        let selection = Binding(
            get: { run.algorithm },
            set: { run = run.restarted(with: $0) }
        )

        if dynamicTypeSize.isAccessibilitySize {
            Picker(selection: selection) { algorithmOptions } label: { Text("Algorithm") }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity)
                .tint(tint)
        } else {
            Picker(selection: selection) { algorithmOptions } label: { Text("Algorithm") }
                .pickerStyle(.segmented)
        }
    }

    private var algorithmOptions: some View {
        ForEach(SortingVisualizerAlgorithm.allCases) { algorithm in
            Text(algorithm.title).tag(algorithm)
        }
    }

    private var speedSlider: some View {
        Slider(value: $stepsPerSecond, in: Self.speedRange) {
            Text("Speed")
        } minimumValueLabel: {
            Image(systemName: "tortoise.fill").accessibilityHidden(true)
        } maximumValueLabel: {
            Image(systemName: "hare.fill").accessibilityHidden(true)
        }
        .foregroundStyle(.secondary)
        .tint(tint)
        .accessibilityValue(Text("\(Int(stepsPerSecond.rounded())) steps per second"))
    }

    private var buttons: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: spacing) { buttonRow }
            VStack(spacing: spacing) { buttonRow }
        }
        .labelStyle(.titleAndIcon)
        .tint(tint)
    }

    @ViewBuilder private var buttonRow: some View {
        Button {
            if run.isFinished { run = run.restarted(with: run.algorithm) }
            isPlaying.toggle()
        } label: {
            Label(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)

        Button {
            isPlaying = false
            advance()
        } label: {
            Label("Step", systemImage: "forward.frame.fill")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .disabled(run.isFinished)

        Button {
            withAnimation(reduceMotion ? nil : .smooth) { run.shuffle() }
        } label: {
            Label("Shuffle", systemImage: "shuffle")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
    }

    private func advance() {
        let duration = min(0.3, 1 / stepsPerSecond)
        withAnimation(reduceMotion ? nil : .smooth(duration: duration)) { run.advance() }
    }
}

// MARK: - Logic

/// One thing a sorting algorithm does, with the positions of the bars it touches.
nonisolated enum SortingVisualizerStep: Equatable, Sendable {
    /// Looks at the bars at two positions.
    case compare(Int, Int)
    /// Exchanges the bars at two positions.
    case swap(Int, Int)
    /// The bar at a position is in order. Bubble, selection and quick sort mark a bar once it
    /// holds its final value; insertion sort marks the part sorted so far.
    case markSorted(Int)
}

/// A sorting algorithm the visualizer can play.
nonisolated enum SortingVisualizerAlgorithm: String, CaseIterable, Identifiable, Sendable {
    case bubble, insertion, selection, quick

    var id: Self { self }

    /// The name shown in the picker.
    var title: LocalizedStringResource {
        switch self {
        case .bubble: "Bubble"
        case .insertion: "Insertion"
        case .selection: "Selection"
        case .quick: "Quick"
        }
    }

    /// The steps that sort `values` in ascending order, without changing them.
    func steps(for values: [Int]) -> [SortingVisualizerStep] {
        var recorder = SortingVisualizerRecorder(values: values)
        switch self {
        case .bubble: recorder.bubbleSort()
        case .insertion: recorder.insertionSort()
        case .selection: recorder.selectionSort()
        case .quick: recorder.quickSort(recorder.values.startIndex, recorder.values.endIndex - 1)
        }
        return recorder.steps
    }
}

nonisolated private struct SortingVisualizerRecorder {
    var values: [Int]
    var steps: [SortingVisualizerStep] = []

    private mutating func isGreater(_ first: Int, than second: Int) -> Bool {
        steps.append(.compare(first, second))
        return values[first] > values[second]
    }

    private mutating func swap(_ first: Int, _ second: Int) {
        guard first != second else { return }
        values.swapAt(first, second)
        steps.append(.swap(first, second))
    }

    mutating func bubbleSort() {
        var end = values.count - 1
        while end > 0 {
            var swapped = false
            for index in 0..<end where isGreater(index, than: index + 1) {
                swap(index, index + 1)
                swapped = true
            }
            steps.append(.markSorted(end))
            end -= 1
            if !swapped { break }
        }
        for index in stride(from: end, through: 0, by: -1) {
            steps.append(.markSorted(index))
        }
    }

    mutating func insertionSort() {
        guard !values.isEmpty else { return }
        steps.append(.markSorted(0))
        for next in 1..<values.count {
            var index = next
            while index > 0, isGreater(index - 1, than: index) {
                swap(index - 1, index)
                index -= 1
            }
            steps.append(.markSorted(next))
        }
    }

    mutating func selectionSort() {
        for start in values.indices {
            var smallest = start
            for index in (start + 1)..<values.count where isGreater(smallest, than: index) {
                smallest = index
            }
            swap(start, smallest)
            steps.append(.markSorted(start))
        }
    }

    mutating func quickSort(_ low: Int, _ high: Int) {
        guard low <= high else { return }
        guard low < high else {
            steps.append(.markSorted(low))
            return
        }
        var boundary = low
        for index in low..<high where isGreater(high, than: index) {
            swap(boundary, index)
            boundary += 1
        }
        swap(boundary, high)
        steps.append(.markSorted(boundary))
        quickSort(low, boundary - 1)
        quickSort(boundary + 1, high)
    }
}

/// One bar of a run, with an identity that follows it when it moves.
nonisolated struct SortingVisualizerBar: Identifiable, Equatable, Sendable {
    let id: Int
    /// The height of the bar, relative to the tallest one.
    let value: Int
}

/// The bars of a sort, its steps and how far it has gone, without any view.
nonisolated struct SortingVisualizerRun: Equatable, Sendable {
    /// The algorithm that sorts the bars.
    let algorithm: SortingVisualizerAlgorithm
    /// The values in the order they started.
    let startingValues: [Int]
    /// Every step of the sort.
    let steps: [SortingVisualizerStep]
    /// The bars in their current order.
    private(set) var bars: [SortingVisualizerBar]
    /// How many steps have been played.
    private(set) var position = 0
    /// The positions of the bars the last step compared or swapped.
    private(set) var highlighted: [Int] = []
    /// The positions of the bars already sorted: in their final place, or for insertion sort in
    /// the part sorted so far.
    private(set) var sorted: Set<Int> = []
    /// How many comparisons have been played.
    private(set) var comparisons = 0
    /// How many swaps have been played.
    private(set) var swaps = 0

    /// The values in their current order.
    var values: [Int] { bars.map(\.value) }
    /// Whether every step has been played.
    var isFinished: Bool { position >= steps.count }

    /// Creates a run that sorts `values` with `algorithm`.
    init(values: [Int], algorithm: SortingVisualizerAlgorithm) {
        self.algorithm = algorithm
        startingValues = values
        steps = algorithm.steps(for: values)
        bars = values.enumerated().map { SortingVisualizerBar(id: $0.offset, value: $0.element) }
        playMarks()
    }

    /// Creates a run of the heights 1 to `count`, shuffled with a generator.
    init<Generator: RandomNumberGenerator>(count: Int, algorithm: SortingVisualizerAlgorithm, using generator: inout Generator) {
        self.init(values: Array(1...max(count, 1)).shuffled(using: &generator), algorithm: algorithm)
    }

    /// Creates a run of the heights 1 to `count`, shuffled.
    init(count: Int, algorithm: SortingVisualizerAlgorithm) {
        var generator = SystemRandomNumberGenerator()
        self.init(count: count, algorithm: algorithm, using: &generator)
    }

    /// Plays the next comparison or swap, and marks the bars it leaves in order.
    mutating func advance() {
        guard !isFinished else { return }
        switch steps[position] {
        case .compare(let first, let second):
            highlighted = [first, second]
            comparisons += 1
        case .swap(let first, let second):
            bars.swapAt(first, second)
            highlighted = [first, second]
            swaps += 1
        case .markSorted(let index):
            sorted.insert(index)
        }
        position += 1
        playMarks()
        if isFinished { highlighted = [] }
    }

    /// The same starting values, sorted from the start by `algorithm`.
    func restarted(with algorithm: SortingVisualizerAlgorithm) -> SortingVisualizerRun {
        SortingVisualizerRun(values: startingValues, algorithm: algorithm)
    }

    /// Shuffles the bars with a generator and starts over with the same algorithm.
    mutating func shuffle<Generator: RandomNumberGenerator>(using generator: inout Generator) {
        let values = bars.shuffled(using: &generator)
        self = SortingVisualizerRun(values: values.map(\.value), algorithm: algorithm)
        bars = values
    }

    /// Shuffles the bars and starts over with the same algorithm.
    mutating func shuffle() {
        var generator = SystemRandomNumberGenerator()
        shuffle(using: &generator)
    }

    private mutating func playMarks() {
        while position < steps.count, case .markSorted(let index) = steps[position] {
            sorted.insert(index)
            position += 1
        }
    }
}

// MARK: - Demo

struct SortingVisualizerDemo: View {
    private static let barCount = 16

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var run = SortingVisualizerRun(count: Self.barCount, algorithm: .quick)
    @State private var isPlaying = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Sorting")
                        .font(.largeTitle.bold())
                    Text("Watch each algorithm put the bars in order, one comparison at a time.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                SortingVisualizer(run: $run, isPlaying: $isPlaying, chartHeight: 320)
            }
            .padding(20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                guard run.isFinished else { continue }
                run = SortingVisualizerRun(count: Self.barCount, algorithm: nextAlgorithm)
                isPlaying = true
            }
        }
    }

    private var nextAlgorithm: SortingVisualizerAlgorithm {
        let all = SortingVisualizerAlgorithm.allCases
        let index = all.firstIndex(of: run.algorithm) ?? 0
        return all[(index + 1) % all.count]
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
    SortingVisualizerDemo()
}
