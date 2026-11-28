// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// One step of the script a ``TerminalWindow`` plays.
nonisolated enum TerminalWindowStep: Hashable, Sendable {
    /// A command typed after the prompt, one character at a time.
    case command(String)
    /// A line of output, printed at once.
    case output(String)
    /// A line of output after a green checkmark, printed at once.
    case success(String)
    /// A pause, in seconds, before the next step.
    case wait(Double)
}

nonisolated enum TerminalWindowLineKind: Sendable {
    case command, output, success
}

/// A line on the screen at one moment of the script.
nonisolated struct TerminalWindowLine: Equatable, Sendable {
    var kind: TerminalWindowLineKind
    var text: String
    var typedCount: Int
    var hasCursor: Bool

    var typed: String { String(text.prefix(typedCount)) }
    var isComplete: Bool { typedCount >= text.count }
}

/// The timeline of a script: what is on the screen after a number of seconds.
nonisolated enum TerminalWindowLogic {
    /// The seconds the cursor rests at the end of a typed command before its output.
    static let enterDelay = 0.4

    /// How many characters of `command` are typed after `elapsed` seconds. A speed of zero or less types it whole.
    static func typedCount(of command: String, after elapsed: Double, charactersPerSecond: Double) -> Int {
        let total = command.count
        guard charactersPerSecond > 0 else { return total }
        let typed = (elapsed * charactersPerSecond).rounded(.down)
        guard typed > 0 else { return 0 }
        return typed >= Double(total) ? total : Int(typed)
    }

    static func duration(of step: TerminalWindowStep, charactersPerSecond: Double) -> Double {
        switch step {
        case .command(let text):
            (charactersPerSecond > 0 ? Double(text.count) / charactersPerSecond : 0) + enterDelay
        case .output, .success:
            0
        case .wait(let seconds):
            max(seconds, 0)
        }
    }

    static func duration(of steps: [TerminalWindowStep], charactersPerSecond: Double) -> Double {
        steps.reduce(0) { $0 + duration(of: $1, charactersPerSecond: charactersPerSecond) }
    }

    /// The moment of the script after `elapsed` seconds: a loop holds the end for `hold` seconds, then starts again.
    static func scriptTime(elapsed: Double, duration: Double, loops: Bool, hold: Double) -> Double {
        let elapsed = max(elapsed, 0)
        guard loops else { return elapsed }
        let cycle = duration + max(hold, 0)
        guard cycle > 0 else { return 0 }
        return elapsed.truncatingRemainder(dividingBy: cycle)
    }

    /// The completed lines to read aloud: the new ones, or all of them on the first frame and after a replay.
    static func announcedRange(completedBefore old: Int, completedNow new: Int) -> Range<Int> {
        (new > old ? old : 0)..<new
    }

    /// The lines on the screen at `time`, ending on a fresh prompt once the script is over.
    static func lines(at time: Double, in steps: [TerminalWindowStep], charactersPerSecond: Double) -> [TerminalWindowLine] {
        var lines: [TerminalWindowLine] = []
        var start = 0.0
        for step in steps {
            guard time >= start else { return lines }
            let end = start + duration(of: step, charactersPerSecond: charactersPerSecond)
            switch step {
            case .command(let text):
                let typed = typedCount(of: text, after: time - start, charactersPerSecond: charactersPerSecond)
                lines.append(TerminalWindowLine(kind: .command, text: text, typedCount: typed, hasCursor: time < end))
            case .output(let text):
                lines.append(TerminalWindowLine(kind: .output, text: text, typedCount: text.count, hasCursor: false))
            case .success(let text):
                lines.append(TerminalWindowLine(kind: .success, text: text, typedCount: text.count, hasCursor: false))
            case .wait:
                break
            }
            start = end
        }
        guard time >= start else { return lines }
        return lines + [TerminalWindowLine(kind: .command, text: "", typedCount: 0, hasCursor: true)]
    }
}

/// A terminal window that plays a script: commands typed after a prompt, then their output.
///
/// The title bar has three dots and a title. Below it, the dark body types each command one
/// character at a time behind a blinking cursor, prints the output lines at once, some after a
/// green checkmark, and scrolls to keep the last line in view. Tapping the window plays the
/// script again, and so does changing `steps`.
///
/// The text is monospaced, wraps and scales with Dynamic Type. The window stays left to right in
/// a right-to-left layout, as a terminal does. With Reduce Motion on, commands appear whole, the
/// cursor does not blink and the script plays once. VoiceOver reads each line as it completes,
/// without interrupting, plays the script once so lines are not read again, and offers a Replay
/// action on the title bar.
struct TerminalWindow: View {
    /// The script to play, from the first step to the last.
    var steps: [TerminalWindowStep]
    /// The title in the middle of the title bar.
    var title: LocalizedStringResource = "Terminal"
    /// The symbol before each command.
    var prompt = "$"
    /// How fast commands are typed. Zero or less shows each command whole.
    var charactersPerSecond = 24.0
    /// Whether the script starts again after resting on its last line. Reduce Motion and VoiceOver play it once.
    var loops = false
    /// The font of the lines. Keep it monospaced, and on a text style so it scales with Dynamic Type.
    var font = Font.system(.subheadline, design: .monospaced)

    @State private var start = Date.now
    @State private var position = ScrollPosition(edge: .top)
    @ScaledMetric(relativeTo: .footnote) private var dotSize = 11.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    private let loopHold = 2.0
    private let padding: CGFloat = 14
    private let cornerRadius: CGFloat = 14
    private let screenColor = Color(red: 0.07, green: 0.08, blue: 0.1)
    private let barColor = Color(red: 0.14, green: 0.15, blue: 0.17)
    private let textColor = Color(white: 0.93)
    private let dimColor = Color(white: 0.62)
    private let promptColor = Color(red: 0.45, green: 0.75, blue: 1)
    private let successColor = Color(red: 0.36, green: 0.86, blue: 0.52)

