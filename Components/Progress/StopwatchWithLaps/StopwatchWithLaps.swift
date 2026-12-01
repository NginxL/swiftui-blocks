// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// The time and the laps of a ``StopwatchWithLaps``, counted from dates so they stay exact
/// while the app is away. It is `Codable`, so a caller can save it and pick up where it was.
nonisolated struct StopwatchWithLapsState: Equatable, Codable, Sendable {
    private(set) var startDate: Date?
    private(set) var accumulated: TimeInterval = 0
    private(set) var splits: [TimeInterval] = []

    /// Whether the time is running.
    var isRunning: Bool { startDate != nil }

    /// Whether there is no time and no lap, as before the first start.
    var isReset: Bool { startDate == nil && accumulated == 0 && splits.isEmpty }

    /// The time counted up to `now`, in seconds, leaving out the time it was stopped.
    func elapsed(at now: Date = .now) -> TimeInterval {
        guard let startDate else { return accumulated }
        return accumulated + max(now.timeIntervalSince(startDate), 0)
    }

    /// Starts the time, or does nothing if it already runs.
    mutating func start(at now: Date = .now) {
        guard startDate == nil else { return }
        startDate = now
    }

    /// Stops the time, keeping what was counted.
    mutating func stop(at now: Date = .now) {
        guard isRunning else { return }
        accumulated = elapsed(at: now)
        startDate = nil
    }

    /// Records a lap while the time runs.
    mutating func lap(at now: Date = .now) {
        guard isRunning else { return }
        splits.append(max(elapsed(at: now), splits.last ?? 0))
    }

    /// Clears the time and the laps once stopped.
    mutating func reset() {
        guard !isRunning else { return }
        self = Self()
    }

    /// The recorded laps, newest first.
    var laps: [StopwatchWithLapsLap] {
        splits.indices.reversed().map { index in
            let previous = index == 0 ? 0 : splits[index - 1]
            return StopwatchWithLapsLap(number: index + 1, time: splits[index] - previous, total: splits[index])
        }
    }
}

/// One lap of a ``StopwatchWithLaps``.
nonisolated struct StopwatchWithLapsLap: Identifiable, Equatable, Sendable {
    /// The position of the lap, from 1.
    let number: Int
    /// The time of this lap alone, in seconds.
    let time: TimeInterval
    /// The time from the start to the end of this lap, in seconds.
    let total: TimeInterval

    var id: Int { number }
}

/// How a lap compares with the others.
nonisolated enum StopwatchWithLapsRank: Equatable {
    case fastest
    case slowest

    var title: LocalizedStringResource {
        switch self {
        case .fastest: "Fastest"
        case .slowest: "Slowest"
        }
    }

    var color: Color {
        switch self {
        case .fastest: .green
        case .slowest: .red
        }
    }

    var symbol: String {
        switch self {
        case .fastest: "hare.fill"
        case .slowest: "tortoise.fill"
        }
    }
}

/// The rules of a ``StopwatchWithLaps`` that do not need a view.
nonisolated enum StopwatchWithLapsLogic {
    /// How many laps there must be before the fastest and the slowest are marked.
    static let lapsToCompare = 3

    /// The numbers of the fastest and the slowest laps, or `nil` below ``lapsToCompare`` laps
    /// or when they all take the same time. The earliest lap wins a tie.
    static func extremes(of laps: [StopwatchWithLapsLap]) -> (fastest: Int, slowest: Int)? {
        let oldestFirst = laps.sorted { $0.number < $1.number }
        guard oldestFirst.count >= lapsToCompare,
              let fastest = oldestFirst.min(by: { hundredths($0.time) < hundredths($1.time) }),
              let slowest = oldestFirst.max(by: { hundredths($0.time) < hundredths($1.time) }),
              hundredths(fastest.time) != hundredths(slowest.time)
        else { return nil }
        return (fastest.number, slowest.number)
    }

    /// Whether the lap with `number` is the fastest, the slowest or neither.
    static func rank(of number: Int, in extremes: (fastest: Int, slowest: Int)?) -> StopwatchWithLapsRank? {
        switch number {
        case extremes?.fastest: .fastest
        case extremes?.slowest: .slowest
        default: nil
        }
    }

    /// `01:05.29` under an hour and `1:02:05.50` past it, cut down to hundredths.
    static func text(_ seconds: TimeInterval, locale: Locale = .autoupdatingCurrent) -> String {
        let hundredths = hundredths(seconds)
        let pattern: Duration.TimeFormatStyle.Pattern = hundredths >= 360_000
            ? .hourMinuteSecond(padHourToLength: 1, fractionalSecondsLength: 2, roundFractionalSeconds: .down)
            : .minuteSecond(padMinuteToLength: 2, fractionalSecondsLength: 2, roundFractionalSeconds: .down)
        return duration(hundredths).formatted(.time(pattern: pattern).locale(locale))
    }

    /// The time in words, as VoiceOver reads it: `1 minute, 5.29 seconds`.
    static func spokenText(_ seconds: TimeInterval, locale: Locale = .autoupdatingCurrent) -> String {
        duration(hundredths(seconds)).formatted(
            .units(allowed: [.hours, .minutes, .seconds], width: .wide, fractionalPart: .show(length: 2, rounded: .down))
                .locale(locale)
        )
    }

    /// Goes through whole milliseconds first, so a value like 0.29 does not drop to 0.28.
    private static func hundredths(_ seconds: TimeInterval) -> Int {
        Int(((max(seconds, 0) * 1000).rounded() / 10).rounded(.down))
    }

    private static func duration(_ hundredths: Int) -> Duration {
        .milliseconds(hundredths * 10)
    }
}

