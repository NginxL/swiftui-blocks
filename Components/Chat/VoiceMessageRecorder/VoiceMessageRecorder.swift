// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// The microphone of a chat composer, which records a voice message while it is held.
///
/// Holding the microphone starts a recording: a timer and a live waveform take the place of
/// the content, with a hint to slide toward the leading side to cancel and a lock above.
/// Sliding past the cancel distance drops the recording in a bin, sliding up past the lock
/// distance keeps it going hands-free with delete, stop and send buttons, and letting go sends
/// it. When a drag passes both, the one it passed further wins. A press shorter than a second
/// sends nothing and shows how to record instead.
///
/// There is no microphone here: the levels are simulated, and a recorder of your own can feed
/// its meter through `level`. VoiceOver starts a locked recording with a double tap, since
/// holding and sliding is awkward there. With Reduce Motion the bin becomes a crossfade and
/// nothing pulses. In a right-to-left layout the cancel slide goes to the right and the
/// waveform grows from the right.
struct VoiceMessageRecorder<Content: View>: View {
    private let tint: Color
    private let cancelDistance: CGFloat
    private let lockDistance: CGFloat
    private let onSend: (VoiceMessageRecorderRecording) -> Void
    private let level: (Duration) -> Double
    private let content: Content

    @State private var session = VoiceMessageRecorderSession()
    @State private var drag = VoiceMessageRecorderOffset(leading: 0, up: 0)
    @State private var isHolding = false
    @State private var startedAt = ContinuousClock.now
    @GestureState private var isPressing = false
    @AccessibilityFocusState private var isSendFocused: Bool
    @ScaledMetric(relativeTo: .title3) private var scaledButtonSize = 44.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let sampleInterval = Duration.milliseconds(100)
    private let resetDelay = Duration.milliseconds(1_300)
    private let barInset: CGFloat = 4

    /// Creates the microphone of a composer, next to the content it replaces while recording.
    ///
    /// - Parameters:
    ///   - tint: The fill of the microphone while recording and of the send button. Their
    ///     symbols take white or black from it.
    ///   - cancelDistance: How far, in points, the finger slides toward the leading side to
    ///     cancel.
    ///   - lockDistance: How far, in points, the finger slides up to lock the recording.
    ///   - onSend: Called with the recording when it is sent.
    ///   - level: The loudness at a moment of the recording, from 0 to 1, read ten times a
    ///     second. It simulates a voice by default.
    ///   - content: What sits beside the microphone while it is idle, usually the text field.
    init(
        tint: Color = .blue,
        cancelDistance: CGFloat = 120,
        lockDistance: CGFloat = 80,
        onSend: @escaping (VoiceMessageRecorderRecording) -> Void,
        level: @escaping (Duration) -> Double = VoiceMessageRecorderLogic.simulatedLevel,
        @ViewBuilder content: () -> Content
    ) {
        self.tint = tint
        self.cancelDistance = cancelDistance
        self.lockDistance = lockDistance
        self.onSend = onSend
        self.level = level
        self.content = content()
    }

    private var buttonSize: CGFloat { min(scaledButtonSize, 56) }
    private var forward: CGFloat { layoutDirection == .rightToLeft ? -1 : 1 }
    private var isRecording: Bool { session.phase == .recording }
    private var timeLabel: String { VoiceMessageRecorderLogic.timeLabel(for: session.duration, locale: locale) }
    private var spokenDuration: String { session.duration.formatted(.units(allowed: [.minutes, .seconds], width: .wide)) }