    var body: some View {
        VStack(spacing: 0) {
            titleBar
            screen
        }
        .background(screenColor)
        .clipShape(.rect(cornerRadius: cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(.white.opacity(0.12))
        }
        .environment(\.layoutDirection, .leftToRight)
        .contentShape(.rect)
        .onTapGesture(perform: replay)
        .onChange(of: steps) { replay() }
    }

    private var titleBar: some View {
        HStack(spacing: 8) {
            dots
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(dimColor)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
            dots.hidden()
        }
        .padding(.horizontal, padding)
        .padding(.vertical, 10)
        .background(barColor)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(.isHeader)
        .accessibilityAction(named: "Replay", replay)
    }

    private var dots: some View {
        let dotSize = min(dotSize, 15)
        return HStack(spacing: dotSize * 0.7) {
            ForEach([Color(red: 1, green: 0.37, blue: 0.34), Color(red: 1, green: 0.74, blue: 0.18), Color(red: 0.16, green: 0.79, blue: 0.25)], id: \.self) { color in
                Circle().fill(color).frame(width: dotSize, height: dotSize)
            }
        }
        .accessibilityHidden(true)
    }

    private var screen: some View {
        let speed = reduceMotion ? 0 : charactersPerSecond
        let duration = TerminalWindowLogic.duration(of: steps, charactersPerSecond: speed)

        return ScrollView {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                let elapsed = context.date.timeIntervalSince(start)
                let time = TerminalWindowLogic.scriptTime(elapsed: elapsed, duration: duration, loops: loops && !reduceMotion && !voiceOverEnabled, hold: loopHold)
                let lines = TerminalWindowLogic.lines(at: time, in: steps, charactersPerSecond: speed)
                let blinkOn = reduceMotion || Int(elapsed * 2).isMultiple(of: 2)
                let completed = lines.filter { $0.isComplete && !$0.text.isEmpty }

                VStack(alignment: .leading, spacing: 4) {
                    ForEach(lines.indices, id: \.self) { index in
                        row(lines[index], cursorOn: blinkOn || !lines[index].isComplete)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(padding)
                .onChange(of: lines.count) {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
                        position.scrollTo(edge: .bottom)
                    }
                }
                .onChange(of: completed.count, initial: true) { old, new in
                    let range = TerminalWindowLogic.announcedRange(completedBefore: old, completedNow: new)
                    guard voiceOverEnabled, !range.isEmpty else { return }
                    var announcement = AttributedString(completed[range].map(\.text).joined(separator: "\n"))
                    announcement.accessibilitySpeechAnnouncementPriority = .low
                    AccessibilityNotification.Announcement(announcement).post()
                }
            }
        }
        .scrollPosition($position)
        .font(font)
    }

    @ViewBuilder
    private func row(_ line: TerminalWindowLine, cursorOn: Bool) -> some View {
        switch line.kind {
        case .command:
            Text(command(line, cursorOn: cursorOn))
                .accessibilityLabel(line.text)
                .accessibilityHidden(!line.isComplete || line.text.isEmpty)
        case .output:
            Text(line.text)
                .foregroundStyle(dimColor)
        case .success:
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "checkmark")
                    .fontWeight(.bold)
                    .foregroundStyle(successColor)
                    .accessibilityLabel(Text("Done"))
                Text(line.text)
                    .foregroundStyle(textColor)
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// The characters not typed yet stay in the line as clear text, so it wraps once and never jumps.
    private func command(_ line: TerminalWindowLine, cursorOn: Bool) -> AttributedString {
        var symbol = AttributedString(prompt + " ")
        symbol.foregroundColor = promptColor
        var typed = AttributedString(line.typed)
        typed.foregroundColor = textColor
        var cursor = AttributedString("█")
        cursor.foregroundColor = line.hasCursor && cursorOn ? textColor.opacity(0.8) : .clear
        var rest = AttributedString(String(line.text.dropFirst(line.typedCount)))
        rest.foregroundColor = .clear
        return symbol + typed + cursor + rest
    }

    private func replay() {
        start = .now
    }
}

// MARK: - Demo

struct TerminalWindowDemo: View {
    private static let script: [TerminalWindowStep] = [
        .command("orbit init my-app"),
        .success("Created my-app from the starter"),
        .command("orbit install"),
        .output("Resolving 128 packages…"),
        .wait(0.5),
        .success("Installed 128 packages in 2.4s"),
        .command("orbit deploy --prod"),
        .output("Building for production…"),
        .wait(0.6),
        .output("Uploading 42 files"),
        .wait(0.4),
        .success("Deployed in 6.1s"),
        .success("Live at my-app.orbit.example"),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 12) {
                    Label("Orbit CLI 2.0", systemImage: "sparkles")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.tint.opacity(0.15), in: .capsule)
                        .foregroundStyle(.tint)

                    Text("From zero to live in a minute")
                        .font(.largeTitle.bold())

                    Text("Create a project, install what it needs and deploy it, without leaving the terminal.")
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)

                TerminalWindow(steps: Self.script, title: "orbit — zsh", charactersPerSecond: 28, loops: true)
                    .frame(height: 270)
                    .shadow(color: .black.opacity(0.25), radius: 24, y: 12)

                Text("Tap the window to play it again")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .background {
            LinearGradient(colors: [Color.accentColor.opacity(0.12), Color(.systemBackground)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
    }
}

#Preview {
    TerminalWindowDemo()
}
