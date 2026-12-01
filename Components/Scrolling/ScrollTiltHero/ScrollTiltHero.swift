// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A headline over a device-like card that turns to face the viewer as the page scrolls.
///
/// Put it first in a vertical `ScrollView`. The card starts leaning back and a little smaller;
/// over the first `distance` points of scrolling it turns flat, grows to its full width and its
/// shadow softens, while the headline moves up and fades a little. It follows the scroll position
/// both ways and has no animation of its own.
///
/// With Reduce Motion on, the card is flat from the start and the headline stays still.
struct ScrollTiltHero<Headline: View, Screen: View>: View {
    /// How far the card leans back before scrolling.
    var startTilt: Angle = .degrees(20)
    /// The size of the card before scrolling, from 0 to 1, where 1 is its full width.
    var startScale: Double = 0.86
    /// How many points of scrolling turn the card flat.
    var distance: Double = 200
    /// The text above the card.
    @ViewBuilder var headline: () -> Headline
    /// What the card shows, clipped to its rounded screen.
    @ViewBuilder var screen: () -> Screen

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let tilt = startTilt.degrees
        let scale = startScale
        let distance = distance
        let reduceMotion = reduceMotion

        VStack(spacing: 24) {
            headline()
                .visualEffect { content, geometry in
                    let pose = ScrollTiltHeroLogic.pose(geometry, tilt, scale, distance, reduceMotion)
                    return content
                        .offset(y: pose.headlineOffset)
                        .opacity(pose.headlineOpacity)
                }

            screen()
                .frame(maxWidth: .infinity)
                .clipShape(.rect(cornerRadius: 26, style: .continuous))
                .padding(10)
                .background(
                    LinearGradient(colors: [Color(white: 0.22), Color(white: 0.1)], startPoint: .top, endPoint: .bottom),
                    in: .rect(cornerRadius: 36, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 36, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                }
                .background {
                    RoundedRectangle(cornerRadius: 36, style: .continuous)
                        .fill(.black)
                        .visualEffect { content, geometry in
                            let pose = ScrollTiltHeroLogic.pose(geometry, tilt, scale, distance, reduceMotion)
                            return content
                                .blur(radius: pose.shadowRadius)
                                .offset(y: pose.shadowOffset)
                                .opacity(pose.shadowOpacity)
                        }
                }
                .visualEffect { content, geometry in
                    let pose = ScrollTiltHeroLogic.pose(geometry, tilt, scale, distance, reduceMotion)
                    return content
                        .scaleEffect(pose.scale)
                        .rotation3DEffect(.degrees(pose.tilt), axis: (x: 1, y: 0, z: 0), anchor: .center)
                }
        }
        .coordinateSpace(.named(ScrollTiltHeroLogic.coordinateSpace))
    }
}

/// The look of the hero at one scroll position.
nonisolated struct ScrollTiltHeroPose: Equatable {
    /// How far the card leans back, in degrees.
    var tilt: Double
    /// The size of the card, where 1 is its full width.
    var scale: Double
    /// How far the headline has moved, in points. Negative is up.
    var headlineOffset: Double
    /// The opacity of the headline, from 0 to 1.
    var headlineOpacity: Double
    /// The opacity of the shadow under the card.
    var shadowOpacity: Double
    /// The blur of the shadow under the card, in points.
    var shadowRadius: Double
    /// How far the shadow falls below the card, in points.
    var shadowOffset: Double
}

/// The scroll math of ``ScrollTiltHero``, apart from the view so it can be tested.
nonisolated enum ScrollTiltHeroLogic {
    static let coordinateSpace = "ScrollTiltHero"
    private static let headlineLift = 56.0
    private static let headlineFade = 0.35

    /// How far through its distance the page has scrolled, from 0 to 1.
    static func progress(scrolled: Double, distance: Double) -> Double {
        guard distance > 0 else { return 1 }
        return min(max(scrolled / distance, 0), 1)
    }

    /// The pose of the hero after scrolling `scrolled` points, clamped to the start and the end.
    static func pose(scrolled: Double, distance: Double, startTilt: Double, startScale: Double, reduceMotion: Bool = false) -> ScrollTiltHeroPose {
        let progress = reduceMotion ? 1 : progress(scrolled: scrolled, distance: distance)
        let remaining = 1 - progress
        let lowestScale = min(max(startScale, 0), 1)
        return ScrollTiltHeroPose(
            tilt: startTilt * remaining,
            scale: 1 - (1 - lowestScale) * remaining,
            headlineOffset: reduceMotion ? 0 : -headlineLift * progress,
            headlineOpacity: reduceMotion ? 1 : 1 - headlineFade * progress,
            shadowOpacity: 0.12 + 0.22 * remaining,
            shadowRadius: 16 + 14 * remaining,
            shadowOffset: 10 + 26 * remaining
        )
    }

    fileprivate static func pose(_ geometry: GeometryProxy, _ tilt: Double, _ scale: Double, _ distance: Double, _ reduceMotion: Bool) -> ScrollTiltHeroPose {
        let heroTop = geometry.frame(in: .scrollView).minY - geometry.frame(in: .named(coordinateSpace)).minY
        return pose(scrolled: -heroTop, distance: distance, startTilt: tilt, startScale: scale, reduceMotion: reduceMotion)
    }
}

