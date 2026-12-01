// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// The height of each bar, as a fraction of the mark's height, from a closed-form function of time.
nonisolated enum NowPlayingBarsLogic {
    static let minimum = 0.35
    static let maximum = 1.0
    static let barRange = 3...5

    private static let rampDuration = 0.3
    private static let stillPattern = [0.55, 0.9, 0.4, 0.75, 0.6]

    /// The number of bars drawn for a requested count.
    static func barCount(_ requested: Int) -> Int {
        min(max(requested, barRange.lowerBound), barRange.upperBound)
    }

    /// The height of `bar` at `time` seconds after playback started.
    ///
    /// Two sine waves of different speeds and phases per bar keep the bars out of step and the
    /// loop hard to see. The bars rise from `minimum` over the first 0.3 seconds, so starting
    /// never jumps, and a negative time gives `minimum`.
    static func height(of bar: Int, at time: TimeInterval) -> Double {
        guard time > 0 else { return minimum }
        let index = Double(bar)
        let fast = sin(time * .pi * 2 * (2.1 + 0.37 * index) + index * 2.4)
        let slow = sin(time * .pi * 2 * (1.3 + 0.23 * index) + index * 1.7 + 1)
        let level = 0.5 + 0.3 * fast + 0.2 * slow
        let rise = min(time / rampDuration, 1)
        return minimum + (maximum - minimum) * level * rise * (2 - rise)
    }

    /// The short still bars of a paused mark.
    static func pausedHeights(count: Int) -> [Double] {
        Array(repeating: minimum, count: barCount(count))
    }

    /// The still bars of a playing mark with Reduce Motion on.
    static func stillHeights(count: Int) -> [Double] {
        (0..<barCount(count)).map { stillPattern[$0 % stillPattern.count] }
    }
}

/// The small equalizer mark that sits next to the track that is playing.
///
/// Three to five thin bars bounce out of step while `isPlaying` is true and settle into short
/// still bars when it turns false. The mark is as tall as a symbol in the current font, so set
/// its size with `font(_:)` and `imageScale(_:)`, and it fills its bars with the tint. A paused
/// mark stops its timeline, so idle rows cost nothing. With Reduce Motion on, a playing mark shows
/// still bars of different heights. VoiceOver skips the mark unless it has a `label`.
struct NowPlayingBars: View {
    /// Whether the bars bounce. They rise over 0.3 seconds and settle over 0.3 seconds.
    var isPlaying: Bool
    /// How many bars the mark draws, from three to five. Other values are clamped.
    var barCount = 4
    /// What VoiceOver reads for the mark. Leave it `nil` when the text next to it already says what plays.
    var label: LocalizedStringResource?

    @State private var startedAt: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let settle = 0.3

    var body: some View {
        let isPlaying = isPlaying
        let reduceMotion = reduceMotion
        let count = NowPlayingBarsLogic.barCount(barCount)
        let startedAt = startedAt

        Image(systemName: "square.fill")
            .hidden()
            .overlay {
                GeometryReader { proxy in
                    TimelineView(.animation(paused: !isPlaying || reduceMotion)) { context in
                        let time = startedAt.map { context.date.timeIntervalSince($0) } ?? 0
                        let heights = if !isPlaying {
                            NowPlayingBarsLogic.pausedHeights(count: count)
                        } else if reduceMotion {
                            NowPlayingBarsLogic.stillHeights(count: count)
                        } else {
                            (0..<count).map { NowPlayingBarsLogic.height(of: $0, at: time) }
                        }
                        bars(heights, in: proxy.size)
                    }
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: settle), value: isPlaying)
            .onChange(of: isPlaying, initial: true) {
                self.startedAt = isPlaying ? .now : nil
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label.map { Text($0) } ?? Text(verbatim: ""))
            .accessibilityHidden(label == nil)
    }

