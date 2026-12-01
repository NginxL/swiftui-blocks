// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A scroll view that opens with a hero whose artwork continues under the bars, mirrored and blurred
/// instead of stretched or cropped.
///
/// The background extension effect fills the safe area next to a view with mirrored, blurred copies
/// of it, but the content of a scroll view has no safe area. So the scroll view reaches under the top
/// bars and gives that room back to the hero as safe area, where the effect draws the artwork's
/// reflection behind the navigation bar. A copy of the artwork with the effect shows over a plain one
/// only while the artwork extends. The title area sits on a dark scrim at the foot of the artwork and
/// is drawn in white unless it sets its own style. VoiceOver reads the title as a header and skips the
/// artwork, which is decoration.
@available(iOS 26, *)
struct BackgroundExtensionHero<Artwork: View, Title: View, Content: View>: View {
    /// The least height of the artwork, in points, below the bars. It grows when a large text size needs more room for the title.
    var height: CGFloat = 360
    /// Whether the artwork extends under the bars. When `false`, the bars sit over the background and the artwork starts below them.
    var isExtended = true
    /// The picture of the hero, drawn edge to edge and clipped to the hero's frame.
    ///
    /// It is built twice, once plain and once with the effect, so two copies of any state or image load it holds run side by side.
    @ViewBuilder let artwork: () -> Artwork
    /// The text over the foot of the artwork, such as a name and a subtitle.
    @ViewBuilder let title: () -> Title
    /// What scrolls below the hero.
    @ViewBuilder let content: () -> Content

    @State private var topInset: CGFloat = 0
    @State private var pull: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                    .safeAreaPadding(.top, topInset + pull)
                    .padding(.top, -pull)
                content()
            }
        }
        .ignoresSafeArea(edges: .top)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { topInset = $0 }
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            max(0, -(geometry.contentOffset.y + geometry.contentInsets.top))
        } action: { _, newPull in
            pull = newPull
        }
    }

    private var hero: some View {
        title()
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 56)
            .padding(.bottom, 20)
            .background {
                LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, minHeight: height, alignment: .bottom)
            .background {
                // The effect stays on under an opacity, because iOS 26 does not draw it when `isEnabled` turns on later.
                ZStack {
                    artwork()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()

                    artwork()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                        .backgroundExtensionEffect()
                        .opacity(isExtended ? 1 : 0)
                }
                .accessibilityHidden(true)
            }
    }
}

// MARK: - Demo

@available(iOS 26, *)
struct BackgroundExtensionHeroDemo: View {
    @State private var isExtended = false
    @State private var isFavorite = false
    @State private var isPlaying = false
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var controlsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            : AnyLayout(HStackLayout(spacing: 12))
    }

    private let tracks = [
        ("Harbor Lights", "3:42"), ("Salt and Glass", "4:05"), ("Undertow", "3:18"),
        ("Paper Boats", "2:57"), ("Low Tide", "5:11"), ("Gulls at Noon", "3:36"),
        ("Night Ferry", "4:24"), ("Driftwood", "3:09"),
    ]

    var body: some View {
        NavigationStack {
            BackgroundExtensionHero(isExtended: isExtended) {
                BackgroundExtensionHeroDemoArtwork()
            } title: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Low Tide")
                        .font(.largeTitle.bold())
                    Text("The Coastal Hours · 2026")
                        .font(.headline)
                        .opacity(0.85)
                }
            } content: {
                VStack(spacing: 20) {
                    controlsLayout {
                        Button(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill") {
                            isPlaying.toggle()
                        }
                        .buttonStyle(.glassProminent)
                        .tint(.orange)

                        Toggle(isOn: $isExtended) {
                            Text("Extend artwork")
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }
                    .controlSize(.large)

                    VStack(spacing: 0) {
                        ForEach(Array(tracks.enumerated()), id: \.offset) { index, track in
                            HStack(spacing: 16) {
                                Text("\(index + 1)")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                Text(track.0)
                                Spacer()
                                Text(track.1)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 12)
                            .accessibilityElement(children: .combine)

                            if index < tracks.count - 1 {
                                Divider()
                            }
                        }
                    }
                }
                .padding(20)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(isFavorite ? "Remove from favorites" : "Add to favorites",
                           systemImage: isFavorite ? "heart.fill" : "heart") {
                        isFavorite.toggle()
                    }
                }
            }
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else {
                isExtended = true
                return
            }
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                isExtended.toggle()
            }
        }
    }
}

@available(iOS 26, *)
private struct BackgroundExtensionHeroDemoArtwork: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.95, green: 0.33, blue: 0.47), .orange, Color(red: 1, green: 0.84, blue: 0.5)],
                startPoint: .top,
                endPoint: .bottom
            )

            Circle()
                .fill(LinearGradient(colors: [.yellow, .orange], startPoint: .top, endPoint: .bottom))
                .frame(width: 190, height: 190)
                .offset(y: 10)

            VStack(spacing: 9) {
                ForEach(0..<6, id: \.self) { band in
                    Capsule()
                        .fill(Color.indigo.opacity(0.55 + Double(band) * 0.08))
                        .frame(height: 8 + CGFloat(band) * 5)
                }
            }
            .padding(.horizontal, -40)
            .frame(maxHeight: .infinity, alignment: .bottom)

            Circle()
                .stroke(.white.opacity(0.5), lineWidth: 3)
                .frame(width: 120, height: 120)
                .offset(x: -130, y: -110)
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

@available(iOS 26, *)
#Preview {
    BackgroundExtensionHeroDemo()
}