    var body: some View {
        HStack(spacing: 8) {
            ZStack(alignment: .leading) {
                content
                    .opacity(session.phase == .idle ? 1 : 0)
                    .allowsHitTesting(session.phase == .idle)
                    .accessibilityHidden(session.phase != .idle)

                switch session.phase {
                case .recording: recordingBar.transition(barTransition)
                case .locked: lockedBar.transition(barTransition)
                case .cancelled: cancelledBar.transition(.opacity)
                case .idle, .sent: EmptyView()
                }
            }
            .frame(maxWidth: .infinity, minHeight: buttonSize)

            microphone
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .snappy, value: session.phase)
        .sensoryFeedback(trigger: session.phase) { _, phase in
            switch phase {
            case .recording: .impact(weight: .medium)
            case .locked: .impact(flexibility: .rigid)
            case .cancelled: .warning
            case .sent: .success
            case .idle: nil
            }
        }
        .task(id: session.isCapturing) {
            while session.isCapturing {
                try? await Task.sleep(for: sampleInterval)
                guard !Task.isCancelled else { return }
                let elapsed = ContinuousClock.now - startedAt
                session.record(level: level(elapsed), at: elapsed)
            }
        }
        .task(id: session.phase) {
            switch session.phase {
            case .sent:
                AccessibilityNotification.Announcement(String(localized: "Voice message sent")).post()
                session.reset()
            case .cancelled:
                try? await Task.sleep(for: resetDelay)
                guard !Task.isCancelled else { return }
                session.reset()
            case .idle, .recording, .locked:
                break
            }
        }
    }

    // MARK: - Microphone

    private var microphone: some View {
        let cancelProgress = VoiceMessageRecorderLogic.progress(drag.leading, over: cancelDistance)

        return Image(systemName: "mic.fill")
            .font(.title3)
            .foregroundStyle(isRecording ? AnyShapeStyle(VoiceMessageRecorderContrastingForeground(background: tint)) : AnyShapeStyle(tint))
            .frame(width: buttonSize, height: buttonSize)
            .background {
                Circle()
                    .fill(tint)
                    .scaleEffect(isRecording || reduceMotion ? 1.7 : 0.5)
                    .opacity(isRecording ? 1 - cancelProgress / 2 : 0)
            }
            .scaleEffect(isRecording && !reduceMotion ? 1.15 : 1)
            .offset(x: -drag.leading, y: -drag.up)
            .opacity(session.phase == .locked ? 0 : 1)
            .contentShape(.circle)
            .gesture(hold)
            .accessibilityElement()
            .accessibilityLabel("Record voice message")
            .accessibilityHint("Starts a hands-free recording.")
            .accessibilityAddTraits(.isButton)
            .accessibilityHidden(session.phase != .idle)
            .accessibilityAction {
                startedAt = .now
                session.startLocked()
                isSendFocused = true
            }
            .overlay(alignment: .top) {
                if isRecording {
                    lockPill.transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .overlay {
                if session.phase == .locked {
                    sendButton
                }
            }
            .onChange(of: isPressing) { _, pressing in
                guard !pressing else { return }
                isHolding = false
                withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.3)) {
                    drag = VoiceMessageRecorderOffset(leading: 0, up: 0)
                }
                if let recording = session.release() {
                    onSend(recording)
                }
            }
    }

