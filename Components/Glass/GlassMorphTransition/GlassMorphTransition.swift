// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// The way the glass of a piece appears and disappears in a ``GlassMorphTransition``.
@available(iOS 26, *)
nonisolated enum GlassMorphTransitionStyle: String, CaseIterable, Identifiable, Sendable {
    /// The new glass grows out of the nearest glass shape, and old glass melts back into it.
    case matchedGeometry
    /// The glass fades and blurs in or out where it stands, without borrowing another shape.
    case materialize
    /// The glass appears and disappears at once.
    case identity

    var id: Self { self }

    /// The name shown for the style.
    var title: LocalizedStringResource {
        switch self {
        case .matchedGeometry: "Matched"
        case .materialize: "Materialize"
        case .identity: "Identity"
        }
    }

    /// The SwiftUI transition the style stands for.
    var transition: GlassEffectTransition {
        switch self {
        case .matchedGeometry: .matchedGeometry
        case .materialize: .materialize
        case .identity: .identity
        }
    }
}

@available(iOS 26, *)
nonisolated enum GlassMorphTransitionLogic {
    static func resolvedStyle(_ style: GlassMorphTransitionStyle, reduceMotion: Bool) -> GlassMorphTransitionStyle {
        reduceMotion ? .materialize : style
    }
}

/// One tool of a ``GlassMorphTransition``: an icon with a name and what a tap on it does.
@available(iOS 26, *)
struct GlassMorphTransitionPiece: Identifiable {
    /// The identity of the piece, unique within the row.
    let id: String
    /// The name VoiceOver reads for the icon.
    let title: LocalizedStringResource
    /// The SF Symbol drawn on the piece.
    let systemImage: String
    /// What a tap on the piece does.
    let action: () -> Void
}

/// A row of Liquid Glass tools that sits as one capsule and splits into a glass circle per tool.
///
/// Merging and splitting removes one set of glass shapes and inserts the other inside a
/// `GlassEffectContainer`, so the ``style`` decides how the glass changes: matched geometry
/// grows the circles out of the capsule and melts them back, materialize blurs each shape in
/// and out where it stands, and identity swaps them at once. The row animates a change of
/// ``isSplit`` by itself, with a spring. With Reduce Motion every style fades. The tools follow
/// the layout direction, and the icons stop growing at the largest standard text size so the
/// row stays on screen.
@available(iOS 26, *)
struct GlassMorphTransition: View {
    nonisolated private enum GlassID: Hashable, Sendable {
        case merged
        case piece(String)
    }

    /// The tools, from leading to trailing.
    let pieces: [GlassMorphTransitionPiece]
    /// Whether each tool stands in its own glass circle, or all share one capsule.
    let isSplit: Bool
    /// How the glass changes when ``isSplit`` changes.
    var style: GlassMorphTransitionStyle = .matchedGeometry
    /// The distance between the split circles, in points.
    var spacing: CGFloat = 14

    @Namespace private var namespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let transition = GlassMorphTransitionLogic.resolvedStyle(style, reduceMotion: reduceMotion).transition

        GlassEffectContainer(spacing: spacing) {
            if isSplit {
                HStack(spacing: spacing) {
                    ForEach(pieces) { piece in
                        button(for: piece)
                            .glassEffect(.regular.interactive(), in: .circle)
                            .glassEffectID(GlassID.piece(piece.id), in: namespace)
                            .glassEffectTransition(transition)
                    }
                }
            } else {
                HStack(spacing: 0) {
                    ForEach(pieces) { button(for: $0) }
                }
                .glassEffect(.regular.interactive(), in: .capsule)
                .glassEffectID(GlassID.merged, in: namespace)
                .glassEffectTransition(transition)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(duration: 0.5, bounce: 0.25), value: isSplit)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func button(for piece: GlassMorphTransitionPiece) -> some View {
        Button(action: piece.action) {
            GlassMorphTransitionIcon(systemImage: piece.systemImage)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(piece.title))
    }
}

@available(iOS 26, *)
private struct GlassMorphTransitionIcon: View {
    let systemImage: String

    @ScaledMetric(relativeTo: .title2) private var size = 60.0

    var body: some View {
        Image(systemName: systemImage)
            .font(.title2.weight(.semibold))
            .frame(width: size, height: size)
            .contentShape(.circle)
    }
}

// MARK: - Demo

@available(iOS 26, *)
struct GlassMorphTransitionDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var isSplit = false
    @State private var style = GlassMorphTransitionStyle.matchedGeometry
    @State private var lastTool: LocalizedStringResource = "Pick a tool"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var pieces: [GlassMorphTransitionPiece] {
        [
            GlassMorphTransitionPiece(id: "crop", title: "Crop", systemImage: "crop") { lastTool = "Crop" },
            GlassMorphTransitionPiece(id: "adjust", title: "Adjust", systemImage: "slider.horizontal.3") { lastTool = "Adjust" },
            GlassMorphTransitionPiece(id: "filters", title: "Filters", systemImage: "circle.lefthalf.filled") { lastTool = "Filters" },
            GlassMorphTransitionPiece(id: "enhance", title: "Enhance", systemImage: "wand.and.stars") { lastTool = "Enhance" },
        ]
    }

    var body: some View {
        ZStack {
            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [0.6, 0.45], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1],
                ],
                colors: [
                    .indigo, .purple, .pink,
                    .blue, .orange, .red,
                    .teal, .mint, .yellow,
                ]
            )
            .ignoresSafeArea()

            VStack(spacing: 32) {
                VStack(spacing: 6) {
                    Text("Glass transitions")
                        .font(.largeTitle.bold())

                    Text(lastTool)
                        .font(.headline)
                        .opacity(0.8)
                }
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

                GlassMorphTransition(pieces: pieces, isSplit: isSplit, style: style)
                    .frame(minHeight: 80)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 16) {
                Picker("Transition", selection: $style) {
                    ForEach(GlassMorphTransitionStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.segmented)

                Button {
                    isSplit.toggle()
                } label: {
                    Text(isSplit ? "Merge" : "Split")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
            }
            .padding(24)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }

            let styles = GlassMorphTransitionStyle.allCases
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(0.5))
                guard !Task.isCancelled, isAutoPlaying else { return }
                isSplit = true

                try? await Task.sleep(for: .seconds(1.0))
                guard !Task.isCancelled, isAutoPlaying else { return }
                isSplit = false

                try? await Task.sleep(for: .seconds(0.9))
                guard !Task.isCancelled, isAutoPlaying else { return }
                style = styles[((styles.firstIndex(of: style) ?? 0) + 1) % styles.count]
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

@available(iOS 26, *)
#Preview {
    GlassMorphTransitionDemo()
}
