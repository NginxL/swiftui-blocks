// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// Where a ``PatternLockGridEntry`` stands.
nonisolated enum PatternLockGridPhase: Equatable, Sendable {
    /// Dots are being joined, or none yet.
    case drawing
    /// The pattern was released and accepted.
    case accepted
    /// The pattern was released and rejected, or was too short.
    case rejected
}

/// The pattern being drawn on a ``PatternLockGrid``: the dots joined, the finger and the verdict.
///
/// The grid writes it while it is drawn, and code can write it too, to replay a pattern or to
/// enter one without a finger.
nonisolated struct PatternLockGridEntry: Equatable, Sendable {
    /// The dots joined, in order, from 0 at the top left to 8 at the bottom right, row by row.
    var dots: [Int] = []
    /// Where the finger is while it draws, from 0 to 1 across and down the grid, or `nil`.
    var finger: CGPoint?
    /// Whether the pattern is being drawn, or was accepted or rejected.
    var phase = PatternLockGridPhase.drawing

    /// Joins a dot after the last one, and first the dot in between when a straight stroke jumps
    /// over it. A dot joins once; after a verdict, the dot starts a new pattern.
    mutating func join(_ dot: Int) {
        if phase != .drawing { clear() }
        guard (0..<PatternLockGridLogic.count).contains(dot), !dots.contains(dot) else { return }
        if let last = dots.last, let middle = PatternLockGridLogic.middle(between: last, and: dot), !dots.contains(middle) {
            dots.append(middle)
        }
        dots.append(dot)
    }

    /// Moves the finger to `point`, from 0 to 1 across and down the grid, and joins the dot it
    /// comes near.
    mutating func move(to point: CGPoint) {
        if phase != .drawing { clear() }
        finger = point
        if let dot = PatternLockGridLogic.dot(near: point) {
            join(dot)
        }
    }

    /// Lifts the finger and gives the verdict: a pattern shorter than `minimumLength` is
    /// rejected without calling `accepts`, and an empty one changes nothing.
    mutating func finish(minimumLength: Int, accepts: ([Int]) -> Bool) {
        finger = nil
        guard phase == .drawing, !dots.isEmpty else { return }
        phase = dots.count >= minimumLength && accepts(dots) ? .accepted : .rejected
    }

    /// Empties the grid for a new pattern.
    mutating func clear() {
        self = PatternLockGridEntry()
    }
}

nonisolated enum PatternLockGridLogic {
    static let side = 3
    static let count = side * side
    /// How near a dot the finger has to come to join it, as a share of the side of the grid.
    static let reach = 0.13

    /// The center of a dot, from 0 to 1 across and down the grid.
    static func center(of dot: Int) -> CGPoint {
        CGPoint(x: (Double(dot % side) + 0.5) / Double(side), y: (Double(dot / side) + 0.5) / Double(side))
    }

    /// The dot within ``reach`` of `point`, or `nil` when the point is between dots.
    static func dot(near point: CGPoint) -> Int? {
        let column = Int((point.x * Double(side)).rounded(.down))
        let row = Int((point.y * Double(side)).rounded(.down))
        guard (0..<side).contains(column), (0..<side).contains(row) else { return nil }
        let dot = row * side + column
        let center = center(of: dot)
        return hypot(point.x - center.x, point.y - center.y) <= reach ? dot : nil
    }

    /// The dot a straight stroke from `first` to `second` passes over, or `nil` when there is none.
    static func middle(between first: Int, and second: Int) -> Int? {
        let rows = first / side + second / side
        let columns = first % side + second % side
        guard first != second, rows.isMultiple(of: 2), columns.isMultiple(of: 2) else { return nil }
        return rows / 2 * side + columns / 2
    }
}

