// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum LiquidSwipePagerMove: Equatable {
    case none, flood, crossfade
}

/// The wave at one moment, in points measured from the trailing edge of the pager.
nonisolated struct LiquidSwipePagerWaveGeometry: Equatable {
    /// How far the flat body of the incoming page has advanced.
    var body: CGFloat
    /// How far the tip of the bulge reaches beyond the body.
    var reach: CGFloat
    /// Half the height of the bulge.
    var spread: CGFloat
    /// The height of the tip.
    var center: CGFloat
}

nonisolated enum LiquidSwipePagerLogic {
    static func clampedIndex(_ index: Int, count: Int) -> Int {
        count > 0 ? min(max(index, 0), count - 1) : 0
    }

    static func nextIndex(after index: Int, count: Int) -> Int? {
        let next = clampedIndex(index, count: count) + 1
        return next < count ? next : nil
    }

    /// From 0 at rest to 1 when the finger has crossed the whole width toward the leading edge.
    /// `translation` is in the reading direction, so a forward drag is negative.
    static func progress(translation: CGFloat, width: CGFloat) -> CGFloat {
        guard width > 0 else { return 0 }
        return min(max(-translation / width, 0), 1)
    }

    static func shouldCommit(progress: CGFloat, predictedProgress: CGFloat) -> Bool {
        progress > 0.35 || predictedProgress > 0.7
    }

    static func move(from shown: Int, to requested: Int, count: Int, reduceMotion: Bool) -> LiquidSwipePagerMove {
        guard count > 0 else { return .none }
        let from = clampedIndex(shown, count: count)
        let to = clampedIndex(requested, count: count)
        if to == from { return .none }
        return to == from + 1 && !reduceMotion ? .flood : .crossfade
    }

    /// The tip follows the finger, the bulge widens as it travels, and the body catches up late,
    /// covering the whole width at a progress of 1. A spring that overshoots past 0 shrinks the
    /// bulge but never turns it inward.
    static func wave(progress: CGFloat, touchY: CGFloat, size: CGSize, restReach: CGFloat, restSpread: CGFloat) -> LiquidSwipePagerWaveGeometry {
        let advance = max(progress, 0)
        let body = size.width * advance * advance * advance
        let reach = max(restReach + progress * size.width - body, 0)
        let spread = max(restSpread + progress * size.height * 0.7, restSpread * 0.5)
        let center = size.height > restSpread * 2
            ? min(max(touchY, restSpread), size.height - restSpread)
            : size.height / 2
        return LiquidSwipePagerWaveGeometry(body: body, reach: reach, spread: spread, center: center)
    }
}

/// The outline of the incoming page: a flat body on the trailing edge with a smooth bulge.
nonisolated struct LiquidSwipePagerWave: Shape {
    var progress: CGFloat
    var touchY: CGFloat
    var bulgeScale: CGFloat
    let restReach: CGFloat
    let restSpread: CGFloat

    var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(progress, AnimatablePair(touchY, bulgeScale)) }
        set {
            progress = newValue.first
            touchY = newValue.second.first
            bulgeScale = newValue.second.second
        }
    }

    var layoutDirectionBehavior: LayoutDirectionBehavior { .mirrors }

    func path(in rect: CGRect) -> Path {
        let wave = LiquidSwipePagerLogic.wave(
            progress: progress,
            touchY: touchY,
            size: rect.size,
            restReach: restReach * bulgeScale,
            restSpread: restSpread * bulgeScale
        )
        let base = rect.maxX - wave.body
        let tip = base - wave.reach
        let center = rect.minY + wave.center
        let (top, bottom) = (min(rect.minY, center - wave.spread), max(rect.maxY, center + wave.spread))
        let handle = wave.spread * 0.5

        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: top))
        path.addLine(to: CGPoint(x: base, y: top))
        path.addLine(to: CGPoint(x: base, y: center - wave.spread))
        path.addCurve(to: CGPoint(x: tip, y: center), control1: CGPoint(x: base, y: center - handle), control2: CGPoint(x: tip, y: center - handle))
        path.addCurve(to: CGPoint(x: base, y: center + wave.spread), control1: CGPoint(x: tip, y: center + handle), control2: CGPoint(x: base, y: center + handle))
        path.addLine(to: CGPoint(x: base, y: bottom))
        path.addLine(to: CGPoint(x: rect.maxX, y: bottom))
        path.closeSubpath()
        return path
    }
}

