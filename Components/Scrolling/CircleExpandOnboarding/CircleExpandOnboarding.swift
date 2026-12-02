// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// One page of a ``CircleExpandOnboarding``.
struct CircleExpandOnboardingPage {
    /// The name of the SF Symbol drawn above the title.
    var symbol: String
    /// The title, read as a header.
    var title: LocalizedStringResource
    /// The text under the title.
    var message: LocalizedStringResource
    /// The color that fills the page. Its text takes white or black, whichever reads better on it.
    var color: Color
}

nonisolated enum CircleExpandOnboardingMove: Equatable {
    case none, expand, crossfade
}

nonisolated enum CircleExpandOnboardingLogic {
    static func coveringRadius(from center: CGPoint, in size: CGSize) -> CGFloat {
        let dx = max(center.x, size.width - center.x)
        let dy = max(center.y, size.height - center.y)
        return hypot(dx, dy)
    }

    static func clampedIndex(_ index: Int, count: Int) -> Int {
        min(max(index, 0), max(count - 1, 0))
    }

    static func nextIndex(after index: Int, count: Int) -> Int? {
        let next = clampedIndex(index, count: count) + 1
        return next < count ? next : nil
    }

    static func move(from shown: Int, to requested: Int, count: Int, reduceMotion: Bool) -> CircleExpandOnboardingMove {
        guard count > 0 else { return .none }
        let from = clampedIndex(shown, count: count)
        let to = clampedIndex(requested, count: count)
        if from == to { return .none }
        return to > from && !reduceMotion ? .expand : .crossfade
    }
}

/// An onboarding flow where each page grows out of the Next button as a circle of its color.
///
/// The round button near the bottom wears the color of the next page. Tapping it grows that
/// color into a circle that covers the screen, while the symbol, the title and the text of the
/// new page slide in, and the button comes back in the color of the page after. Dots show the
/// position, Skip jumps to the last page, and on the last page the button reads `finishTitle`.
///
/// Moving forward, also from outside through `selection`, expands; moving back crossfades.
/// With Reduce Motion every change crossfades. Right to left, the content slides in from the
/// other side and the arrow points the other way. VoiceOver reads each page as one element and
/// announces the page number when it changes.
struct CircleExpandOnboarding: View {
    /// The pages, in order. With none, the view is empty.
    let pages: [CircleExpandOnboardingPage]
    /// The index of the page shown, from 0. Setting it moves the flow; an index out of range
    /// shows the nearest page.
    @Binding var selection: Int
    /// The text of the button on the last page.
    var finishTitle: LocalizedStringResource = "Get started"
    /// Runs each time the button on the last page is tapped.
    var onFinish: () -> Void = {}

    @State private var shown = 0
    @State private var incoming: Int?
    @State private var progress: CGFloat = 0
    @State private var isButtonShown = true

    @ScaledMetric(relativeTo: .title) private var buttonDiameter: CGFloat = 72
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let bottomPadding: CGFloat = 28
    private let slide: CGFloat = 120

    private var current: Int { CircleExpandOnboardingLogic.clampedIndex(shown, count: pages.count) }

    var body: some View {
        if pages.isEmpty {
            Color.clear
        } else {
            GeometryReader { proxy in
                let insets = proxy.safeAreaInsets
                let size = CGSize(width: proxy.size.width + insets.leading + insets.trailing, height: proxy.size.height + insets.top + insets.bottom)
                let center = CGPoint(x: size.width / 2, y: size.height - insets.bottom - bottomPadding - buttonDiameter / 2)
                let radius = CircleExpandOnboardingLogic.coveringRadius(from: center, in: size)
                let startScale = radius > 0 ? buttonDiameter / 2 / radius : 1

                ZStack {
                    pageLayer(current, insets: insets, shift: incoming == nil ? 0 : -progress * slide / 2)
                        .id(current)
                        .transition(.opacity)

                    if let incoming, incoming < pages.count {
                        pageLayer(incoming, insets: insets, shift: (1 - progress) * slide)
                            .mask {
                                Circle()
                                    .frame(width: radius * 2, height: radius * 2)
                                    .scaleEffect(startScale + (1 - startScale) * progress)
                                    .position(center)
                            }
                            .accessibilityHidden(true)
                            .id(incoming)
                            .onAppear(perform: expand)
                    }

                    actionButton
                        .scaleEffect(isButtonShown ? 1 : 0.01)
                        .opacity(isButtonShown ? 1 : 0)
                        .position(center)
                }
                .frame(width: size.width, height: size.height)
                .ignoresSafeArea()
            }
            .onAppear { shown = CircleExpandOnboardingLogic.clampedIndex(selection, count: pages.count) }
            .onChange(of: selection) { move() }
            .onChange(of: pages.count) { move() }
            .onChange(of: shown) { _, index in
                AccessibilityNotification.Announcement(String(localized: "Page \(index + 1) of \(pages.count)")).post()
            }
        }
    }

