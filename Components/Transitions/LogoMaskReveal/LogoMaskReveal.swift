// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A launch-style reveal that opens the content through a logo growing past the edges of the screen.
///
/// The screen starts as `cover` with the logo in the middle. When `trigger` changes, the logo pulses,
/// shrinks a little and grows into a window onto the content, which settles from slightly large to its
/// real size. The logo is the mask, so any shape works: a `Shape`, or a symbol such as
/// `Image(systemName: "leaf.fill").resizable().scaledToFit()`. The logo grows from `anchor` until the
/// solid area around it reaches every corner, so a symbol with holes or thin strokes needs an `anchor`
/// and a `solidRadius` that sit inside its filled part. The cover fills the space the reveal is given,
/// past the safe area, whatever the size of the content.
///
/// With Reduce Motion on, the cover fades out instead. VoiceOver skips the cover and reaches the content
/// when the reveal ends. The logo is not mirrored in a right-to-left layout.
struct LogoMaskReveal<Logo: View, Content: View, Trigger: Equatable>: View {
    /// The color that covers the screen until the reveal. The logo is drawn on it in white or black, whichever reads better.
    var cover: Color
    /// The width and height of the logo before it grows, in points.
    var logoSize: CGFloat
    /// The point of the logo that stays still while it grows, in the unit square of its frame.
    ///
    /// Choose a point inside the filled part of the logo, away from holes and thin strokes, such as the
    /// blade of a leaf rather than its vein. It is not mirrored in a right-to-left layout.
    var anchor: UnitPoint
    /// The radius of the filled area around `anchor`, as a fraction of the logo's side, from 0 to 0.5.
    ///
    /// The logo grows until a circle of this radius reaches every corner of the screen. 0.5 suits a logo
    /// that is solid out to its frame, such as a circle around its center; a thin or hollow shape needs
    /// less. Too large a value leaves bits of cover at the end, which fade out.
    var solidRadius: CGFloat
    /// A value that plays the reveal each time it changes, like a flag set when the app has loaded or a count of replays.
    ///
    /// The cover stays until it changes for the first time. A change during a reveal starts it again.
    var trigger: Trigger
    /// Called once the cover is gone, and not for a reveal that a new change of `trigger` cut short.
    var onReveal: () -> Void
    /// The shape that pulses and then opens the content.
    @ViewBuilder var logo: Logo
    /// The first screen of the app, seen through the logo.
    @ViewBuilder var content: Content

    @State private var phase = LogoMaskRevealPhase.covered
    @State private var plays = 0
    @State private var played = 0
    @State private var screen = CGSize.zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let overshoot: CGFloat = 1.8

    /// Creates a reveal of `content` through `logo`.
    ///
    /// - Parameters:
    ///   - cover: The color that covers the screen until the reveal.
    ///   - logoSize: The width and height of the logo before it grows, in points.
    ///   - anchor: The point inside the filled part of the logo that stays still while it grows.
    ///   - solidRadius: The radius of the filled area around `anchor`, as a fraction of the logo's side.
    ///   - trigger: A value that plays the reveal each time it changes.
    ///   - onReveal: Called once the cover is gone.
    ///   - logo: The shape that opens the content. Only its outline matters for the window.
    ///   - content: The screen behind the cover.
    init(
        cover: Color,
        logoSize: CGFloat = 120,
        anchor: UnitPoint = .center,
        solidRadius: CGFloat = 0.5,
        trigger: Trigger,
        onReveal: @escaping () -> Void = {},
        @ViewBuilder logo: () -> Logo,
        @ViewBuilder content: () -> Content
    ) {
        self.cover = cover
        self.logoSize = logoSize
        self.anchor = anchor
        self.solidRadius = solidRadius
        self.trigger = trigger
        self.onReveal = onReveal
        self.logo = logo()
        self.content = content()
    }

    var body: some View {
        let isRevealed = phase == .revealed
        let contentScale = reduceMotion ? 1 : phase.contentScale

        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(phase == .covered ? nil : .easeOut(duration: 0.9)) { $0.scaleEffect(contentScale) }
            .allowsHitTesting(isRevealed)
            .accessibilityHidden(!isRevealed)
            .overlay {
                if !isRevealed {
                    coverView
                        .id(played)
                        .transition(.opacity)
                }
            }
            .onChange(of: trigger) { plays += 1 }
            .task(id: plays) {
                guard plays > played || (plays > 0 && !isRevealed) else { return }
                played = plays
                await play()
            }
    }

    private var coverView: some View {
        let logoFrame = CGSize(width: logoSize, height: logoSize)
        let full = LogoMaskRevealLogic.coverScale(logo: logoFrame, in: screen, anchor: anchor, solidRadius: solidRadius) * overshoot
        let scale = reduceMotion ? 1 : phase.logoScale(full: full)
        let showsSolidLogo = phase.showsSolidLogo

        return ZStack {
            cover
                .mask {
                    ZStack {
                        Rectangle()
                        sizedLogo
                            .scaleEffect(scale, anchor: anchor)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                }

            sizedLogo
                .foregroundStyle(LogoMaskRevealContrastingForeground(background: cover))
                .animation(.easeOut(duration: 0.12)) { $0.opacity(showsSolidLogo ? 1 : 0) }
                .scaleEffect(scale, anchor: anchor)
        }
        .environment(\.layoutDirection, .leftToRight)
        .ignoresSafeArea()
        .onGeometryChange(for: CGSize.self) { $0.size } action: { screen = $0 }
        .accessibilityHidden(true)
    }

    private var sizedLogo: some View {
        logo
            .frame(width: logoSize, height: logoSize)
    }

    private func play() async {
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) { phase = .covered }
        for step in LogoMaskRevealLogic.timeline(reduceMotion: reduceMotion) {
            if step != .covered {
                withAnimation(step.animation) { phase = step }
            }
            try? await Task.sleep(for: .seconds(step.duration))
            guard !Task.isCancelled else { return }
        }
        AccessibilityNotification.LayoutChanged().post()
        onReveal()
    }
}