/// A pager whose next page pours in from the trailing edge as a liquid wave.
///
/// A small bulge with an arrow rests on the trailing edge. Drag it toward the leading edge and the
/// next page follows the finger as a wave centered on the height of the touch. Past about a third
/// of the width, or with a quick flick, the wave floods the pager and the next page becomes the
/// current one, with a new bulge for the page after it. Released earlier, the wave settles back.
/// Tapping the bulge, which VoiceOver reads as Next, or setting `index` to the following page
/// plays the same flood. Any other change of `index` crossfades, and the last page has no bulge.
///
/// The incoming page is real content seen through the wave, so give every page a background that
/// fills the pager. The pager reaches under the status bar and the home indicator where it touches
/// them, and passes their insets to each page as its safe area. In right-to-left layouts the wave
/// comes from the left edge. With Reduce Motion on, pages crossfade and the wave never shows.
struct LiquidSwipePager<Page: Identifiable, PageContent: View>: View {
    /// The items, one per page, in order.
    let pages: [Page]
    /// The position of the current page in `pages`. The pager writes it when a swipe completes, and an index out of range shows the nearest page.
    @Binding var index: Int
    /// The color of the arrow on the bulge, which is drawn over the edge of the next page.
    var arrowColor: Color = .white
    /// The view for a page, drawn at the full size of the pager.
    @ViewBuilder var content: (Page) -> PageContent

    private struct Drag: Equatable {
        var progress: CGFloat
        var y: CGFloat
    }

    @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.5, bounce: 0.4)))
    private var drag: Drag?
    @State private var shownIndex = 0
    @State private var isFlooding = false
    @State private var floodY: CGFloat?
    @State private var bulgeScale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    private let restReach: CGFloat = 34
    private let restSpread: CGFloat = 88
    private let restingHeight: CGFloat = 0.64
    private let touchWidth: CGFloat = 44
    private let space = "LiquidSwipePager"
    private let fadeDuration = 0.45

    private var bulgeAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.3) : .spring(duration: 0.5, bounce: 0.45)
    }

    /// The page being replaced stays opaque under the one fading in, so the background never shows through.
    private var holdUntilFaded: AnyTransition {
        .opacity.animation(.linear(duration: 0.01).delay(fadeDuration))
    }

    /// Gestures report screen points, but layout mirrors in right-to-left layouts: 1 or -1 converts between them.
    private var forward: CGFloat { layoutDirection == .rightToLeft ? -1 : 1 }

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let size = CGSize(width: proxy.size.width + insets.leading + insets.trailing, height: proxy.size.height + insets.top + insets.bottom)
            let current = LiquidSwipePagerLogic.clampedIndex(shownIndex, count: pages.count)
            let next = LiquidSwipePagerLogic.nextIndex(after: current, count: pages.count)
            let restY = LiquidSwipePagerLogic.wave(progress: 0, touchY: size.height * restingHeight, size: size, restReach: restReach, restSpread: restSpread).center
            let visible = pages.isEmpty ? [] : [current] + (next.map { [$0] } ?? [])

            ZStack {
                ForEach(visible, id: \.self) { pageIndex in
                    let isNext = pageIndex != current

                    content(pages[pageIndex])
                        .safeAreaPadding(insets)
                        .frame(width: size.width, height: size.height)
                        .mask {
                            if isNext {
                                LiquidSwipePagerWave(
                                    progress: isFlooding ? 1 : drag?.progress ?? 0,
                                    touchY: drag?.y ?? floodY ?? restY,
                                    bulgeScale: bulgeScale,
                                    restReach: restReach,
                                    restSpread: restSpread
                                )
                            } else {
                                Rectangle()
                            }
                        }
                        .opacity(isNext && reduceMotion ? 0 : 1)
                        .allowsHitTesting(!isNext)
                        .accessibilityHidden(isNext)
                        .zIndex(isNext ? 2 : 1)
                        .transition(.asymmetric(insertion: .opacity, removal: holdUntilFaded))
                }

                if let next {
                    bulgeButton(next: next, size: size)
                        .position(x: size.width - touchWidth / 2, y: restY)
                        .zIndex(3)
                }
            }
            .frame(width: size.width, height: size.height)
            .coordinateSpace(.named(space))
            .ignoresSafeArea(.container)
        }
        .onAppear {
            shownIndex = LiquidSwipePagerLogic.clampedIndex(index, count: pages.count)
        }
        .onChange(of: index) { sync() }
    }

    private func bulgeButton(next: Int, size: CGSize) -> some View {
        Button {
            index = next
        } label: {
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.heavy))
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .foregroundStyle(arrowColor)
                .scaleEffect(reduceMotion ? 1 : bulgeScale)
                .opacity(reduceMotion ? bulgeScale : 1)
                .animation(nil) { $0.opacity(drag == nil && !isFlooding ? 1 : 0) }
                .padding(.trailing, restReach * 0.32)
                .frame(width: touchWidth, height: restSpread * 1.2, alignment: .trailing)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Next")
        .allowsHitTesting(!isFlooding)
        .highPriorityGesture(dragGesture(next: next, width: size.width))
    }

    private func dragGesture(next: Int, width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named(space))
            .updating($drag) { value, state, _ in
                state = Drag(
                    progress: LiquidSwipePagerLogic.progress(translation: value.translation.width * forward, width: width),
                    y: value.location.y
                )
            }
            .onEnded { value in
                let progress = LiquidSwipePagerLogic.progress(translation: value.translation.width * forward, width: width)
                let predicted = LiquidSwipePagerLogic.progress(translation: value.predictedEndTranslation.width * forward, width: width)
                guard LiquidSwipePagerLogic.shouldCommit(progress: progress, predictedProgress: predicted) else { return }
                floodY = value.location.y
                index = next
                sync()
            }
    }

    private func sync() {
        guard !isFlooding else { return }
        let target = LiquidSwipePagerLogic.clampedIndex(index, count: pages.count)

        switch LiquidSwipePagerLogic.move(from: shownIndex, to: target, count: pages.count, reduceMotion: reduceMotion) {
        case .none:
            floodY = nil
        case .crossfade:
            var collapse = Transaction()
            collapse.disablesAnimations = true
            withTransaction(collapse) {
                floodY = nil
                bulgeScale = 0
            }
            withAnimation(.easeInOut(duration: fadeDuration)) {
                shownIndex = target
            } completion: {
                withAnimation(bulgeAnimation) { bulgeScale = 1 }
            }
        case .flood:
            withAnimation(.spring(duration: 0.75, bounce: 0.15)) {
                isFlooding = true
            } completion: {
                var settle = Transaction()
                settle.disablesAnimations = true
                withTransaction(settle) {
                    shownIndex = target
                    isFlooding = false
                    floodY = nil
                    bulgeScale = 0
                }
                withAnimation(bulgeAnimation) { bulgeScale = 1 }
                sync()
            }
        }
    }
}