// MARK: - Demo

struct ScrollTiltHeroDemo: View {
    @State private var position = ScrollPosition(y: 0)
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title3) private var featureTile = 48.0

    var body: some View {
        ScrollView {
            VStack(spacing: 44) {
                ScrollTiltHero {
                    VStack(spacing: 12) {
                        Text("New in Pulse 3")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.indigo)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(.indigo.opacity(0.12), in: .capsule)

                        Text("Your week,\nat a glance")
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))

                        Text("Every workout, streak and rest day in one calm screen.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.top, 12)
                } screen: {
                    ScrollTiltHeroDemoScreen()
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                }

                VStack(alignment: .leading, spacing: 28) {
                    feature("Plan around your days", text: "Pulse spreads your goals across the week and moves them when life gets busy.", symbol: "calendar", color: .indigo)
                    feature("See what changed", text: "A short summary each Sunday shows where you grew and where you rested.", symbol: "chart.line.uptrend.xyaxis", color: .teal)
                    feature("Rest counts too", text: "Recovery days keep your streak, because sleeping well is part of training.", symbol: "moon.zzz.fill", color: .orange)
                    feature("Private by design", text: "Your activity stays on this device unless you choose to share it.", symbol: "lock.fill", color: .pink)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .scrollPosition($position)
        .background {
            LinearGradient(colors: [.indigo.opacity(0.16), .clear], startPoint: .top, endPoint: .center)
                .background(Color(.systemBackground))
                .ignoresSafeArea()
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            await autoScroll()
        }
    }

    private func feature(_ title: LocalizedStringKey, text: LocalizedStringKey, symbol: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(color)
                .frame(width: featureTile, height: featureTile)
                .background(color.opacity(0.14), in: .rect(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // Only the demo scrolls by itself: down past the distance, a short pause, then back up.
    private func autoScroll() async {
        var time = 0.0
        while isAutoPlaying {
            try? await Task.sleep(for: .milliseconds(16))
            guard !Task.isCancelled, isAutoPlaying else { return }
            time = (time + 0.016).truncatingRemainder(dividingBy: 4)
            let phase = min(max(time - 0.8, 0), 1.3) / 1.3
            let back = min(max(time - 2.5, 0), 1.3) / 1.3
            let eased = (1 - cos(.pi * phase)) / 2 - (1 - cos(.pi * back)) / 2
            position.scrollTo(y: 200 * eased)
        }
    }
}

private struct ScrollTiltHeroDemoScreen: View {
    private let hours: [Double] = [0.6, 0.9, 0.4, 1, 0.75, 0.3, 0.55]
    private let days = ["M", "T", "W", "T", "F", "S", "S"]
    @ScaledMetric(relativeTo: .subheadline) private var iconSize = 34.0

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("This week")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("5 h 48 min")
                        .font(.system(.title, design: .rounded, weight: .bold))
                }
                Spacer()
                Image(systemName: "figure.run.circle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.indigo)
            }

            HStack(alignment: .bottom, spacing: 10) {
                ForEach(hours.indices, id: \.self) { index in
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(index == 3 ? AnyShapeStyle(.indigo.gradient) : AnyShapeStyle(.indigo.opacity(0.25)))
                            .frame(height: 110 * hours[index])
                        Text(days[index])
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(height: 130, alignment: .bottom)

            VStack(spacing: 0) {
                row("Morning run", detail: "5.2 km", symbol: "figure.run", color: .indigo)
                Divider().padding(.leading, iconSize + 12)
                row("Yoga", detail: "40 min", symbol: "figure.yoga", color: .teal)
                Divider().padding(.leading, iconSize + 12)
                row("Bike to work", detail: "12 km", symbol: "bicycle", color: .orange)
            }
            .padding(.horizontal, 12)
            .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 16, style: .continuous))
        }
        .padding(18)
        .background(Color(.systemBackground))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("App screen: this week, 5 hours 48 minutes of activity, with a chart by day and three recent workouts")
    }

    private func row(_ title: LocalizedStringKey, detail: LocalizedStringKey, symbol: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.subheadline)
                .foregroundStyle(.white)
                .frame(width: iconSize, height: iconSize)
                .background(color.gradient, in: .circle)
            Text(title)
                .font(.subheadline.weight(.medium))
            Spacer()
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 10)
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
    ScrollTiltHeroDemo()
}
