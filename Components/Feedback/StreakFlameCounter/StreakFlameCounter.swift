// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// Where a streak stands today.
nonisolated enum StreakFlameCounterState: String, CaseIterable {
    /// Today is done.
    case active
    /// Yesterday is done and today is not yet: the streak ends at midnight.
    case atRisk
    /// A whole day went by without being done.
    case lost

    /// The name shown under the count and read by VoiceOver.
    var title: LocalizedStringResource {
        switch self {
        case .active: "Done today"
        case .atRisk: "At risk"
        case .lost: "Lost"
        }
    }
}

/// How one day of the week row went.
nonisolated enum StreakFlameCounterMark: Equatable {
    case done
    case missed
    /// Today, while it is not done yet.
    case open

    var title: LocalizedStringResource {
        switch self {
        case .done: "Done"
        case .missed: "Missed"
        case .open: "Not done yet"
        }
    }

    var systemImage: String {
        switch self {
        case .done: "checkmark.circle.fill"
        case .missed: "xmark.circle.fill"
        case .open: "circle.dashed"
        }
    }
}

/// One day of the week row: its start and its mark.
nonisolated struct StreakFlameCounterDay: Identifiable, Equatable {
    let date: Date
    let mark: StreakFlameCounterMark

    var id: Date { date }
}

nonisolated enum StreakFlameCounterLogic {
    static let daysPerWeek = 7

    /// The state of a streak whose last completed day is `lastCompleted`, counted in whole days of `calendar`.
    ///
    /// A completed day after today reads as active.
    static func state(lastCompleted: Date?, today: Date, calendar: Calendar) -> StreakFlameCounterState {
        guard let lastCompleted,
              let gap = calendar.dateComponents([.day], from: calendar.startOfDay(for: lastCompleted), to: calendar.startOfDay(for: today)).day
        else { return .lost }

        switch gap {
        case ...0: return .active
        case 1: return .atRisk
        default: return .lost
        }
    }

    /// The last seven days, oldest first and today last, each marked done or missed, and today open until it is done.
    static func week(completed: Set<Date>, today: Date, calendar: Calendar) -> [StreakFlameCounterDay] {
        let done = Set(completed.map { calendar.startOfDay(for: $0) })
        let today = calendar.startOfDay(for: today)

        return (0..<daysPerWeek).reversed().compactMap { daysBack in
            guard let day = calendar.date(byAdding: .day, value: -daysBack, to: today).map(calendar.startOfDay) else { return nil }
            let mark: StreakFlameCounterMark = done.contains(day) ? .done : daysBack == 0 ? .open : .missed
            return StreakFlameCounterDay(date: day, mark: mark)
        }
    }

    /// The completed days in a row up to today, or up to yesterday while today is not done yet.
    static func count(completed: Set<Date>, today: Date, calendar: Calendar) -> Int {
        let done = Set(completed.map { calendar.startOfDay(for: $0) })
        var day = calendar.startOfDay(for: today)
        if !done.contains(day), let yesterday = previous(day, calendar: calendar) { day = yesterday }

        var count = 0
        while done.contains(day) {
            count += 1
            guard let earlier = previous(day, calendar: calendar) else { break }
            day = earlier
        }
        return count
    }

    private static func previous(_ day: Date, calendar: Calendar) -> Date? {
        calendar.date(byAdding: .day, value: -1, to: day).map(calendar.startOfDay)
    }
}

/// A streak counter: a swaying flame over a large count of days, with the last week below.
///
/// When the count goes up, the number rolls, the flame swells and a few sparks fly up. At risk,
/// the flame is smaller and paler and flickers; lost, it is grey and still. The week row reads
/// from the oldest day to today, and mirrors right to left. With Reduce Motion on, the flame
/// neither sways nor flickers, no sparks fly, and the number changes with a fade.
/// `StreakFlameCounterLogic` works out the state, the count and the week from the completed days;
/// compute `week` with the same calendar as the environment's, which names its weekdays.
struct StreakFlameCounter: View {
    /// The days in a row. A higher value than the last one plays the swell and the sparks.
    var count: Int
    /// Whether today is done, still open, or the streak is broken.
    var state: StreakFlameCounterState
    /// The days of the row below the count, oldest first. Empty hides the row.
    var week: [StreakFlameCounterDay] = []
    /// The outer tongue of the flame and the marks of done days.
    var color: Color = .orange
    /// The inner tongue of the flame and the sparks. The middle tongue mixes both colors.
    var coreColor: Color = .yellow

