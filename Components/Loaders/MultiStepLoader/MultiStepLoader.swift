// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A list of named steps that checks each one off as a process moves through them.
///
/// The steps before ``currentStep`` show a checkmark, the current one is emphasized with a
/// small spinner and the ones after it are dimmed. Set ``stepDuration`` and the loader moves
/// ``currentStep`` forward by itself; leave it `nil` and move ``currentStep`` yourself. When the
/// steps do not fit, the list scrolls to keep the current one in view. VoiceOver announces each
/// step as it starts. With Reduce Motion the checkmarks appear without being drawn and nothing
/// slides.
struct MultiStepLoader: View {
    /// The titles of the steps, in order.
    let steps: [LocalizedStringResource]
    /// The index of the step that is running.
    ///
    /// It goes from 0 to the number of steps, which means every step is done. A value outside
    /// that range shows as the nearest end. Set it back to 0 to run the steps again.
    @Binding var currentStep: Int
    /// How long each step lasts when the loader advances by itself, or `nil` to advance it only
    /// through ``currentStep``.
    var stepDuration: Duration? = nil
    /// The color of the checkmarks and the spinner.
    var tint: Color = .green
    /// Runs once each time the last step is done.
    var onFinish: () -> Void = {}

    @State private var position = ScrollPosition(idType: Int.self)
    @State private var listHeight: CGFloat?
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 22
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let current = MultiStepLoaderLogic.clamped(currentStep, count: steps.count)

        // Not ViewThatFits: on iOS 18 it builds the rows of an unused ScrollView fallback off the main thread, a Swift 6 crash.
        ScrollView {
            list(current: current)
                .scrollTargetLayout()
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
        }
        .frame(idealHeight: listHeight, maxHeight: listHeight)
        .scrollBounceBehavior(.basedOnSize)
        .scrollPosition($position, anchor: .center)
        .scrollIndicators(.hidden)
        .onAppear {
            scrollToStep(current, animated: false)
        }
        .animation(reduceMotion ? nil : .snappy, value: current)
        .accessibilityElement(children: .contain)
        .onAppear {
            announce(current)
        }
        .onChange(of: current) { oldValue, newValue in
            announce(newValue)
            scrollToStep(newValue, animated: !reduceMotion)
            if MultiStepLoaderLogic.isFinished(newValue, count: steps.count),
               !MultiStepLoaderLogic.isFinished(oldValue, count: steps.count) {
                onFinish()
            }
        }
        .task(id: current) {
            guard let stepDuration, !MultiStepLoaderLogic.isFinished(current, count: steps.count) else { return }
            try? await Task.sleep(for: stepDuration)
            guard !Task.isCancelled else { return }
            currentStep = current + 1
        }
    }

    private func list(current: Int) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(steps.indices, id: \.self) { index in
                row(index, state: MultiStepLoaderLogic.state(ofStep: index, current: current, count: steps.count))
                    .id(index)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ index: Int, state: MultiStepLoaderStepState) -> some View {
        HStack(spacing: 12) {
            icon(for: state)
                .frame(width: iconSize, height: iconSize)
                .accessibilityHidden(true)

            Text(steps[index])
                .font(.body.weight(.semibold))
                .hidden()
                .accessibilityHidden(true)
                .overlay(alignment: .topLeading) {
                    Text(steps[index])
                        .font(state == .current ? .body.weight(.semibold) : .body)
                        .opacity(opacity(for: state))
                }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(state.title))
    }

    @ViewBuilder
    private func icon(for state: MultiStepLoaderStepState) -> some View {
        switch state {
        case .done:
            MultiStepLoaderDoneMark(tint: tint)
        case .current:
            ProgressView()
                .controlSize(.small)
                .tint(tint)
        case .upcoming:
            Circle()
                .strokeBorder(Color.primary.opacity(0.3), lineWidth: 1.5)
                .padding(3)
        }
    }

    private func opacity(for state: MultiStepLoaderStepState) -> Double {
        switch state {
        case .done: 0.6
        case .current: 1
        case .upcoming: 0.35
        }
    }

    private func scrollToStep(_ current: Int, animated: Bool) {
        guard let step = MultiStepLoaderLogic.visibleStep(current, count: steps.count) else { return }
        withAnimation(animated ? .snappy : nil) {
            position.scrollTo(id: step, anchor: .center)
        }
    }

    private func announce(_ current: Int) {
        guard !MultiStepLoaderLogic.isFinished(current, count: steps.count) else { return }
        AccessibilityNotification.Announcement(String(localized: steps[current])).post()
    }
}

/// Where one step of a ``MultiStepLoader`` stands.
nonisolated enum MultiStepLoaderStepState: Equatable {
    /// The step has finished.
    case done
    /// The step is running.
    case current
    /// The step has not started yet.
    case upcoming

    /// The state as VoiceOver reads it after the title of the step.
    var title: LocalizedStringResource {
        switch self {
        case .done: "Done"
        case .current: "In progress"
        case .upcoming: "Pending"
        }
    }
}