    private var hold: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($isPressing) { _, state, _ in state = true }
            .onChanged { value in
                if !isHolding {
                    isHolding = true
                    guard session.phase == .idle || session.phase == .cancelled else { return }
                    startedAt = .now
                    session.press()
                }
                guard isRecording else { return }

                let leading = -value.translation.width * forward
                let up = -value.translation.height
                let slide = VoiceMessageRecorderLogic.slide(leading: leading, up: up, cancelDistance: cancelDistance, lockDistance: lockDistance)
                guard slide == .none else {
                    session.slide(slide)
                    withAnimation(reduceMotion ? nil : .snappy) {
                        drag = VoiceMessageRecorderOffset(leading: 0, up: 0)
                    }
                    return
                }
                drag = VoiceMessageRecorderLogic.offset(leading: leading, up: up, cancelDistance: cancelDistance, lockDistance: lockDistance)
            }
    }

    private var lockPill: some View {
        let lockProgress = VoiceMessageRecorderLogic.progress(drag.up, over: lockDistance)

        return VStack(spacing: 6) {
            Image(systemName: lockProgress > 0.6 ? "lock.fill" : "lock.open.fill")
                .contentTransition(.symbolEffect(.replace))
            Image(systemName: "chevron.up")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .symbolEffect(.pulse, isActive: !reduceMotion)
        }
        .font(.body)
        .padding(.vertical, 12)
        .padding(.horizontal, 10)
        .background(.regularMaterial, in: .capsule)
        .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
        .fixedSize()
        .frame(height: 0, alignment: .bottom)
        .offset(y: -30 - drag.up / 2)
        .opacity(1 - VoiceMessageRecorderLogic.progress(drag.leading, over: cancelDistance))
        .accessibilityHidden(true)
    }

    private var sendButton: some View {
        Button {
            if let recording = session.send() {
                onSend(recording)
            }
        } label: {
            Image(systemName: "arrow.up")
                .font(.title3.weight(.bold))
                .foregroundStyle(VoiceMessageRecorderContrastingForeground(background: tint))
                .frame(width: buttonSize, height: buttonSize)
                .background(tint, in: .circle)
        }
        .accessibilityLabel("Send voice message")
        .accessibilityFocused($isSendFocused)
        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
    }

    // MARK: - Bars

    private var barTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity)
    }

    private var recordingBar: some View {
        let cancelProgress = VoiceMessageRecorderLogic.progress(drag.leading, over: cancelDistance)

        return HStack(spacing: 10) {
            clock

            VoiceMessageRecorderWaveform(levels: session.levels, showsLatest: true)
                .foregroundStyle(.secondary)
                .frame(minWidth: 0, maxWidth: .infinity)
                .frame(height: 24)
                .opacity(1 - cancelProgress)

            ViewThatFits(in: .horizontal) {
                Label("Slide to cancel", systemImage: "chevron.backward")
                Image(systemName: "chevron.backward")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .layoutPriority(1)
            .offset(x: -drag.leading)
            .opacity(1 - cancelProgress * 0.8)
            .accessibilityHidden(true)
        }
        .padding(.leading, barInset)
        .padding(.trailing, 20)
        .frame(minHeight: buttonSize)
    }

    private var lockedBar: some View {
        HStack(spacing: 8) {
            Button("Delete recording", systemImage: "trash") {
                session.delete()
            }
            .labelStyle(.iconOnly)
            .font(.title3)
            .foregroundStyle(.red)
            .frame(width: buttonSize, height: buttonSize)
            .contentShape(.rect)

            HStack(spacing: 10) {
                clock

                VoiceMessageRecorderWaveform(levels: session.levels, showsLatest: session.isCapturing)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .frame(height: 24)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: buttonSize)
            .background(.fill.tertiary, in: .capsule)

            if session.isCapturing {
                Button("Stop recording", systemImage: "stop.circle") {
                    session.stop()
                }
                .labelStyle(.iconOnly)
                .font(.title2)
                .foregroundStyle(.red)
                .frame(width: buttonSize, height: buttonSize)
                .contentShape(.rect)
                .transition(.opacity)
            }
        }
    }

    private var clock: some View {
        HStack(spacing: 6) {
            if !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: "mic.fill")
                    .foregroundStyle(.red)
                    .symbolEffect(.pulse, isActive: session.isCapturing && !reduceMotion)
            }

            Text(timeLabel)
                .monospacedDigit()
        }
        .font(.body)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(session.isCapturing ? "Recording" : "Recorded")
        .accessibilityValue(spokenDuration)
    }

    @ViewBuilder private var cancelledBar: some View {
        if session.wasTooShort {
            Text("Hold to record, release to send")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.leading, barInset)
        } else if reduceMotion {
            Image(systemName: "trash")
                .font(.title3)
                .foregroundStyle(.secondary)
                .padding(.leading, barInset)
                .accessibilityLabel("Recording deleted")
        } else {
            VoiceMessageRecorderBin()
                .padding(.leading, barInset)
                .accessibilityLabel("Recording deleted")
        }
    }
}

/// The bin a cancelled recording falls into: the microphone jumps up and drops in, and the bin
/// sinks away with it.
private struct VoiceMessageRecorderBin: View {
    private struct Frame {
        var micY: CGFloat = 0
        var micAngle = Angle.zero
        var micScale: CGFloat = 1
        var binY = VoiceMessageRecorderBin.drop
        var binScale: CGFloat = 1
    }

    nonisolated private static let drop: CGFloat = 44
    private let flight = 0.3
    @State private var isDropping = false