    @State private var burst = 0
    @ScaledMetric(relativeTo: .largeTitle) private var flameHeight = 140.0
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize = 64.0
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let sparkCount = 8

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 4) {
                ZStack {
                    StreakFlameCounterFlame(state: state, color: color, coreColor: coreColor)
                        .frame(width: flameHeight * 0.72, height: flameHeight)
                        .keyframeAnimator(initialValue: 1.0, trigger: burst) { content, scale in
                            content.scaleEffect(scale, anchor: .bottom)
                        } keyframes: { _ in
                            SpringKeyframe(1.22, duration: 0.18)
                            SpringKeyframe(1, duration: 0.6, spring: .bouncy)
                        }

                    sparks
                }
                .accessibilityHidden(true)

                Text(count, format: .number)
                    .font(.system(size: numberSize, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(state == .lost ? .secondary : .primary)
                    .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(count)))
                    .animation(reduceMotion ? .easeInOut(duration: 0.3) : .snappy, value: count)

                Text("day streak")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                Text(state.title)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(.fill.tertiary, in: .capsule)
                    .padding(.top, 6)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Streak"))
            .accessibilityValue(Text("\(Text("^[\(count) day](inflect: true)")), \(Text(state.title))"))

            if !week.isEmpty {
                weekRow
            }
        }
        .onChange(of: count) { old, new in
            if new > old, !reduceMotion { burst += 1 }
        }
    }

    private var sparks: some View {
        let height = flameHeight
        let count = sparkCount
        let size = height * 0.075
        let duration = 0.9

        return ZStack {
            ForEach(0..<count, id: \.self) { index in
                let drift = (Double(index) - Double(count - 1) / 2) * height * 0.13
                let rise = height * (0.5 + 0.12 * Double(index % 3))
                // A keyframe of zero duration puts a NaN in the layer's geometry right to left.
                let delay = 0.05 + 0.05 * Double((index * 2) % 3)

                Circle()
                    .fill(color.mix(with: coreColor, by: 0.35))
                    .frame(width: size, height: size)
                    .keyframeAnimator(initialValue: StreakFlameCounterSpark(), trigger: burst) { content, spark in
                        content
                            .scaleEffect(spark.scale)
                            .offset(x: spark.x, y: spark.y)
                            .opacity(spark.opacity)
                    } keyframes: { _ in
                        KeyframeTrack(\.y) {
                            LinearKeyframe(0, duration: delay)
                            CubicKeyframe(-rise, duration: duration)
                        }
                        KeyframeTrack(\.x) {
                            LinearKeyframe(0, duration: delay)
                            CubicKeyframe(drift, duration: duration)
                        }
                        KeyframeTrack(\.scale) {
                            LinearKeyframe(1, duration: delay)
                            LinearKeyframe(0.3, duration: duration)
                        }
                        KeyframeTrack(\.opacity) {
                            LinearKeyframe(1, duration: delay + duration / 2)
                            LinearKeyframe(0, duration: duration / 2)
                        }
                    }
            }
        }
        .offset(y: -height * 0.1)
    }

    private var weekRow: some View {
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)

        return HStack(spacing: 0) {
            ForEach(week) { day in
                VStack(spacing: 6) {
                    Text(day.date.formatted(style.weekday(.narrow)))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(day.mark == .open ? .primary : .secondary)

                    Image(systemName: day.mark.systemImage)
                        .font(.title2)
                        .foregroundStyle(markStyle(day.mark))
                        .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(day.date.formatted(style.weekday(.wide))))
                .accessibilityValue(Text(day.mark.title))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .animation(reduceMotion ? nil : .snappy, value: week)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Last seven days"))
    }

    private func markStyle(_ mark: StreakFlameCounterMark) -> AnyShapeStyle {
        switch mark {
        case .done: AnyShapeStyle(color)
        case .missed: AnyShapeStyle(.tertiary)
        case .open: AnyShapeStyle(.secondary)
        }
    }
}

/// The silhouette of one tongue of flame, round at the base and pointed at the tip.
nonisolated struct StreakFlameCounterFlameShape: Shape {
    /// How far the tip leans sideways, from -1 to 1 of a fifth of the width.
    var lean: Double

    func path(in rect: CGRect) -> Path {
        let width = rect.width
        let height = rect.height
        let tip = CGPoint(x: rect.midX + lean * width * 0.2, y: rect.minY)
        let shoulder = height * 0.64
        let hip = height * 0.9
        let waist = height * 0.4

        var path = Path()
        path.move(to: tip)
        path.addCurve(
            to: CGPoint(x: rect.minX + width * 0.94, y: rect.minY + shoulder),
            control1: CGPoint(x: rect.midX + width * (0.08 + lean * 0.07), y: rect.minY + height * 0.2),
            control2: CGPoint(x: rect.maxX, y: rect.minY + waist)
        )
        path.addCurve(
            to: CGPoint(x: rect.midX, y: rect.maxY),
            control1: CGPoint(x: rect.minX + width * 0.9, y: rect.minY + hip),
            control2: CGPoint(x: rect.minX + width * 0.72, y: rect.maxY)
        )
        path.addCurve(
            to: CGPoint(x: rect.minX + width * 0.06, y: rect.minY + shoulder),
            control1: CGPoint(x: rect.minX + width * 0.28, y: rect.maxY),
            control2: CGPoint(x: rect.minX + width * 0.1, y: rect.minY + hip)
        )
        path.addCurve(
            to: tip,
            control1: CGPoint(x: rect.minX, y: rect.minY + waist),
            control2: CGPoint(x: rect.midX - width * (0.08 - lean * 0.07), y: rect.minY + height * 0.2)
        )
        path.closeSubpath()
        return path
    }
}

