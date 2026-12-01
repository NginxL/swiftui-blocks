// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A part of the cycle of a ``PomodoroTimerCard``.
nonisolated enum PomodoroTimerCardPhase: String, Codable, Sendable {
    case focus
    case shortBreak
    case longBreak

    /// The name of the phase, as the card shows it and VoiceOver reads it.
    var title: LocalizedStringResource {
        switch self {
        case .focus: "Focus"
        case .shortBreak: "Short break"
        case .longBreak: "Long break"
        }
    }

    var symbol: String {
        switch self {
        case .focus: "brain.head.profile"
        case .shortBreak: "cup.and.saucer.fill"
        case .longBreak: "sofa.fill"
        }
    }
}

/// How a dot of the round looks: a focus session done, the one running or one still to come.
nonisolated enum PomodoroTimerCardDot: Equatable, Sendable {
    case done
    case current
    case upcoming
}

/// The phase, the round and the clock of a ``PomodoroTimerCard``, without any view.
///
/// Focus sessions alternate with short breaks, and the last session of a round is followed by a
/// long break. A running phase is kept as the date it ends, and the next one starts at that
/// date, so the time stays right while the app is away. It is `Codable`, so a caller can save it.
nonisolated struct PomodoroTimerCardTimer: Equatable, Codable, Sendable {
    /// The length of a focus session, in seconds. At least 1.
    let focusDuration: TimeInterval
    /// The length of a short break, in seconds. At least 1.
    let shortBreakDuration: TimeInterval
    /// The length of the long break at the end of a round, in seconds. At least 1.
    let longBreakDuration: TimeInterval
    /// How many focus sessions make a round. At least 1.
    let sessionsPerRound: Int

    /// The phase the timer is in.
    private(set) var phase = PomodoroTimerCardPhase.focus
    private(set) var completedSessions = 0
    private(set) var endDate: Date?
    private var pausedRemaining: TimeInterval

    /// Creates a paused timer at the start of a focus session.
    ///
    /// - Parameters:
    ///   - focus: The length of a focus session, in seconds.
    ///   - shortBreak: The length of a short break, in seconds.
    ///   - longBreak: The length of the long break, in seconds.
    ///   - sessionsPerRound: How many focus sessions come before the long break.
    init(focus: TimeInterval = 25 * 60, shortBreak: TimeInterval = 5 * 60, longBreak: TimeInterval = 15 * 60, sessionsPerRound: Int = 4) {
        focusDuration = max(focus, 1)
        shortBreakDuration = max(shortBreak, 1)
        longBreakDuration = max(longBreak, 1)
        self.sessionsPerRound = max(sessionsPerRound, 1)
        pausedRemaining = focusDuration
    }

    /// Creates a saved timer, with the same lower limits as ``init(focus:shortBreak:longBreak:sessionsPerRound:)``.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        focusDuration = max(try container.decode(TimeInterval.self, forKey: .focusDuration), 1)
        shortBreakDuration = max(try container.decode(TimeInterval.self, forKey: .shortBreakDuration), 1)
        longBreakDuration = max(try container.decode(TimeInterval.self, forKey: .longBreakDuration), 1)
        sessionsPerRound = max(try container.decode(Int.self, forKey: .sessionsPerRound), 1)
        phase = try container.decode(PomodoroTimerCardPhase.self, forKey: .phase)
        completedSessions = try container.decode(Int.self, forKey: .completedSessions)
        endDate = try container.decodeIfPresent(Date.self, forKey: .endDate)
        pausedRemaining = try container.decode(TimeInterval.self, forKey: .pausedRemaining)
    }

    /// Whether the time is running.
    var isRunning: Bool { endDate != nil }

    /// The focus session of the round the timer is in or has just finished, from 1.
    var session: Int {
        phase == .focus ? completedSessions + 1 : max(completedSessions, 1)
    }

    /// A dot for each focus session of the round.
    var dots: [PomodoroTimerCardDot] {
        (0..<sessionsPerRound).map { index in
            if index < completedSessions { .done } else if index == completedSessions && phase == .focus { .current } else { .upcoming }
        }
    }

    /// The length of `phase`, in seconds.
    func duration(of phase: PomodoroTimerCardPhase) -> TimeInterval {
        switch phase {
        case .focus: focusDuration
        case .shortBreak: shortBreakDuration
        case .longBreak: longBreakDuration
        }
    }

    /// The timer as it is at `now`, with the phases that ended before it already passed.
    func advanced(to now: Date) -> Self {
        var timer = self
        timer.advance(to: now)
        return timer
    }

    /// The seconds left of the phase the timer is in at `now`.
    func remaining(at now: Date) -> TimeInterval {
        let timer = advanced(to: now)
        guard let endDate = timer.endDate else { return timer.pausedRemaining }
        return min(max(endDate.timeIntervalSince(now), 0), timer.duration(of: timer.phase))
    }

    /// The part of the phase left at `now`, from 1 at its start to 0 at its end.
    func progress(at now: Date) -> Double {
        let timer = advanced(to: now)
        return timer.remaining(at: now) / timer.duration(of: timer.phase)
    }

    /// Passes the phases that ended by `now`, each one starting when the previous one ended.
    ///
    /// - Returns: How many phases ended.
    @discardableResult
    mutating func advance(to now: Date) -> Int {
        guard var end = endDate else { return 0 }
        var ended = 0
        while end <= now {
            moveToNextPhase()
            end += duration(of: phase)
            ended += 1
        }
        endDate = end
        return ended
    }

    /// Starts or resumes the time, or does nothing if it already runs.
    mutating func start(at now: Date = .now) {
        guard endDate == nil else { return }
        endDate = now.addingTimeInterval(pausedRemaining)
    }

    /// Stops the time, keeping what is left of the phase.
    mutating func pause(at now: Date = .now) {
        guard isRunning else { return }
        pausedRemaining = remaining(at: now)
        advance(to: now)
        endDate = nil
    }

    /// Ends the phase now and moves to the next one, whole, running if the timer was running.
    mutating func skip(at now: Date = .now) {
        advance(to: now)
        moveToNextPhase()
        if isRunning {
            endDate = now.addingTimeInterval(duration(of: phase))
        } else {
            pausedRemaining = duration(of: phase)
        }
    }

    private mutating func moveToNextPhase() {
        switch phase {
        case .focus:
            completedSessions += 1
            phase = completedSessions >= sessionsPerRound ? .longBreak : .shortBreak
        case .shortBreak:
            phase = .focus
        case .longBreak:
            completedSessions = 0
            phase = .focus
        }
    }

    /// Rounds up, so the digits reach 0 only when the time is really over.
    static func wholeSeconds(_ remaining: TimeInterval) -> Int {
        Int(max(remaining, 0).rounded(.up))
    }

    /// `25:00`, `1:05`, `0:09`.
    static func text(seconds: Int, locale: Locale = .autoupdatingCurrent) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond).locale(locale))
    }

    /// The time in words, as VoiceOver reads it: `1 minute, 5 seconds`.
    static func spokenText(seconds: Int, locale: Locale = .autoupdatingCurrent) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide).locale(locale))
    }
}