/// The rules of a ``MultiStepLoader`` that do not need a view.
nonisolated enum MultiStepLoaderLogic {
    /// The current step kept between 0 and `count`, where `count` means every step is done.
    static func clamped(_ current: Int, count: Int) -> Int {
        min(max(current, 0), count)
    }

    /// The state of the step at `index` while the step at `current` runs.
    static func state(ofStep index: Int, current: Int, count: Int) -> MultiStepLoaderStepState {
        let current = clamped(current, count: count)
        if index < current { return .done }
        return index == current ? .current : .upcoming
    }

    /// Whether every one of `count` steps is done.
    static func isFinished(_ current: Int, count: Int) -> Bool {
        clamped(current, count: count) == count
    }

    /// The step to keep in view: the current one, or the last once all are done, or `nil`
    /// when there are no steps.
    static func visibleStep(_ current: Int, count: Int) -> Int? {
        count == 0 ? nil : min(clamped(current, count: count), count - 1)
    }
}

private struct MultiStepLoaderDoneMark: View {
    let tint: Color

    @State private var isDrawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        MultiStepLoaderCheckmark()
            .trim(from: 0, to: isDrawn || reduceMotion ? 1 : 0)
            .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .background(tint.opacity(0.18), in: .circle)
            .environment(\.layoutDirection, .leftToRight)
            .onAppear {
                withAnimation(.easeOut(duration: 0.35)) {
                    isDrawn = true
                }
            }
    }
}

private nonisolated struct MultiStepLoaderCheckmark: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX + rect.width * 0.29, y: rect.minY + rect.height * 0.52))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.44, y: rect.minY + rect.height * 0.67))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.72, y: rect.minY + rect.height * 0.36))
        }
    }
}

// MARK: - Demo

struct MultiStepLoaderDemo: View {
    private let steps: [LocalizedStringResource] = [
        "Checking your cart",
        "Confirming the prices",
        "Reserving your items",
        "Processing the payment",
        "Sending your receipt",
    ]

    @State private var step = 0
    @State private var finishes = 0

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isPlaced: Bool {
        step >= steps.count
    }

    var body: some View {
        ZStack {
            orderCard

            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .accessibilityHidden(true)

            loaderCard
                .padding(24)
        }
        .animation(reduceMotion ? nil : .snappy, value: isPlaced)
        .sensoryFeedback(.success, trigger: finishes)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task(id: isPlaced) {
            while isAutoPlaying, isPlaced {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled, isAutoPlaying else { return }
                step = 0
            }
        }
    }

    private var loaderCard: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 12) {
                Image(systemName: isPlaced ? "checkmark.seal.fill" : "bag.fill")
                    .font(.title2)
                    .foregroundStyle(isPlaced ? .green : .indigo)
                    .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(isPlaced ? "Order placed" : "Placing your order")
                        .font(.title3.bold())

                    Text(isPlaced ? "Your receipt is on its way." : "This takes a few seconds.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .transaction { $0.animation = nil }
            }

            MultiStepLoader(steps: steps, currentStep: $step, stepDuration: .seconds(0.8)) {
                finishes += 1
            }

            Button {
                step = 0
            } label: {
                Label("Run again", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(!isPlaced)
        }
        .padding(24)
        .frame(maxWidth: 360)
        .background(.regularMaterial, in: .rect(cornerRadius: 28))
        .shadow(color: .black.opacity(0.2), radius: 30, y: 12)
    }

    private var orderCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Checkout")
                .font(.largeTitle.bold())

            VStack(spacing: 14) {
                item("Ceramic mug", systemImage: "mug.fill", color: .orange, price: 18)
                item("Linen notebook", systemImage: "book.closed.fill", color: .teal, price: 12)
                item("Desk lamp", systemImage: "lamp.desk.fill", color: .purple, price: 46)
            }
            .padding(18)
            .background(.background.secondary, in: .rect(cornerRadius: 20))

            HStack {
                Text("Total")
                    .font(.headline)

                Spacer()

                Text(76, format: .currency(code: "USD"))
                    .font(.headline)
            }
            .padding(.horizontal, 4)

            Spacer(minLength: 0)

            Text("Place order")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(.indigo, in: .capsule)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.background)
        .accessibilityHidden(true)
    }

    private func item(_ name: LocalizedStringResource, systemImage: String, color: Color, price: Double) -> some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(color.gradient, in: .rect(cornerRadius: 10))

            Text(name)

            Spacer()

            Text(price, format: .currency(code: "USD"))
                .foregroundStyle(.secondary)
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
    MultiStepLoaderDemo()
}