private nonisolated struct StreakFlameCounterSpark {
    var x = 0.0
    var y = 0.0
    var scale = 1.0
    var opacity = 0.0
}

private struct StreakFlameCounterFlame: View {
    let state: StreakFlameCounterState
    let color: Color
    let coreColor: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let state = state
        let isMoving = state != .lost && !reduceMotion
        let paleness = state == .atRisk ? 0.35 : 0
        let outer = color.mix(with: .white, by: paleness)
        let middle = color.mix(with: coreColor, by: 0.55).mix(with: .white, by: paleness)
        let core = coreColor.mix(with: .white, by: paleness)

        TimelineView(.animation(paused: !isMoving)) { context in
            let time = isMoving ? context.date.timeIntervalSinceReferenceDate * (state == .atRisk ? 1.8 : 1) : 0
            let flicker = state == .atRisk && isMoving ? 0.1 * sin(time * 3.1) * sin(time * 1.7) : 0

            GeometryReader { proxy in
                let size = proxy.size

                ZStack(alignment: .bottom) {
                    StreakFlameCounterFlameShape(lean: isMoving ? 0.6 * sin(time * 2.3) : 0)
                        .fill(outer.gradient)

                    StreakFlameCounterFlameShape(lean: isMoving ? 0.8 * sin(time * 2.9 + 1) : 0)
                        .fill(middle)
                        .frame(width: size.width * 0.68, height: size.height * 0.7)
                        .padding(.bottom, size.height * 0.05)

                    StreakFlameCounterFlameShape(lean: isMoving ? sin(time * 3.4 + 2) : 0)
                        .fill(core)
                        .frame(width: size.width * 0.42, height: size.height * 0.44)
                        .padding(.bottom, size.height * 0.08)
                }
                .frame(width: size.width, height: size.height, alignment: .bottom)
            }
            .scaleEffect(x: 1, y: 1 + flicker * 0.4, anchor: .bottom)
            .opacity(1 - abs(flicker))
        }
        .scaleEffect(scale, anchor: .bottom)
        .animation(reduceMotion ? nil : .smooth, value: state)
        .grayscale(state == .lost ? 1 : 0)
        .opacity(opacity)
        .shadow(color: state == .active ? color.opacity(0.45) : .clear, radius: 18)
        .animation(.easeInOut(duration: 0.35), value: state)
    }

    private var scale: Double {
        switch state {
        case .active: 1
        case .atRisk: 0.8
        case .lost: 0.72
        }
    }

    private var opacity: Double {
        switch state {
        case .active: 1
        case .atRisk: 0.85
        case .lost: 0.4
        }
    }
}

// MARK: - Demo

struct StreakFlameCounterDemo: View {
    private enum Step {
        case complete
        case nextDay
    }

    private static let script: [Step] = [.complete, .nextDay, .complete, .nextDay, .nextDay]

    @State private var today = Calendar.current.startOfDay(for: .now)
    @State private var completed: Set<Date> = {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return Set((1...12).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) })
    }()

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var calendar: Calendar { .current }
    private var isDoneToday: Bool { completed.contains(today) }

    var body: some View {
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                switch Self.script[step % Self.script.count] {
                case .complete: completeToday()
                case .nextDay: goToNextDay()
                }
                step += 1
            }
        }
    }

    private var card: some View {
        VStack(spacing: 28) {
            let header = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
            header {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Daily practice")
                        .font(.headline)
                    Text(today, format: .dateTime.weekday(.wide).day().month())
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button("Next day", systemImage: "sunrise", action: goToNextDay)
                    .buttonStyle(.bordered)
            }

            StreakFlameCounter(
                count: StreakFlameCounterLogic.count(completed: completed, today: today, calendar: calendar),
                state: StreakFlameCounterLogic.state(lastCompleted: completed.max(), today: today, calendar: calendar),
                week: StreakFlameCounterLogic.week(completed: completed, today: today, calendar: calendar)
            )

            Button(action: completeToday) {
                Label(isDoneToday ? "Done for today" : "Complete today", systemImage: isDoneToday ? "checkmark" : "flame.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(.orange)
            .disabled(isDoneToday)
        }
        .padding(24)
        .background {
            RoundedRectangle(cornerRadius: 32)
                .fill(Color(.secondarySystemGroupedBackground))
                .shadow(color: .black.opacity(0.06), radius: 16, y: 8)
        }
        .padding(16)
    }

    private func completeToday() {
        completed.insert(today)
    }

    private func goToNextDay() {
        withAnimation(.snappy) {
            today = calendar.date(byAdding: .day, value: 1, to: today).map(calendar.startOfDay) ?? today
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
    StreakFlameCounterDemo()
}
