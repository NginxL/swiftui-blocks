// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A Resend Code button that locks itself and counts down after each send.
///
/// A tap runs ``action``, records the send in ``schedule`` and disables the button, whose title
/// turns into ``waitingTitle`` with the time left, like Resend in 0:30, its digits ticking down
/// with a numeric content transition. When the wait ends the button is active again. Each send
/// can wait longer than the last, as the waits of the schedule say.
///
/// The schedule keeps the date at which the button unlocks, not a counter, so keep it outside
/// the view, in a `@State` of the screen or in a model: a button that goes away and comes back
/// shows the right time. VoiceOver reads the title and, while it waits, the time left in words,
/// only when it reaches the button. With Reduce Motion the digits fade instead of rolling. It is
/// a plain `Button`, so it takes the button style, the control size and the tint from the
/// environment.
struct CountdownResendButton: View {
    /// When the button unlocks, and how many codes have been sent. The button records each send.
    @Binding var schedule: CountdownResendButtonSchedule
    /// The title while the button can be tapped, and its VoiceOver label in every state.
    var title: LocalizedStringResource = "Resend Code"
    /// The title while the button waits, made from the time left, such as `0:30`.
    var waitingTitle: (String) -> LocalizedStringResource = { time in "Resend in \(time)" }
    /// Sends a new code. It runs on the tap, before the countdown starts.
    let action: () -> Void

    @State private var now = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let secondsLeft = schedule.secondsLeft(at: now)
        let isWaiting = secondsLeft > 0

        Button(action: send) {
            Text(isWaiting ? waitingTitle(CountdownResendButtonLogic.countdownText(seconds: secondsLeft)) : title)
                .monospacedDigit()
                .contentTransition(reduceMotion ? .opacity : .numericText(countsDown: true))
        }
        .disabled(isWaiting)
        .accessibilityLabel(Text(title))
        .accessibilityValue(isWaiting ? Text("Available in \(CountdownResendButtonLogic.spokenText(seconds: secondsLeft))") : Text(""))
        .task(id: schedule.unlockDate) {
            await tick()
        }
    }

    private func send() {
        let date = Date.now
        guard schedule.secondsLeft(at: date) == 0 else { return }
        action()
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .snappy) {
            now = date
            schedule.send(at: date)
        }
    }

    private func tick() async {
        now = .now
        while let unlockDate = schedule.unlockDate, now < unlockDate {
            let left = unlockDate.timeIntervalSince(now)
            let toNextSecond = left - left.rounded(.down)
            try? await Task.sleep(for: .seconds(toNextSecond > 0 ? toNextSecond : 1))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .snappy) {
                now = .now
            }
        }
    }
}

/// When a ``CountdownResendButton`` unlocks, and how long each send makes it wait.
nonisolated struct CountdownResendButtonSchedule: Equatable, Sendable {
    /// The wait after each send, in order. Once they run out, the last one repeats, and with
    /// none the button never waits.
    var waits: [Duration]
    /// The moment the button can be tapped again, or `nil` before the first send.
    private(set) var unlockDate: Date?
    /// How many codes have been sent.
    private(set) var sends = 0

    /// Creates a schedule with the waits given.
    ///
    /// - Parameters:
    ///   - waits: The wait after each send, in order. The last one repeats.
    ///   - sentAt: The moment the first code was sent, when it went out before the screen
    ///     showed the button, or `nil` for a button that starts ready.
    init(waits: [Duration] = [.seconds(30), .seconds(60), .seconds(120)], sentAt: Date? = nil) {
        self.waits = waits
        if let sentAt { send(at: sentAt) }
    }

    /// The wait the next send starts.
    var nextWait: Duration {
        guard let last = waits.indices.last else { return .zero }
        return waits[min(sends, last)]
    }

    /// The whole seconds left before the button unlocks, rounded up, or 0 when it is ready.
    func secondsLeft(at now: Date) -> Int {
        guard let unlockDate else { return 0 }
        return max(0, Int(unlockDate.timeIntervalSince(now).rounded(.up)))
    }

    /// Records a send at the moment given, unless the button is still waiting.
    mutating func send(at now: Date) {
        guard secondsLeft(at: now) == 0 else { return }
        let wait = nextWait.components
        unlockDate = now.addingTimeInterval(Double(wait.seconds) + Double(wait.attoseconds) / 1e18)
        sends += 1
    }
}

/// The texts of a ``CountdownResendButton`` that do not need a view.
nonisolated enum CountdownResendButtonLogic {
    /// The time left as minutes and seconds, such as `0:30` or `2:00`.
    static func countdownText(seconds: Int, locale: Locale = .autoupdatingCurrent) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond).locale(locale))
    }

    /// The time left in words, such as `1 minute, 5 seconds`, for VoiceOver.
    static func spokenText(seconds: Int, locale: Locale = .autoupdatingCurrent) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide).locale(locale))
    }
}

// MARK: - Demo

struct CountdownResendButtonDemo: View {
    private let email = "alex@example.com"

    @State private var schedule = CountdownResendButtonSchedule(waits: [.seconds(5), .seconds(10), .seconds(20)])
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            content
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center, for: .alignment)
        .defaultScrollAnchor(.top, for: .initialOffset)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .tint(.indigo)
    }

    private var content: some View {
        VStack(spacing: 32) {
            VStack(spacing: 14) {
                Image(systemName: "envelope.badge.fill")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)

                Text("Check your email")
                    .font(.title.bold())

                Text("Enter the 6-digit code we sent to \(Text(email).foregroundStyle(.primary)).")
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)

            codeBoxes

            VStack(spacing: 10) {
                Group {
                    if schedule.sends == 0 {
                        Text("Didn't get it?")
                    } else {
                        Label {
                            Text("New code sent")
                        } icon: {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .transition(.opacity)

                CountdownResendButton(schedule: $schedule) {}
                    .buttonStyle(.bordered)
                    .controlSize(.large)
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .snappy, value: schedule.sends)

            Text("Each resend waits longer: 5, 10, then 20 seconds.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }

    private var codeBoxes: some View {
        HStack(spacing: 8) {
            ForEach(0..<6, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
                    .strokeBorder(.quaternary, lineWidth: 1)
                    .frame(width: 44, height: 54)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Verification code, 6 digits")
    }
}

#Preview {
    CountdownResendButtonDemo()
}