/// White or black, whichever reads better over `background`.
nonisolated struct PomodoroTimerCardContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

/// A focus timer card: a ring that empties with the time left, the name of the phase, a dot for
/// each session of the round, and Start, Pause and Skip buttons.
///
/// The card cycles through focus sessions and short breaks, with a long break after the last
/// session of a round, and its color moves smoothly to the color of each phase. When a phase
/// ends by itself the phone taps and the ring pulses as the next one starts; with Reduce Motion
/// the ring does not pulse, though it still empties. The ring empties clockwise, as a clock, also
/// in a right-to-left layout. At accessibility text sizes the ring grows to the width of the card
/// and the buttons stack, so give the card room to grow, as a `ScrollView` does. VoiceOver reads the phase, the time left and the session, and
/// announces each new phase. The text takes white or black from the color of the phase.
struct PomodoroTimerCard: View {
    /// The phase, the round and the clock, which the buttons change. Keep it in the caller to save
    /// it, to read the phase, or to start a new cycle with other durations.
    @Binding var timer: PomodoroTimerCardTimer
    /// The color of the card during a focus session.
    var focusColor = Color(red: 0.85, green: 0.25, blue: 0.22)
    /// The color of the card during a short break.
    var shortBreakColor = Color(red: 0.03, green: 0.5, blue: 0.52)
    /// The color of the card during the long break.
    var longBreakColor = Color(red: 0.34, green: 0.3, blue: 0.74)

    @State private var naturalEnds = 0
    @State private var pulses = 0
    @ScaledMetric(relativeTo: .largeTitle) private var digitSize: CGFloat = 64
    @ScaledMetric(relativeTo: .body) private var dotSize: CGFloat = 10
    @ScaledMetric(relativeTo: .body) private var skipSize: CGFloat = 52
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let ringWidth: CGFloat = 14
    private let stackSpacing: CGFloat = 12
    private let ringMaxWidth: CGFloat = 260
    private let largeTextRingMaxWidth: CGFloat = 360
    private let maxButtonSize: CGFloat = 88

