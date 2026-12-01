// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A chapter of a video: its title and the time it starts at.
nonisolated struct ChapteredSeekBarChapter: Identifiable, Equatable, Sendable {
    let id = UUID()
    /// The name shown under the bar and in the bubble while scrubbing.
    var title: String
    /// When the chapter starts, in seconds from the beginning of the video.
    var start: TimeInterval

    /// Creates a chapter with its title and the second it starts at.
    init(_ title: String, start: TimeInterval) {
        self.title = title
        self.start = start
    }
}

/// The stretch of the video one chapter covers, from its start to the start of the next.
nonisolated struct ChapteredSeekBarSpan: Equatable, Sendable {
    var title: String
    var start: TimeInterval
    var end: TimeInterval

    var length: TimeInterval { end - start }
}

nonisolated enum ChapteredSeekBarLogic {
    /// The chapters sorted, each running to the start of the next and the last to `duration`.
    ///
    /// The first one starts at zero. A chapter that starts with another one, at or after the end, or
    /// at a time that is not a number is left out, and no chapters at all give one untitled span.
    static func spans(of chapters: [ChapteredSeekBarChapter], duration: TimeInterval) -> [ChapteredSeekBarSpan] {
        guard duration.isFinite, duration > 0 else { return [] }

        let sorted = chapters.enumerated()
            .filter { $0.element.start.isFinite && $0.element.start < duration }
            .sorted { ($0.element.start, $0.offset) < ($1.element.start, $1.offset) }
            .map(\.element)

        var kept: [(title: String, start: TimeInterval)] = []
        for chapter in sorted {
            let start = kept.isEmpty ? 0 : chapter.start
            if let last = kept.last, start <= last.start { continue }
            kept.append((chapter.title, start))
        }
        guard !kept.isEmpty else { return [ChapteredSeekBarSpan(title: "", start: 0, end: duration)] }

        return kept.indices.map { index in
            let end = index + 1 < kept.count ? kept[index + 1].start : duration
            return ChapteredSeekBarSpan(title: kept[index].title, start: kept[index].start, end: end)
        }
    }

    /// The index of the span `time` falls in. A time on a start belongs to the chapter that starts there.
    static func index(at time: TimeInterval, in spans: [ChapteredSeekBarSpan]) -> Int? {
        guard !spans.isEmpty else { return nil }
        guard time.isFinite else { return 0 }
        return spans.lastIndex { $0.start <= time } ?? 0
    }

    /// The width of each segment, in proportion to its chapter, once the gaps between them are taken out.
    static func widths(of spans: [ChapteredSeekBarSpan], width: CGFloat, gap: CGFloat) -> [CGFloat] {
        guard let total = spans.last?.end, total > 0, width.isFinite else { return [] }
        let available = max(width - max(gap, 0) * CGFloat(spans.count - 1), 0)
        return spans.map { available * CGFloat($0.length) / CGFloat(total) }
    }

    /// The time at `x` points from the leading edge. A point in a gap is the start of the next chapter.
    static func time(forX x: CGFloat, widths: [CGFloat], gap: CGFloat, in spans: [ChapteredSeekBarSpan]) -> TimeInterval {
        guard let last = spans.last, widths.count == spans.count, x.isFinite else { return 0 }
        var edge: CGFloat = 0
        for (span, width) in zip(spans, widths) {
            if x < edge + width {
                let fraction = width > 0 ? min(max((x - edge) / width, 0), 1) : 0
                return span.start + Double(fraction) * span.length
            }
            edge += width + max(gap, 0)
            if x < edge { return span.end }
        }
        return last.end
    }

    /// How far `time` sits from the leading edge, in points.
    static func x(forTime time: TimeInterval, widths: [CGFloat], gap: CGFloat, in spans: [ChapteredSeekBarSpan]) -> CGFloat {
        guard let index = index(at: time, in: spans), widths.count == spans.count else { return 0 }
        let edge = widths[..<index].reduce(0, +) + max(gap, 0) * CGFloat(index)
        return edge + widths[index] * CGFloat(fill(of: spans[index], at: time))
    }

    /// How much of `span` has been played at `time`, from 0 to 1.
    static func fill(of span: ChapteredSeekBarSpan, at time: TimeInterval) -> Double {
        guard span.length > 0, time.isFinite else { return 0 }
        return min(max((time - span.start) / span.length, 0), 1)
    }

    /// The start of the chapter after the one playing at `time`, or `nil` in the last chapter.
    static func nextChapterStart(after time: TimeInterval, in spans: [ChapteredSeekBarSpan]) -> TimeInterval? {
        guard let index = index(at: time, in: spans), index + 1 < spans.count else { return nil }
        return spans[index + 1].start
    }

    /// The start of the chapter before the one playing at `time`, or zero in the first chapter.
    static func previousChapterStart(before time: TimeInterval, in spans: [ChapteredSeekBarSpan]) -> TimeInterval {
        guard let index = index(at: time, in: spans) else { return 0 }
        return spans[max(index - 1, 0)].start
    }

    /// `time` kept between zero and `duration`.
    static func clamped(_ time: TimeInterval, duration: TimeInterval) -> TimeInterval {
        guard time.isFinite, duration.isFinite else { return 0 }
        return min(max(time, 0), max(duration, 0))
    }
}