/// A stopwatch with large digits, a Start and Stop button, a Lap and Reset button, and its laps.
///
/// The digits show minutes, seconds and hundredths, and hours past an hour. They count from the
/// moment the stopwatch started, so they stay exact while the app is away, and redraw only while
/// it runs. They keep their left-to-right order in a right-to-left layout and shrink to fit with
/// large text. The second button records a lap while the time runs and clears everything once
/// it is stopped. Laps list newest first; from the third one the fastest is green and the
/// slowest red, with a symbol as well when Differentiate Without Color is on. VoiceOver reads
/// the elapsed time when it reaches the digits, and each lap as a sentence.
struct StopwatchWithLaps: View {
    /// The time and the laps, which the buttons change. Keep it in the caller to save it or to
    /// drive the stopwatch from code.
    @Binding var state: StopwatchWithLapsState

    @ScaledMetric(relativeTo: .largeTitle) private var digitSize: CGFloat = 80
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    var body: some View {
        VStack(spacing: 20) {
            digits
            controls
            lapList
        }
    }

    private var digits: some View {
        let state = state
        let size = digitSize

        return TimelineView(.animation(paused: !state.isRunning)) { context in
            let elapsed = state.elapsed(at: context.date)

            Text(StopwatchWithLapsLogic.text(elapsed))
                .font(.system(size: size, weight: .light, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .frame(maxWidth: .infinity)
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityLabel("Elapsed time")
                .accessibilityValue(StopwatchWithLapsLogic.spokenText(elapsed))
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button {
                if state.isRunning { state.lap() } else { state.reset() }
            } label: {
                Group {
                    if state.isRunning || state.isReset { Text("Lap") } else { Text("Reset") }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(.primary)
            .disabled(state.isReset)

            Button {
                if state.isRunning { state.stop() } else { state.start() }
            } label: {
                Group {
                    if state.isRunning { Text("Stop") } else { Text("Start") }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(state.isRunning ? .red : nil)
        }
        .font(.headline)
        .controlSize(.large)
        .buttonBorderShape(.capsule)
    }

    private var lapList: some View {
        let laps = state.laps
        let extremes = StopwatchWithLapsLogic.extremes(of: laps)

        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(laps) { lap in
                    row(lap, rank: StopwatchWithLapsLogic.rank(of: lap.number, in: extremes))
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : .snappy, value: laps.count)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func row(_ lap: StopwatchWithLapsLap, rank: StopwatchWithLapsRank?) -> some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 12))
        let time = StopwatchWithLapsLogic.text(lap.time)
        let total = StopwatchWithLapsLogic.text(lap.total)

        return VStack(spacing: 0) {
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Lap \(lap.number)")
                            .font(.body.weight(.semibold))

                        if differentiateWithoutColor, let rank {
                            Image(systemName: rank.symbol)
                                .font(.footnote)
                        }
                    }

                    Text("Total \(total)")
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Color.secondary)
                }

                if !isStacked {
                    Spacer(minLength: 0)
                }

                Text(time)
                    .font(.title3)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 10)
            .foregroundStyle(rank?.color ?? .primary)

            Divider()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Lap \(lap.number), \(StopwatchWithLapsLogic.spokenText(lap.time)), total \(StopwatchWithLapsLogic.spokenText(lap.total))"))
        .accessibilityValue(rank.map { Text($0.title) } ?? Text(verbatim: ""))
    }
}

// MARK: - Demo

struct StopwatchWithLapsDemo: View {
    @State private var stopwatch: StopwatchWithLapsState = {
        var state = StopwatchWithLapsState()
        state.start(at: .now.addingTimeInterval(-7.05))
        state.lap(at: .now.addingTimeInterval(-3.62))
        state.lap(at: .now.addingTimeInterval(-0.6))
        return state
    }()
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let lapLengths: [Double] = [3.4, 1.9, 2.7, 2.2, 3.0]

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Shuttle runs")
                    .font(.largeTitle.bold())

                Text("Tap Lap at every turn")
                    .foregroundStyle(.secondary)
            }

            StopwatchWithLaps(state: $stopwatch)
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            var step = 0
            while isAutoPlaying, step < lapLengths.count {
                try? await Task.sleep(for: .seconds(lapLengths[step]))
                guard !Task.isCancelled, isAutoPlaying else { return }
                stopwatch.lap()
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
    StopwatchWithLapsDemo()
}