/// A step of the reveal, from the solid cover to the open content.
nonisolated enum LogoMaskRevealPhase: CaseIterable, Sendable {
    case covered, swell, shrink, expand, revealed

    /// How long until the next step, in seconds. The cover holds still for the first one.
    var duration: Double {
        switch self {
        case .covered: 0.35
        case .swell: 0.22
        case .shrink: 0.2
        case .expand: 0.45
        case .revealed: 0.35
        }
    }

    /// The curve that leads into the step. The growth runs past its step, so the cover fades while it still grows.
    var animation: Animation {
        switch self {
        case .covered: .linear(duration: duration)
        case .swell: .easeOut(duration: duration)
        case .shrink: .easeInOut(duration: duration)
        case .expand: .easeIn(duration: 0.65)
        case .revealed: .easeOut(duration: duration)
        }
    }

    /// The scale of the logo, where `full` is the scale that takes it past the edges.
    func logoScale(full: CGFloat) -> CGFloat {
        switch self {
        case .covered: 1
        case .swell: 1.12
        case .shrink: 0.86
        case .expand, .revealed: full
        }
    }

    /// Whether the logo is still drawn solid, before it opens into a window.
    var showsSolidLogo: Bool {
        switch self {
        case .covered, .swell, .shrink: true
        case .expand, .revealed: false
        }
    }

    /// The scale of the content, which settles to its real size as the window opens.
    var contentScale: CGFloat {
        showsSolidLogo ? 1.1 : 1
    }
}

nonisolated enum LogoMaskRevealLogic {
    /// The scale at which the solid circle around `anchor`, in a logo of `logo` size centered in `container`, reaches every corner.
    ///
    /// `anchor` is in the unit square of the logo and `solidRadius` a fraction of its shorter side. It never
    /// goes below 1, and is 1 for an empty logo.
    static func coverScale(logo: CGSize, in container: CGSize, anchor: UnitPoint = .center, solidRadius: CGFloat = 0.5) -> CGFloat {
        let radius = min(logo.width, logo.height) * solidRadius
        guard radius > 0 else { return 1 }
        let x = container.width / 2 + (anchor.x - 0.5) * logo.width
        let y = container.height / 2 + (anchor.y - 0.5) * logo.height
        let farthest = hypot(max(x, container.width - x), max(y, container.height - y))
        return max(farthest / radius, 1)
    }

    /// The steps the reveal goes through. With Reduce Motion, the cover only fades.
    static func timeline(reduceMotion: Bool) -> [LogoMaskRevealPhase] {
        reduceMotion ? [.covered, .revealed] : LogoMaskRevealPhase.allCases
    }
}

nonisolated struct LogoMaskRevealContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct LogoMaskRevealDemo: View {
    @State private var replays = 0
    @State private var usesBolt = false
    @State private var isRevealed = false

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        LogoMaskReveal(
            cover: usesBolt ? Color(red: 1, green: 0.8, blue: 0.16) : Color(red: 0.1, green: 0.47, blue: 0.3),
            anchor: usesBolt ? UnitPoint(x: 0.57, y: 0.54) : UnitPoint(x: 0.4, y: 0.64),
            solidRadius: usesBolt ? 0.1 : 0.14,
            trigger: replays,
            onReveal: { isRevealed = true }
        ) {
            Image(systemName: usesBolt ? "bolt.fill" : "leaf.fill")
                .resizable()
                .scaledToFit()
        } content: {
            home
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            replay()

            while isAutoPlaying && !reduceMotion {
                try? await Task.sleep(for: .seconds(6))
                guard !Task.isCancelled, isAutoPlaying, !reduceMotion else { return }
                replay()
            }
        }
    }

    private func replay() {
        if replays > 0 { usesBolt.toggle() }
        isRevealed = false
        replays += 1
    }

    private var home: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let header = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        let stats = isLarge ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Good morning")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("Home")
                            .font(.largeTitle.bold())
                    }
                    Spacer(minLength: 0)
                    Button("Replay", systemImage: "arrow.counterclockwise", action: replay)
                        .buttonStyle(.bordered)
                        .disabled(!isRevealed)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Label("Solar today", systemImage: "sun.max.fill")
                        .font(.headline)
                    Text("12.4 kWh")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("Up 18% on yesterday")
                        .font(.subheadline)
                }
                .foregroundStyle(.white)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 24))

                stats {
                    stat("Battery", value: "82%", systemImage: "battery.75percent", tint: .green)
                    stat("From grid", value: "0.6 kWh", systemImage: "powerplug.fill", tint: .blue)
                }

                Text("Rooms")
                    .font(.title3.bold())
                    .padding(.top, 4)

                VStack(spacing: 0) {
                    room("Living room", detail: "Lights on · 21°", systemImage: "sofa.fill")
                    Divider().padding(.leading, 56)
                    room("Kitchen", detail: "Oven idle", systemImage: "refrigerator.fill")
                    Divider().padding(.leading, 56)
                    room("Bedroom", detail: "Heating at 19°", systemImage: "bed.double.fill")
                }
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
    }

    private func stat(_ title: LocalizedStringResource, value: LocalizedStringResource, systemImage: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(value)
                .font(.title2.bold())
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }

    private func room(_ title: LocalizedStringResource, detail: LocalizedStringResource, systemImage: String) -> some View {
        HStack(spacing: 16) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.semibold))
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
        .accessibilityElement(children: .combine)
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
    LogoMaskRevealDemo()
}