/// A seek bar split into chapters, that names the chapter under the thumb while scrubbing.
///
/// The track is one segment per chapter, as long as the chapter, with a small gap between them and
/// the played part filled. While scrubbing, the segment under the thumb grows taller, a bubble above
/// shows the time and the chapter, and crossing into another chapter gives a light haptic. Releasing
/// seeks. Under the bar sit the title of the current chapter, the elapsed time and the remaining time.
///
/// The bar follows the layout direction. VoiceOver reads it as one adjustable element that moves by
/// `accessibilityStep`, with actions for the next and the previous chapter. With Reduce Motion on,
/// the segment and the thumb keep their size.
struct ChapteredSeekBar: View {
    /// The playback position in seconds. The bar writes it when a scrub is released and on each VoiceOver step.
    @Binding var currentTime: TimeInterval
    /// The length of the video in seconds.
    let duration: TimeInterval
    /// The chapters, in any order. The first one is drawn from zero, whatever its start.
    let chapters: [ChapteredSeekBarChapter]
    /// The color of the played part and of the thumb. The part still to play is a faint shade of it.
    var tint: Color = .primary
    /// The space between two segments, in points.
    var gap: CGFloat = 3
    /// How many seconds one VoiceOver swipe up or down moves.
    var accessibilityStep: TimeInterval = 10

    private let trackHeight: CGFloat = 4
    private let scrubbingHeight: CGFloat = 10
    private let thumbSize: CGFloat = 12
    private let touchHeight: CGFloat = 44

    @State private var width: CGFloat = 0
    @State private var bubbleWidth: CGFloat = 0
    @GestureState private var scrubTime: TimeInterval?
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let spans = ChapteredSeekBarLogic.spans(of: chapters, duration: duration)
        let widths = ChapteredSeekBarLogic.widths(of: spans, width: width, gap: gap)
        let total = spans.last?.end ?? 0
        let time = ChapteredSeekBarLogic.clamped(scrubTime ?? currentTime, duration: total)
        let index = ChapteredSeekBarLogic.index(at: time, in: spans)
        let title = index.map { spans[$0].title } ?? ""
        let isScrubbing = scrubTime != nil