/// A three by three grid of dots joined by dragging through them, to unlock or to set a pattern.
///
/// The line follows the finger from the last dot. A dot joins when the finger comes near it, and
/// so does the one in between when a straight stroke jumps over it; no dot joins twice. On
/// release, a pattern of at least ``minimumLength`` dots goes to ``onComplete``: accepted, the
/// line turns green; rejected, or too short, it turns red, shakes and clears. A new touch always
/// starts a new pattern.
///
/// Each dot is a button for VoiceOver and Switch Control, which join dots one by one and finish
/// with the Done action. The grid does not mirror right to left, as a keypad does not. With
/// Reduce Motion it does not shake, and the color tells the verdict.
struct PatternLockGrid: View {
    /// The pattern on the grid. The grid writes it while it is drawn and clears it after a rejection.
    @Binding var entry: PatternLockGridEntry
    /// The fewest dots a pattern needs before it is compared.
    var minimumLength = 4
    /// The color of the line and the joined dots while drawing.
    var tint: Color = .accentColor
    /// Whether to accept the pattern, given as the dots in order from 0 at the top left to 8 at
    /// the bottom right. Called on release.
    var onComplete: ([Int]) -> Bool

    private let rejectionSeconds = 0.9
    private let shakeStep = 0.07
    private let minimumTarget: CGFloat = 44

    @State private var dragStart: CGPoint?
    @GestureState private var isDragging = false
    @State private var shakes = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var color: Color {
        switch entry.phase {
        case .drawing: tint
        case .accepted: .green
        case .rejected: .red
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let side = proxy.size.width
            ZStack {
                line(side: side)

                ForEach(0..<PatternLockGridLogic.count, id: \.self) { index in
                    dot(index, side: side)
                }
            }
            .frame(width: side, height: side)
            .contentShape(.rect)
            .gesture(draw(side: side))
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(.easeOut(duration: 0.2), value: entry.phase)
        .keyframeAnimator(initialValue: 0.0, trigger: reduceMotion ? 0 : shakes) { content, offset in
            content.offset(x: offset)
        } keyframes: { _ in
            LinearKeyframe(-12, duration: shakeStep)
            LinearKeyframe(10, duration: shakeStep)
            LinearKeyframe(-6, duration: shakeStep)
            LinearKeyframe(4, duration: shakeStep)
            LinearKeyframe(0, duration: shakeStep)
        }
        // A pattern is the same drawing in every language, like a keypad.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Pattern"))
        .sensoryFeedback(.selection, trigger: entry.dots) { old, new in new.count > old.count }
        .sensoryFeedback(trigger: entry.phase) { _, phase in
            switch phase {
            case .drawing: nil
            case .accepted: .success
            case .rejected: .error
            }
        }
        .onChange(of: entry.phase) { _, phase in
            guard phase == .rejected else { return }
            shakes += 1
            let message = entry.dots.count < minimumLength ? String(localized: "Pattern too short") : String(localized: "Wrong pattern")
            AccessibilityNotification.Announcement(message).post()
        }
        .onChange(of: isDragging) { _, isDragging in
            guard !isDragging, entry.finger != nil else { return }
            dragStart = nil
            finish()
        }
        .task(id: entry.phase) {
            guard entry.phase == .rejected else { return }
            try? await Task.sleep(for: .seconds(rejectionSeconds))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                entry.clear()
            }
        }
    }

    private func line(side: CGFloat) -> some View {
        Path { path in
            let points = entry.dots.map(PatternLockGridLogic.center(of:)) + [entry.finger].compactMap { $0 }
            path.addLines(points.map { CGPoint(x: $0.x * side, y: $0.y * side) })
        }
        .stroke(color.opacity(0.75), style: StrokeStyle(lineWidth: side * 0.025, lineCap: .round, lineJoin: .round))
        .accessibilityHidden(true)
    }

    private func dot(_ index: Int, side: CGFloat) -> some View {
        let isJoined = entry.dots.contains(index)
        let center = PatternLockGridLogic.center(of: index)
        let size = side * 0.05
        let halo = side * 0.2
        return ZStack {
            Circle()
                .fill(color.opacity(0.2))
                .frame(width: halo, height: halo)
                .scaleEffect(isJoined || reduceMotion ? 1 : 0.3)
                .opacity(isJoined ? 1 : 0)

            Circle()
                .fill(isJoined ? AnyShapeStyle(color) : AnyShapeStyle(.secondary))
                .frame(width: size, height: size)
                .scaleEffect(isJoined ? 1.4 : 1)
        }
        .frame(width: max(halo, minimumTarget), height: max(halo, minimumTarget))
        .contentShape(.accessibility, .rect)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.3, bounce: 0.45), value: isJoined)
        .position(x: center.x * side, y: center.y * side)
        .accessibilityElement()
        .accessibilityLabel(Text("Dot \(index + 1)"))
        .accessibilityAddTraits(isJoined ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction {
            entry.join(index)
        }
        .accessibilityAction(named: Text("Done")) {
            finish()
        }
        .accessibilityAction(named: Text("Clear")) {
            entry.clear()
        }
    }

    private func draw(side: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isDragging) { _, isDragging, _ in
                isDragging = true
            }
            .onChanged { value in
                if value.startLocation != dragStart {
                    dragStart = value.startLocation
                    entry.clear()
                }
                guard side > 0 else { return }
                entry.move(to: CGPoint(x: value.location.x / side, y: value.location.y / side))
            }
            .onEnded { _ in
                dragStart = nil
                finish()
            }
    }

    private func finish() {
        entry.finish(minimumLength: minimumLength, accepts: onComplete)
    }
}