    var body: some View {
        KeyframeAnimator(initialValue: Frame(), trigger: isDropping) { frame in
            ZStack {
                Image(systemName: "trash.fill")
                    .foregroundStyle(.secondary)
                    .scaleEffect(x: frame.binScale, y: 2 - frame.binScale, anchor: .bottom)
                    .offset(y: frame.binY)
                    .opacity(1 - frame.binY / Self.drop)

                Image(systemName: "mic.fill")
                    .foregroundStyle(.red)
                    .scaleEffect(frame.micScale)
                    .rotationEffect(frame.micAngle)
                    .offset(y: frame.micY)
            }
            .font(.title3)
        } keyframes: { _ in
            KeyframeTrack(\.micY) {
                CubicKeyframe(-56, duration: flight)
                CubicKeyframe(-56, duration: 0.1)
                CubicKeyframe(0, duration: flight)
            }
            KeyframeTrack(\.micAngle) {
                CubicKeyframe(.degrees(180), duration: flight)
                CubicKeyframe(.degrees(180), duration: flight)
            }
            KeyframeTrack(\.micScale) {
                LinearKeyframe(1, duration: 0.55)
                LinearKeyframe(0, duration: 0.15)
            }
            KeyframeTrack(\.binY) {
                LinearKeyframe(Self.drop, duration: 0.2)
                SpringKeyframe(0, duration: 0.25, spring: .bouncy)
                LinearKeyframe(0, duration: 0.4)
                CubicKeyframe(Self.drop, duration: flight)
            }
            KeyframeTrack(\.binScale) {
                LinearKeyframe(1, duration: 0.7)
                CubicKeyframe(1.2, duration: 0.08)
                SpringKeyframe(1, duration: 0.25)
            }
        }
        .onAppear { isDropping = true }
    }
}

/// A voice message: how long it lasts and how loud it was over time.
nonisolated struct VoiceMessageRecorderRecording: Equatable, Sendable {
    /// How long the recording lasts.
    let duration: Duration
    /// The loudness of each tenth of a second, from 0 to 1.
    let levels: [Double]
}

/// The bars of a voice message, each from 0 to 1, drawn in the current foreground style.
///
/// Time runs in the direction of reading, so in a right-to-left layout the first bar is on the
/// right. Give it a height: the bars are centered and the tallest fills it.
struct VoiceMessageRecorderWaveform: View {
    /// The loudness over time, each from 0 to 1.
    let levels: [Double]
    /// Whether to draw only the latest levels that fit, one bar each, as while recording.
    /// Otherwise every level is averaged into the bars that fit the width.
    var showsLatest = false
    /// The width of each bar in points, also the gap between two bars.
    var barWidth: CGFloat = 3

    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        let levels = levels
        let showsLatest = showsLatest
        let barWidth = max(barWidth, 1)
        let mirrored = layoutDirection == .rightToLeft