        VStack(spacing: 6) {
            track(spans: spans, widths: widths, time: time, index: index)
            labels(title: title, time: time, total: total)
        }
        // Without the parameter types, Swift 6.3 cannot type-check this chain in time.
        .sensoryFeedback(trigger: isScrubbing ? index : nil) { (old: Int?, new: Int?) in
            old != nil && new != nil && old != new ? .impact(weight: .light) : nil
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback position")
        .accessibilityValue(title.isEmpty
            ? "\(elapsedText(time, total: total)) of \(elapsedText(total, total: total))"
            : "\(elapsedText(time, total: total)) of \(elapsedText(total, total: total)), \(title)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: seek(to: currentTime + accessibilityStep, total: total)
            case .decrement: seek(to: currentTime - accessibilityStep, total: total)
            @unknown default: break
            }
        }
        .accessibilityAction(named: "Next chapter") {
            if let start = ChapteredSeekBarLogic.nextChapterStart(after: currentTime, in: spans) {
                seek(to: start, total: total)
            }
        }
        .accessibilityAction(named: "Previous chapter") {
            seek(to: ChapteredSeekBarLogic.previousChapterStart(before: currentTime, in: spans), total: total)
        }
    }

    // MARK: - Track

    private func track(spans: [ChapteredSeekBarSpan], widths: [CGFloat], time: TimeInterval, index: Int?) -> some View {
        let isScrubbing = scrubTime != nil
        let grows = isScrubbing && !reduceMotion
        let thumbX = ChapteredSeekBarLogic.x(forTime: time, widths: widths, gap: gap, in: spans)

        return ZStack(alignment: .leading) {
            HStack(spacing: gap) {
                ForEach(Array(zip(spans.indices, widths)), id: \.0) { item, segmentWidth in
                    segment(width: segmentWidth, fill: ChapteredSeekBarLogic.fill(of: spans[item], at: time), isTall: grows && item == index)
                }
            }

            Circle()
                .fill(tint)
                .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                .frame(width: thumbSize, height: thumbSize)
                .scaleEffect(grows ? 1.5 : 1)
                .offset(x: thumbX - thumbSize / 2)
                .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: grows)
        }
        .frame(maxWidth: .infinity, minHeight: touchHeight, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .contentShape(.rect)
        .gesture(drag(spans: spans, widths: widths))
        .overlay(alignment: .bottomLeading) {
            if isScrubbing, let index {
                bubble(title: spans[index].title, time: time, total: spans.last?.end ?? 0)
                    .offset(x: min(max(thumbX - bubbleWidth / 2, 0), max(width - bubbleWidth, 0)), y: -(touchHeight / 2 + thumbSize))
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: isScrubbing)
    }

    private func segment(width: CGFloat, fill: Double, isTall: Bool) -> some View {
        Rectangle()
            .fill(tint.opacity(0.3))
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(tint)
                    .frame(width: width * CGFloat(fill))
            }
            .frame(width: width, height: isTall ? scrubbingHeight : trackHeight)
            .clipShape(.capsule)
            .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: isTall)
    }

    private func bubble(title: String, time: TimeInterval, total: TimeInterval) -> some View {
        VStack(spacing: 2) {
            if !title.isEmpty {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            Text(elapsedText(time, total: total))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: .rect(cornerRadius: 10))
        .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.bottom, 4)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { bubbleWidth = $0 }
        .allowsHitTesting(false)
    }

    private func drag(spans: [ChapteredSeekBarSpan], widths: [CGFloat]) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($scrubTime) { value, state, _ in
                state = time(atLocation: value.location.x, spans: spans, widths: widths)
            }
            .onEnded { value in
                currentTime = time(atLocation: value.location.x, spans: spans, widths: widths)
            }
    }

    private func time(atLocation x: CGFloat, spans: [ChapteredSeekBarSpan], widths: [CGFloat]) -> TimeInterval {
        // The track is mirrored in a right-to-left layout and the gesture is not.
        let fromLeading = layoutDirection == .rightToLeft ? width - x : x
        return ChapteredSeekBarLogic.time(forX: fromLeading, widths: widths, gap: gap, in: spans)
    }

    // MARK: - Labels

    @ViewBuilder
    private func labels(title: String, time: TimeInterval, total: TimeInterval) -> some View {
        let elapsed = Text(elapsedText(time, total: total))
        let remaining = Text(remainingText(time, total: total))
        let chapter = Text(title).font(.footnote.weight(.semibold))

        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                chapter.lineLimit(2)
                HStack {
                    elapsed
                    Spacer()
                    remaining
                }
                .foregroundStyle(.secondary)
            }
            .font(.footnote.monospacedDigit())
        } else {
            HStack(spacing: 12) {
                elapsed.foregroundStyle(.secondary)
                chapter
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                remaining.foregroundStyle(.secondary)
            }
            .font(.footnote.monospacedDigit())
        }
    }

    private func elapsedText(_ seconds: TimeInterval, total: TimeInterval) -> String {
        Duration.seconds(seconds.rounded(.down)).formatted(.time(pattern: total >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }

    private func remainingText(_ seconds: TimeInterval, total: TimeInterval) -> String {
        let left = Duration.seconds(max(total - seconds, 0).rounded(.up))
        return "-" + left.formatted(.time(pattern: total >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }

    private func seek(to time: TimeInterval, total: TimeInterval) {
        currentTime = ChapteredSeekBarLogic.clamped(time, duration: total)
    }
}

// MARK: - Demo

struct ChapteredSeekBarDemo: View {
    private let duration: TimeInterval = 754
    private let chapters = [
        ChapteredSeekBarChapter("Welcome", start: 0),
        ChapteredSeekBarChapter("Choosing the Site", start: 72),
        ChapteredSeekBarChapter("Laying the Foundation", start: 210),
        ChapteredSeekBarChapter("Raising the Walls", start: 395),
        ChapteredSeekBarChapter("Final Touches", start: 610),
    ]

    @State private var currentTime: TimeInterval = 41
    @State private var isPlaying = true
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var spans: [ChapteredSeekBarSpan] {
        ChapteredSeekBarLogic.spans(of: chapters, duration: duration)
    }

    var body: some View {
        VStack(spacing: 16) {
            Spacer()

            video

            ChapteredSeekBar(currentTime: $currentTime, duration: duration, chapters: chapters)

            VStack(alignment: .leading, spacing: 4) {
                Text("Building a Cabin by the Lake")
                    .font(.title3.bold())
                Text("Workshop Diaries · Episode 4")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer()
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task(id: isPlaying) {
            guard isPlaying else { return }
            if currentTime >= duration { currentTime = 0 }
            while currentTime < duration {
                try? await Task.sleep(for: .seconds(0.25))
                guard !Task.isCancelled else { return }
                currentTime = min(currentTime + 0.25, duration)
            }
            isPlaying = false
        }
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.6))
                guard !Task.isCancelled, isAutoPlaying,
                      let next = ChapteredSeekBarLogic.nextChapterStart(after: currentTime, in: spans) else { return }
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.5)) { currentTime = next + 2 }
            }
        }
    }

    private var video: some View {
        let chapter = ChapteredSeekBarLogic.index(at: currentTime, in: spans) ?? 0

        return LinearGradient(colors: [.orange, .pink, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
            .hueRotation(.degrees(Double(chapter) * 20))
            .animation(reduceMotion ? nil : .smooth(duration: 0.6), value: chapter)
            .aspectRatio(16 / 9, contentMode: .fit)
            .clipShape(.rect(cornerRadius: 20))
            .overlay {
                Button {
                    isPlaying.toggle()
                } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.title)
                        .foregroundStyle(.white)
                        .frame(width: 64, height: 64)
                        .background(.black.opacity(0.3), in: .circle)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isPlaying ? "Pause" : "Play")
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
    ChapteredSeekBarDemo()
}