// MARK: - Demo

struct PatternLockGridDemo: View {
    private static let secret = [0, 1, 2, 4, 6, 7, 8]
    private static let wrongGuess = [0, 3, 6, 7, 8]

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var entry = PatternLockGridEntry()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isUnlocked: Bool { entry.phase == .accepted }

    var body: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: isUnlocked ? "lock.open.fill" : "lock.fill")
                .accessibilityHidden(true)
                .font(.title)
                .foregroundStyle(isUnlocked ? .green : .primary)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 64, height: 64)
                .background(.thinMaterial, in: .circle)

            VStack(spacing: 6) {
                Text(isUnlocked ? "Unlocked" : "Draw your pattern")
                    .font(.title2.bold())

                message
                    .font(.subheadline)
                    .foregroundStyle(entry.phase == .rejected ? .red : .secondary)
                    .multilineTextAlignment(.center)
            }

            PatternLockGrid(entry: $entry, tint: .indigo, onComplete: Self.isSecret)
                .frame(maxWidth: 320)
                .padding(.vertical, 12)
                .disabled(isUnlocked)

            if isUnlocked {
                Button("Lock Again", systemImage: "lock") {
                    lock()
                }
                .buttonStyle(.bordered)
            } else {
                Label("Hint: the letter Z", systemImage: "lightbulb")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            LinearGradient(colors: [.indigo.opacity(0.22), .clear], startPoint: .top, endPoint: .bottom)
                .background(Color(.systemBackground))
                .ignoresSafeArea()
        }
        .animation(.easeInOut(duration: 0.3), value: isUnlocked)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .onChange(of: isAutoPlaying) {
            if entry.phase == .drawing {
                entry.finger = nil
            } else {
                lock()
            }
        }
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(0.5))
                guard !Task.isCancelled, isAutoPlaying, !reduceMotion else { return }
                guard await play(Self.wrongGuess) else { return }
                try? await Task.sleep(for: .seconds(1.2))
                guard !Task.isCancelled, isAutoPlaying else { return }
                guard await play(Self.secret) else { return }
                try? await Task.sleep(for: .seconds(1.8))
                guard !Task.isCancelled, isAutoPlaying else { return }
                lock()
            }
        }
    }

    private var message: Text {
        switch entry.phase {
        case .drawing: Text("Connect at least 4 dots")
        case .accepted: Text("Welcome back")
        case .rejected: entry.dots.count < 4 ? Text("Too short. Connect at least 4 dots") : Text("Wrong pattern. Try again")
        }
    }

    private static func isSecret(_ dots: [Int]) -> Bool {
        dots == secret
    }

    private func lock() {
        entry.clear()
    }

    private func play(_ dots: [Int]) async -> Bool {
        entry.clear()
        let points = dots.map(PatternLockGridLogic.center(of:))
        guard let first = points.first else { return true }
        entry.move(to: first)
        for (from, to) in zip(points, points.dropFirst()) {
            for step in 1...8 {
                try? await Task.sleep(for: .milliseconds(28))
                guard !Task.isCancelled, isAutoPlaying else { return false }
                let t = Double(step) / 8
                entry.move(to: CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t))
            }
        }
        try? await Task.sleep(for: .milliseconds(150))
        guard !Task.isCancelled, isAutoPlaying else { return false }
        entry.finish(minimumLength: 4, accepts: Self.isSecret)
        return true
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
    PatternLockGridDemo()
}