    private func pageLayer(_ index: Int, insets: EdgeInsets, shift: CGFloat) -> some View {
        let page = pages[index]
        let isLast = index == pages.count - 1

        return VStack(spacing: 0) {
            Button { selection = pages.count - 1 } label: {
                Text("Skip")
                    .font(.headline)
                    .padding(.horizontal, 20)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .trailing)
                .opacity(isLast ? 0 : 1)
                .disabled(isLast)
                .accessibilityHidden(isLast)

            ViewThatFits(in: .vertical) {
                CircleExpandOnboardingContent(page: page)
                ScrollView { CircleExpandOnboardingContent(page: page) }
            }
            .frame(maxHeight: .infinity)
            .offset(x: shift)

            dots(index)
                .padding(.bottom, bottomPadding * 2 + buttonDiameter)
        }
        .padding(insets)
        .foregroundStyle(CircleExpandOnboardingContrastingForeground(background: page.color))
        .background(page.color)
    }

    private func dots(_ index: Int) -> some View {
        HStack(spacing: 8) {
            ForEach(pages.indices, id: \.self) { dot in
                Capsule()
                    .fill(.foreground.opacity(dot == index ? 1 : 0.35))
                    .frame(width: dot == index ? 24 : 8, height: 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page")
        .accessibilityValue("\(index + 1) of \(pages.count)")
    }

    @ViewBuilder private var actionButton: some View {
        if let next = CircleExpandOnboardingLogic.nextIndex(after: current, count: pages.count) {
            Button { selection = next } label: {
                Image(systemName: "arrow.forward")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(CircleExpandOnboardingContrastingForeground(background: pages[next].color))
                    .frame(width: buttonDiameter, height: buttonDiameter)
                    .background(pages[next].color, in: .circle)
                    .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
            }
            .buttonStyle(.plain)
            .disabled(incoming != nil)
            .accessibilityLabel("Next page")
        } else {
            let color = pages[current].color
            Button(action: onFinish) {
                Text(finishTitle)
                    .font(.headline)
                    .foregroundStyle(CircleExpandOnboardingContrastingForeground(background: color, isInverted: true))
                    .padding(.horizontal, 36)
                    .frame(minHeight: 56)
                    .background(CircleExpandOnboardingContrastingForeground(background: color), in: .capsule)
            }
            .buttonStyle(.plain)
        }
    }

    private func move() {
        guard incoming == nil else { return }
        let target = CircleExpandOnboardingLogic.clampedIndex(selection, count: pages.count)
        switch CircleExpandOnboardingLogic.move(from: current, to: target, count: pages.count, reduceMotion: reduceMotion) {
        case .none:
            shown = current
        case .crossfade:
            withAnimation(.easeInOut(duration: 0.35)) { shown = target }
        case .expand:
            progress = 0
            isButtonShown = false
            incoming = target
        }
    }

    private func expand() {
        withAnimation(.easeInOut(duration: 0.7)) {
            progress = 1
        } completion: {
            guard let incoming else { return }
            shown = CircleExpandOnboardingLogic.clampedIndex(incoming, count: pages.count)
            self.incoming = nil
            progress = 0
            withAnimation(.spring(duration: 0.45, bounce: 0.4)) { isButtonShown = true }
            // The next circle has to appear in a later update, or it would start already grown.
            Task { move() }
        }
    }
}

private struct CircleExpandOnboardingContent: View {
    let page: CircleExpandOnboardingPage

    @ScaledMetric(relativeTo: .largeTitle) private var symbolSize: CGFloat = 64

    var body: some View {
        VStack(spacing: 28) {
            Image(systemName: page.symbol)
                .font(.system(size: symbolSize, weight: .semibold))
                .frame(width: symbolSize * 2, height: symbolSize * 2)
                .background(.foreground.opacity(0.14), in: .circle)
                .accessibilityHidden(true)

            VStack(spacing: 12) {
                Text(page.title)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(page.message)
                    .font(.title3)
                    .opacity(0.85)
            }
            .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// White or black, whichever reads better on `background`, or the other one when `isInverted`.
nonisolated struct CircleExpandOnboardingContrastingForeground: ShapeStyle {
    let background: Color
    var isInverted = false

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return (luminance > 0.5) != isInverted ? .black : .white
    }
}

// MARK: - Demo

struct CircleExpandOnboardingDemo: View {
    @State private var page = 0

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let pages = [
        CircleExpandOnboardingPage(symbol: "leaf.fill", title: "Grow a habit", message: "Pick one small thing and do it every day.", color: Color(red: 0.11, green: 0.55, blue: 0.53)),
        CircleExpandOnboardingPage(symbol: "calendar", title: "Plan your week", message: "Choose the days that fit, skip the rest.", color: Color(red: 0.98, green: 0.80, blue: 0.30)),
        CircleExpandOnboardingPage(symbol: "chart.line.uptrend.xyaxis", title: "Watch it add up", message: "Streaks and charts show how far you came.", color: Color(red: 0.36, green: 0.30, blue: 0.85)),
        CircleExpandOnboardingPage(symbol: "bell.badge.fill", title: "Gentle nudges", message: "A quiet reminder, only when you ask for one.", color: Color(red: 0.95, green: 0.42, blue: 0.38)),
    ]

    var body: some View {
        CircleExpandOnboarding(pages: pages, selection: $page, onFinish: { page = 0 })
            .gesture(DemoTouchObserver { isAutoPlaying = false })
            .task {
                guard !reduceMotion else { return }
                while isAutoPlaying {
                    try? await Task.sleep(for: .seconds(1.2))
                    guard !Task.isCancelled, isAutoPlaying else { return }
                    page = page < pages.count - 1 ? page + 1 : 0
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
    CircleExpandOnboardingDemo()
}