        Canvas { context, size in
            let count = Int(size.width / (barWidth * 2))
            let bars = showsLatest ? Array(levels.suffix(count)) : VoiceMessageRecorderLogic.bars(from: levels, count: count)
            for (index, bar) in bars.enumerated() {
                let height = max(barWidth, size.height * bar)
                let offset = CGFloat(index) * barWidth * 2
                let x = mirrored ? size.width - offset - barWidth : offset
                let rect = CGRect(x: x, y: (size.height - height) / 2, width: barWidth, height: height)
                context.fill(Capsule().path(in: rect), with: .style(.foreground))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A step of the recording.
nonisolated enum VoiceMessageRecorderPhase: Equatable {
    case idle, recording, locked, cancelled, sent
}

/// What a slide of the finger does to a recording.
nonisolated enum VoiceMessageRecorderSlide: Equatable {
    case none, cancel, lock
}

/// How far the finger has gone toward each action, in points. Only one of them is ever set.
nonisolated struct VoiceMessageRecorderOffset: Equatable {
    var leading: CGFloat
    var up: CGFloat
}

/// The state machine of a recording: idle, recording while held, locked hands-free, then
/// cancelled or sent, and back to idle once reset.
nonisolated struct VoiceMessageRecorderSession: Equatable {
    /// The shortest recording that can be sent.
    static let minimumDuration = Duration.seconds(1)

    private(set) var phase = VoiceMessageRecorderPhase.idle
    private(set) var duration = Duration.zero
    private(set) var levels: [Double] = []
    private(set) var isStopped = false
    /// Whether the recording was cancelled for ending before ``minimumDuration``.
    private(set) var wasTooShort = false

    /// Whether the timer runs and levels are taken: while recording or locked, until stopped.
    var isCapturing: Bool {
        (phase == .recording || phase == .locked) && !isStopped
    }

    /// Starts a held recording, also over the bin or the hint of a cancelled one.
    mutating func press() {
        guard phase == .idle || phase == .cancelled else { return }
        self = VoiceMessageRecorderSession()
        phase = .recording
    }

    mutating func startLocked() {
        guard phase == .idle else { return }
        phase = .locked
    }

    mutating func record(level: Double, at elapsed: Duration) {
        guard isCapturing else { return }
        levels.append(level.isFinite ? min(max(level, 0), 1) : 0)
        duration = max(duration, elapsed)
    }

    mutating func slide(_ slide: VoiceMessageRecorderSlide) {
        guard phase == .recording else { return }
        switch slide {
        case .cancel: phase = .cancelled
        case .lock: phase = .locked
        case .none: break
        }
    }

    /// Lets go of a held recording: it is sent, or cancelled when it is too short.
    mutating func release() -> VoiceMessageRecorderRecording? {
        guard phase == .recording else { return nil }
        return finish()
    }

    mutating func stop() {
        guard phase == .locked else { return }
        isStopped = true
    }

    /// Sends a locked recording, or cancels it when it is too short.
    mutating func send() -> VoiceMessageRecorderRecording? {
        guard phase == .locked else { return nil }
        return finish()
    }

    mutating func delete() {
        guard phase == .recording || phase == .locked else { return }
        phase = .cancelled
    }

    mutating func reset() {
        guard phase == .cancelled || phase == .sent else { return }
        self = VoiceMessageRecorderSession()
    }

    private mutating func finish() -> VoiceMessageRecorderRecording? {
        guard duration >= Self.minimumDuration else {
            phase = .cancelled
            wasTooShort = true
            return nil
        }
        phase = .sent
        return VoiceMessageRecorderRecording(duration: duration, levels: levels)
    }
}

/// The decisions of a ``VoiceMessageRecorder`` that do not need a view.
nonisolated enum VoiceMessageRecorderLogic {
    /// How far `distance` has gone toward `threshold`, from 0 to 1.
    static func progress(_ distance: CGFloat, over threshold: CGFloat) -> CGFloat {
        guard threshold > 0, distance.isFinite else { return 0 }
        return min(max(distance / threshold, 0), 1)
    }

    /// What a slide does once it passes a threshold. When it passes both, the one it passed
    /// further wins, and a tie cancels.
    static func slide(leading: CGFloat, up: CGFloat, cancelDistance: CGFloat, lockDistance: CGFloat) -> VoiceMessageRecorderSlide {
        guard cancelDistance > 0, lockDistance > 0 else { return .none }
        let cancel = leading / cancelDistance
        let lock = up / lockDistance
        guard max(cancel, lock) >= 1 else { return .none }
        return cancel >= lock ? .cancel : .lock
    }

    /// Where the microphone follows the finger: along the slide that has gone further, and
    /// never toward the trailing side or down.
    static func offset(leading: CGFloat, up: CGFloat, cancelDistance: CGFloat, lockDistance: CGFloat) -> VoiceMessageRecorderOffset {
        let cancel = progress(leading, over: cancelDistance)
        let lock = progress(up, over: lockDistance)
        if cancel == 0, lock == 0 { return VoiceMessageRecorderOffset(leading: 0, up: 0) }
        return cancel >= lock
            ? VoiceMessageRecorderOffset(leading: max(leading, 0), up: 0)
            : VoiceMessageRecorderOffset(leading: 0, up: max(up, 0))
    }

    /// The timer of a recording in whole minutes and seconds, like `1:05`, never rounded up.
    static func timeLabel(for duration: Duration, locale: Locale) -> String {
        max(duration, .zero).formatted(
            .time(pattern: .minuteSecond(padMinuteToLength: 1, roundFractionalSeconds: .down)).locale(locale)
        )
    }

    /// A made-up loudness that rises and falls like speech, from 0 to 1.
    static func simulatedLevel(at elapsed: Duration) -> Double {
        let time = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        let hash = sin(time * 129.898) * 43_758.5453
        let noise = abs(hash - hash.rounded(.towardZero))
        let phrases = 0.35 + 0.65 * abs(sin(time * 1.9))
        return min(max(0.08 + 0.92 * phrases * (0.3 + 0.7 * noise), 0), 1)
    }

    /// Averages the levels into `count` bars, repeating levels when there are fewer of them.
    static func bars(from levels: [Double], count: Int) -> [Double] {
        guard count > 0, !levels.isEmpty else { return [] }
        return (0..<count).map { index in
            let start = index * levels.count / count
            let end = max((index + 1) * levels.count / count, start + 1)
            let bucket = levels[start..<min(end, levels.count)]
            return bucket.reduce(0, +) / Double(bucket.count)
        }
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct VoiceMessageRecorderContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct VoiceMessageRecorderDemo: View {
    private struct Message: Identifiable {
        let id: Int
        var text: String?
        var voice: VoiceMessageRecorderRecording?
        let isOutgoing: Bool
    }

    @State private var messages = [
        Message(id: 1, text: "Dinner at ours tonight?", isOutgoing: false),
        Message(id: 2, text: "Yes please! I'll stop by the market on the way.", isOutgoing: true),
        Message(id: 3, text: "Are you there yet?", isOutgoing: false),
        Message(id: 4, text: "Just got here. What do we need?", isOutgoing: true),
        Message(
            id: 5,
            voice: VoiceMessageRecorderRecording(
                duration: .seconds(9),
                levels: (0..<90).map { VoiceMessageRecorderLogic.simulatedLevel(at: .milliseconds(2_000 + $0 * 100)) }
            ),
            isOutgoing: false
        ),
        Message(id: 6, text: "Too long to type, sorry!", isOutgoing: false),
    ]
    @State private var draft = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("M")
                    .font(.headline)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing), in: .circle)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Maya")
                        .font(.headline)
                    Text("online")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.bar)

            ScrollView {
                LazyVStack(spacing: 8) {
                    Text("Today")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 4)

                    ForEach(messages) { message in
                        bubble(message)
                            .frame(maxWidth: .infinity, alignment: message.isOutgoing ? .trailing : .leading)
                    }
                }
                .padding(16)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)

            VoiceMessageRecorder { recording in
                messages.append(Message(id: messages.count + 1, voice: recording, isOutgoing: true))
            } content: {
                TextField("Message", text: $draft)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: .secondarySystemBackground), in: .capsule)
                    .onSubmit {
                        guard !draft.isEmpty else { return }
                        messages.append(Message(id: messages.count + 1, text: draft, isOutgoing: true))
                        draft = ""
                    }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.bar)
        }
    }

    @ViewBuilder private func bubble(_ message: Message) -> some View {
        Group {
            if let voice = message.voice {
                HStack(spacing: 10) {
                    Image(systemName: "waveform")
                        .font(.body.weight(.semibold))
                        .accessibilityHidden(true)

                    VoiceMessageRecorderWaveform(levels: voice.levels)
                        .frame(minWidth: 60, maxWidth: 140)
                        .frame(height: 26)

                    Text(VoiceMessageRecorderLogic.timeLabel(for: voice.duration, locale: .current))
                        .font(.footnote)
                        .monospacedDigit()
                        .fixedSize()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Voice message")
                .accessibilityValue(voice.duration.formatted(.units(allowed: [.minutes, .seconds], width: .wide)))
            } else if let text = message.text {
                Text(text)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .foregroundStyle(message.isOutgoing ? .white : .primary)
        .background(message.isOutgoing ? Color.blue : Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 18))
        .frame(maxWidth: 300, alignment: message.isOutgoing ? .trailing : .leading)
    }
}

#Preview {
    VoiceMessageRecorderDemo()
}