// MARK: - Demo

struct LiquidSwipePagerDemo: View {
    private struct Slide: Identifiable {
        let id: Int
        let title: LocalizedStringResource
        let message: LocalizedStringResource
        let symbol: String
        let colors: [Color]
    }

    private let slides = [
        Slide(id: 0, title: "Wake up gently", message: "Sunrise alarms that brighten the room before they ring.", symbol: "sunrise.fill",
              colors: [Color(hue: 0.03, saturation: 0.72, brightness: 0.96), Color(hue: 0.94, saturation: 0.7, brightness: 0.82)]),
        Slide(id: 1, title: "Grow small habits", message: "Tiny daily goals that add up to something big.", symbol: "leaf.fill",
              colors: [Color(hue: 0.45, saturation: 0.8, brightness: 0.66), Color(hue: 0.53, saturation: 0.85, brightness: 0.62)]),
        Slide(id: 2, title: "Stay in flow", message: "Focus sessions that silence everything else.", symbol: "water.waves",
              colors: [Color(hue: 0.6, saturation: 0.78, brightness: 0.88), Color(hue: 0.68, saturation: 0.72, brightness: 0.66)]),
        Slide(id: 3, title: "You're all set", message: "Your first week is ready whenever you are.", symbol: "sparkles",
              colors: [Color(hue: 0.8, saturation: 0.62, brightness: 0.72), Color(hue: 0.9, saturation: 0.66, brightness: 0.8)]),
    ]

    @State private var index = 0
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        LiquidSwipePager(pages: slides, index: $index) { slide in
            page(slide)
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                index = index < slides.count - 1 ? index + 1 : 0
            }
        }
    }

    private func page(_ slide: Slide) -> some View {
        ZStack {
            LinearGradient(colors: slide.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            VStack(spacing: dynamicTypeSize.isAccessibilitySize ? 14 : 24) {
                HStack {
                    Spacer()
                    if slide.id < slides.count - 1 {
                        Button {
                            index = slides.count - 1
                        } label: {
                            Text("Skip")
                                .font(.headline)
                                .padding(13)
                                .contentShape(.rect)
                                .padding(-13)
                        }
                    }
                }
                .frame(minHeight: 44)

                Spacer()

                Image(systemName: slide.symbol)
                    .font(.system(size: dynamicTypeSize.isAccessibilitySize ? 40 : 64, weight: .semibold))
                    .frame(width: dynamicTypeSize.isAccessibilitySize ? 92 : 150, height: dynamicTypeSize.isAccessibilitySize ? 92 : 150)
                    .background(.white.opacity(0.18), in: .circle)
                    .accessibilityHidden(true)

                VStack(spacing: 10) {
                    Text(slide.title)
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text(slide.message)
                        .font(.title3)
                        .opacity(0.85)
                }
                .multilineTextAlignment(.center)

                Spacer()

                HStack(spacing: 8) {
                    ForEach(slides) { dot in
                        Capsule()
                            .fill(.white.opacity(dot.id == slide.id ? 1 : 0.4))
                            .frame(width: dot.id == slide.id ? 24 : 8, height: 8)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("Page \(slide.id + 1) of \(slides.count)")

                Group {
                    if slide.id == slides.count - 1 {
                        Button("Start over") { index = 0 }
                            .font(.headline)
                            .buttonStyle(.bordered)
                            .controlSize(.large)
                            .tint(.white)
                    } else {
                        Text("Pull the edge to continue")
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .opacity(0.75)
                    }
                }
                .frame(minHeight: 50)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 32)
            .padding(.bottom, 12)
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
    LiquidSwipePagerDemo()
}