    private func bars(_ heights: [Double], in size: CGSize) -> some View {
        let width = size.width / Double(heights.count * 2 - 1)
        return HStack(alignment: .bottom, spacing: width) {
            ForEach(heights.indices, id: \.self) { index in
                Capsule()
                    .fill(.tint)
                    .frame(width: width, height: max(size.height * heights[index], width))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .bottom)
    }
}

// MARK: - Demo

struct NowPlayingBarsDemo: View {
    private struct Track {
        let title: String
        let artist: String
        let seconds: Int
        let colors: [Color]
        let symbol: String
    }

    private static let tracks = [
        Track(title: "Midnight Drive", artist: "The Night Owls", seconds: 214, colors: [.indigo, .purple], symbol: "moon.stars.fill"),
        Track(title: "Paper Planes", artist: "Juniper Lane", seconds: 187, colors: [.orange, .pink], symbol: "paperplane.fill"),
        Track(title: "Slow Tides", artist: "Harbor Lights", seconds: 251, colors: [.teal, .blue], symbol: "water.waves"),
        Track(title: "Golden Hour", artist: "Mira Solis", seconds: 199, colors: [.yellow, .orange], symbol: "sun.max.fill"),
        Track(title: "Neon Rain", artist: "Static Bloom", seconds: 232, colors: [.pink, .purple], symbol: "cloud.rain.fill"),
        Track(title: "Open Road", artist: "Juniper Lane", seconds: 176, colors: [.green, .teal], symbol: "road.lanes"),
        Track(title: "First Light", artist: "Harbor Lights", seconds: 243, colors: [.mint, .cyan], symbol: "sunrise.fill"),
    ]

    @State private var current = 0
    @State private var isPlaying = true
    @ScaledMetric(relativeTo: .body) private var artSize = 48.0

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Text("Late Night Mix")
                    .font(.largeTitle.bold())
                Text("Playlist · Updated today")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 12)

                ForEach(Self.tracks.indices, id: \.self) { index in
                    row(index)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
        }
        .safeAreaInset(edge: .bottom) { miniPlayer }
        .tint(.pink)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if step % 3 == 1 {
                    isPlaying = false
                } else {
                    play((current + 1) % Self.tracks.count)
                }
                step += 1
            }
        }
    }

    private func row(_ index: Int) -> some View {
        let track = Self.tracks[index]
        let isCurrent = index == current

        return Button {
            if isCurrent {
                isPlaying.toggle()
            } else {
                play(index)
            }
        } label: {
            HStack(spacing: 14) {
                art(track, size: min(artSize, 64))

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.body.weight(isCurrent ? .semibold : .regular))
                        .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    Text(track.artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                if isCurrent {
                    NowPlayingBars(isPlaying: isPlaying)
                        .font(.title3)
                        .imageScale(.large)
                } else {
                    Text(Duration.seconds(track.seconds).formatted(.time(pattern: .minuteSecond)))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 8)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityValue(isCurrent ? (isPlaying ? Text("Playing") : Text("Paused")) : Text(verbatim: ""))
    }

    private var miniPlayer: some View {
        let track = Self.tracks[current]

        return HStack(spacing: 12) {
            art(track, size: min(artSize, 56) * 0.85)

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.subheadline.weight(.semibold))
                HStack(spacing: 6) {
                    NowPlayingBars(isPlaying: isPlaying, barCount: 3)
                        .font(.caption)
                    Text(track.artist)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 4)

            Button {
                isPlaying.toggle()
            } label: {
                Label(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill")
                    .contentTransition(.symbolEffect(.replace))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }

            Button {
                play((current + 1) % Self.tracks.count)
            } label: {
                Label("Next track", systemImage: "forward.fill")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
        }
        .labelStyle(.iconOnly)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .font(.title3)
        .foregroundStyle(.primary)
        .padding(10)
        .background(.regularMaterial, in: .rect(cornerRadius: 20))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private func play(_ index: Int) {
        current = index
        isPlaying = true
    }

    private func art(_ track: Track, size: CGFloat) -> some View {
        LinearGradient(colors: track.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                Image(systemName: track.symbol)
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: size * 0.2))
            .accessibilityHidden(true)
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
    NowPlayingBarsDemo()
}