    var body: some View {
        let timer = timer

        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !timer.isRunning)) { context in
            // The first frame after a resume can still carry the date the timeline paused at.
            let date = max(context.date, .now)

            card(timer.advanced(to: date), at: date)
        }
        .sensoryFeedback(.success, trigger: naturalEnds)
        .task(id: timer.endDate) {
            guard let endDate = timer.endDate else { return }
            let delay = endDate.timeIntervalSinceNow
            if delay > 0 {
                try? await Task.sleep(for: .seconds(delay))
            }
            guard !Task.isCancelled else { return }
            finishPhase(at: max(.now, endDate))
        }
        .onChange(of: timer.phase) { _, phase in
            AccessibilityNotification.Announcement(String(localized: phase.title)).post()
        }
    }

    private func tint(of phase: PomodoroTimerCardPhase) -> Color {
        switch phase {
        case .focus: focusColor
        case .shortBreak: shortBreakColor
        case .longBreak: longBreakColor
        }
    }

    private func card(_ current: PomodoroTimerCardTimer, at date: Date) -> some View {
        let tint = tint(of: current.phase)
        let foreground = PomodoroTimerCardContrastingForeground(background: tint)

        return VStack(spacing: 24) {
            header(current)
            ring(current, at: date)
            controls(tint: tint, foreground: foreground)
        }
        .padding(24)
        .foregroundStyle(foreground)
        .background(tint.gradient, in: .rect(cornerRadius: 32, style: .continuous))
        .animation(.smooth(duration: 0.8), value: current.phase)
    }

    private func header(_ current: PomodoroTimerCardTimer) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: stackSpacing))
            : AnyLayout(HStackLayout(spacing: stackSpacing))

        return layout {
            Label {
                Text(current.phase.title)
            } icon: {
                Image(systemName: current.phase.symbol)
            }
            .font(.headline)
            .contentTransition(.opacity)
            .accessibilityHidden(true)

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                ForEach(Array(current.dots.enumerated()), id: \.offset) { _, dot in
                    Circle()
                        .fill(.foreground.opacity(dot == .done ? 1 : dot == .current ? 0.45 : 0))
                        .strokeBorder(.foreground.opacity(0.6), lineWidth: 1.5)
                        .frame(width: dotSize, height: dotSize)
                }
            }
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func ring(_ current: PomodoroTimerCardTimer, at date: Date) -> some View {
        let seconds = PomodoroTimerCardTimer.wholeSeconds(current.remaining(at: date))

        return ZStack {
            Circle()
                .stroke(.foreground.opacity(0.22), lineWidth: ringWidth)

            Circle()
                .trim(from: 1 - current.progress(at: date), to: 1)
                .stroke(.foreground, style: StrokeStyle(lineWidth: ringWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))

            VStack(spacing: 4) {
                Text(PomodoroTimerCardTimer.text(seconds: seconds))
                    .font(.system(size: digitSize, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .animation(reduceMotion ? nil : .snappy, value: seconds)

                Text("Session \(current.session) of \(current.sessionsPerRound)")
                    .font(.subheadline.weight(.medium))
                    .opacity(0.8)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(ringWidth * 2)
        }
        .padding(ringWidth / 2)
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? largeTextRingMaxWidth : ringMaxWidth)
        .keyframeAnimator(initialValue: 1.0, trigger: pulses) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            SpringKeyframe(1.08, duration: 0.18)
            SpringKeyframe(1, duration: 0.5, spring: .bouncy)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(current.phase.title))
        .accessibilityValue(Text("\(PomodoroTimerCardTimer.spokenText(seconds: seconds)) left, session \(current.session) of \(current.sessionsPerRound)"))
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func controls(tint: Color, foreground: PomodoroTimerCardContrastingForeground) -> some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked ? AnyLayout(VStackLayout(spacing: stackSpacing)) : AnyLayout(HStackLayout(spacing: stackSpacing))
        let buttonSize = min(skipSize, maxButtonSize)

        return layout {
            Button {
                withAnimation(.snappy) {
                    if timer.isRunning { timer.pause() } else { timer.start() }
                }
            } label: {
                Group {
                    if timer.isRunning {
                        Label("Pause", systemImage: "pause.fill")
                    } else {
                        Label("Start", systemImage: "play.fill")
                    }
                }
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(tint)
                .padding(.horizontal)
                .frame(maxWidth: .infinity, minHeight: buttonSize)
                .background(foreground, in: .capsule)
                .contentShape(.capsule)
            }

            Button {
                withAnimation(.snappy) { timer.skip() }
            } label: {
                Label("Skip", systemImage: "forward.end.fill")
                    .labelStyle(.iconOnly)
                    .font(.headline)
                    .frame(width: isStacked ? nil : buttonSize, height: buttonSize)
                    .frame(maxWidth: isStacked ? .infinity : nil)
                    .background(.foreground.opacity(0.2), in: .capsule)
                    .contentShape(.capsule)
            }
        }
        .buttonStyle(.plain)
    }

    private func finishPhase(at now: Date) {
        var next = timer
        guard next.advance(to: now) > 0 else { return }
        timer = next
        naturalEnds += 1
        if !reduceMotion {
            pulses += 1
        }
    }
}

// MARK: - Demo

struct PomodoroTimerCardDemo: View {
    @State private var timer: PomodoroTimerCardTimer = {
        var timer = PomodoroTimerCardTimer(focus: 12, shortBreak: 5, longBreak: 8)
        timer.skip(at: .now)
        timer.skip(at: .now)
        timer.start(at: .now.addingTimeInterval(-8.5))
        return timer
    }()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Deep work")
                        .font(.largeTitle.bold())

                    Text("Draft the quarterly notes")
                        .foregroundStyle(.secondary)
                }

                PomodoroTimerCard(timer: $timer)

                Text("Durations shortened to seconds for this demo")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(20)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(.systemGroupedBackground))
    }
}

#Preview {
    PomodoroTimerCardDemo()
}
