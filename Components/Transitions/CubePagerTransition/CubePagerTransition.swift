// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum CubePagerTransitionLogic {
    static let maximumShade = 0.35

    /// The turn of a page around the vertical axis, in degrees, for its `offset` from the center in
    /// pages: positive toward trailing, and 1 or -1 a full page away. The far edge always recedes.
    static func angle(offset: Double) -> Double {
        guard offset.isFinite else { return 0 }
        return min(max(offset, -1), 1) * 90
    }

    /// The edge a page turns on: the one it shares with the page beside it, toward the center.
    static func anchor(offset: Double) -> UnitPoint {
        offset > 0 ? .leading : .trailing
    }

    /// How far a page is from the center, in pages, from its `minX` in the scroll view and its `width`.
    ///
    /// `minX` is measured from the left of the screen in both directions, so a right-to-left
    /// layout changes the sign to keep positive toward trailing.
    static func offset(minX: Double, width: Double, rightToLeft: Bool = false) -> Double {
        guard width > 0, minX.isFinite else { return 0 }
        return minX / width * (rightToLeft ? -1 : 1)
    }

    /// How much darker a page gets as it turns away, from 0 facing forward to ``maximumShade`` side on.
    static func shade(offset: Double) -> Double {
        guard offset.isFinite else { return 0 }
        return min(abs(offset), 1) * maximumShade
    }

    /// The page a paging scroll view rests on, from its horizontal `contentOffset` and the `width` of a page.
    static func settledPage(contentOffset: Double, width: Double, count: Int) -> Int {
        guard width > 0, contentOffset.isFinite else { return 0 }
        return clampedIndex(Int(min(max(contentOffset / width, -1), Double(count)).rounded()), count: count)
    }

    static func clampedIndex(_ index: Int, count: Int) -> Int {
        count > 0 ? min(max(index, 0), count - 1) : 0
    }
}

/// A horizontal pager whose pages turn like the faces of a cube.
///
/// Each view in `content` is a page, drawn at the full size of the pager. As the finger drags,
/// the current page turns away on its edge with perspective, darkening a little, while the next
/// one turns in; on release it settles on the nearest page. It is a paging scroll view, so a turn
/// can be caught and reversed halfway. In a right-to-left layout the pages and the turn mirror.
/// Black shows behind the turning faces. Every page is built at once, so keep it to a handful.
///
/// A row of dots at the bottom shows the position, and VoiceOver reads it as one adjustable
/// element: swipe up or down to change page. With Reduce Motion on, the pages slide flat.
struct CubePagerTransition<Content: View>: View {
    /// The position of the current page, from 0. The pager writes it when a page settles, and
    /// setting it turns the cube there. An index out of range shows the nearest page.
    @Binding var index: Int
    /// The pages, in order. Any views: each one fills the pager, so give it a background.
    @ViewBuilder var content: Content

    @State private var position: Int?
    private let dotsBottomPadding: CGFloat = 34
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        Group(subviews: content) { pages in
            let current = CubePagerTransitionLogic.clampedIndex(index, count: pages.count)
            let turns = !reduceMotion
            let rightToLeft = layoutDirection == .rightToLeft

            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(pages.indices, id: \.self) { page in
                        pages[page]
                            .containerRelativeFrame(.horizontal)
                            .frame(maxHeight: .infinity)
                            .accessibilityHidden(true, isEnabled: page != current)
                            .visualEffect { content, proxy in
                                let offset = CubePagerTransitionLogic.offset(
                                    minX: proxy.frame(in: .scrollView).minX,
                                    width: proxy.size.width,
                                    rightToLeft: rightToLeft
                                )
                                return content
                                    .brightness(turns ? -CubePagerTransitionLogic.shade(offset: offset) : 0)
                                    .rotation3DEffect(
                                        .degrees(turns ? CubePagerTransitionLogic.angle(offset: offset) : 0),
                                        axis: (0, 1, 0),
                                        anchor: CubePagerTransitionLogic.anchor(offset: offset),
                                        perspective: 0.5
                                    )
                            }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.paging)
            .modifier(CubePagerTransitionEdgeEffectHidden())
            .scrollPosition(id: $position)
            .onAppear { position = current }
            .onChange(of: current) {
                guard position != current else { return }
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.7)) { position = current }
            }
            .onChange(of: position) {
                if let position, position != current { index = position }
            }
            .onScrollPhaseChange { _, phase, context in
                guard phase == .idle else { return }
                position = CubePagerTransitionLogic.settledPage(
                    contentOffset: context.geometry.contentOffset.x,
                    width: context.geometry.containerSize.width,
                    count: pages.count
                )
            }
            .background(.black)
            .overlay(alignment: .bottom) {
                dots(current: current, count: pages.count)
            }
        }
    }

    private func dots(current: Int, count: Int) -> some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { dot in
                Capsule()
                    .fill(.white.opacity(dot == current ? 1 : 0.45))
                    .frame(width: dot == current ? 22 : 8, height: 8)
            }
        }
        .padding(10)
        .background(.black.opacity(0.5), in: .capsule)
        .padding(.bottom, dotsBottomPadding)
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: current)
        .accessibilityElement()
        .accessibilityLabel("Page")
        .accessibilityValue(count == 0 ? Text("None") : Text("\(current + 1) of \(count)"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: turn(to: current + 1, count: count)
            case .decrement: turn(to: current - 1, count: count)
            @unknown default: break
            }
        }
    }

    private func turn(to page: Int, count: Int) {
        index = CubePagerTransitionLogic.clampedIndex(page, count: count)
    }
}

private struct CubePagerTransitionEdgeEffectHidden: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.scrollEdgeEffectHidden()
        } else {
            content
        }
    }
}

// MARK: - Demo

struct CubePagerTransitionDemo: View {
    private struct Story: Identifiable {
        let id: String
        let chapter: String
        let line: String
        let symbol: String
        let colors: [Color]
    }

    private let stories = [
        Story(id: "Into the Dunes", chapter: "Day 1", line: "Sand, wind and a very long road.", symbol: "sun.dust.fill", colors: [.orange, .pink]),
        Story(id: "The Green Valley", chapter: "Day 2", line: "Rain all morning, rainbows all afternoon.", symbol: "leaf.fill", colors: [.mint, .teal]),
        Story(id: "Harbor Lights", chapter: "Day 3", line: "Boats, bells and dinner by the water.", symbol: "sailboat.fill", colors: [.cyan, .indigo]),
        Story(id: "Under the Stars", chapter: "Day 4", line: "No signal, a warm fire, a sky full of light.", symbol: "moon.stars.fill", colors: [.purple, .black]),
    ]

    @State private var index = 0
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        CubePagerTransition(index: $index) {
            ForEach(stories) { story in
                page(story)
            }
        }
        .ignoresSafeArea()
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            let order = [1, 2, 3, 2, 1, 0]
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                index = order[step]
                step = (step + 1) % order.count
            }
        }
    }

    private func page(_ story: Story) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: story.symbol)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 170, maxHeight: 170)
                .shadow(color: .black.opacity(0.2), radius: 20, y: 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityHidden(true)

            Text(story.chapter)
                .font(.subheadline.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.8))

            Text(story.id)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))

            Text(story.line)
                .foregroundStyle(.white.opacity(0.85))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 28)
        .padding(.top, 80)
        .padding(.bottom, 110)
        .background(LinearGradient(colors: story.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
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
    CubePagerTransitionDemo()
}
