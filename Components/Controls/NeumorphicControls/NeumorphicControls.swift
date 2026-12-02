// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A soft button style that stands out of the surface and sinks into it while
/// pressed, the first of three controls with the same look.
///
/// The other two are ``NeumorphicControlsToggleStyle`` and
/// ``NeumorphicControlsIconButton``. Each draws a light and a dark shadow from
/// its `base` color, with a subtler highlight and a deeper shade in dark mode,
/// so paint the screen behind them with the same color: the static
/// `NeumorphicControls.base` unless you pass your own.
///
/// Labels and symbols at rest take white or black, whichever reads on `base`.
/// Soft shapes have little contrast, so the state never rests on the shadows
/// alone: pressed, selected and on also take the tint, as `.tint(_:)` sets it.
/// With Increase Contrast every shape gets a visible border and resting labels
/// are drawn solid. With Reduce Motion the state changes with a short fade,
/// without shrinking, sliding or moving.
struct NeumorphicControls: ButtonStyle {
    /// A soft gray that suits the look: bluish and light in light mode, a deep slate in dark mode.
    nonisolated static let base = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.17, green: 0.18, blue: 0.2, alpha: 1)
            : UIColor(red: 0.89, green: 0.91, blue: 0.94, alpha: 1)
    })

    /// The color of the button and of the surface it sits on.
    var base: Color = NeumorphicControls.base
    /// The radius of the corners, in points. Half the height or more draws a capsule, or a circle on a square label.
    var cornerRadius: CGFloat = 18
    /// Holds the button pressed in and tinted, for an option that stays chosen.
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        NeumorphicControlsButtonBody(configuration: configuration, base: base, cornerRadius: cornerRadius, isSelected: isSelected)
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct NeumorphicControlsContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

/// The light and the dark shadow drawn around a shape of a given base color.
nonisolated struct NeumorphicControlsShadows: Equatable {
    /// The highlight, cast up and to the left, also right-to-left, as if lit from the top left of the screen.
    let light: Color.Resolved
    /// The shade, cast down and to the right.
    let dark: Color.Resolved
}

nonisolated enum NeumorphicControlsLogic {
    /// The shadows of a shape of `base` color: a highlight that mixes it with
    /// white and a shade that mixes it with black, by amounts that suit each scheme.
    ///
    /// In dark mode the highlight is much subtler and the shade much deeper, so
    /// the shapes do not glow. Both keep the hue and the opacity of `base`.
    static func shadows(of base: Color.Resolved, in scheme: ColorScheme) -> NeumorphicControlsShadows {
        let isDark = scheme == .dark
        return NeumorphicControlsShadows(
            light: mix(base, toward: 1, by: isDark ? 0.1 : 0.7),
            dark: mix(base, toward: 0, by: isDark ? 0.55 : 0.2)
        )
    }

    private static func mix(_ color: Color.Resolved, toward target: Float, by amount: Float) -> Color.Resolved {
        func channel(_ value: Float) -> Float { value + (target - value) * amount }
        return Color.Resolved(
            colorSpace: .sRGB,
            red: channel(color.red),
            green: channel(color.green),
            blue: channel(color.blue),
            opacity: color.opacity
        )
    }
}

// MARK: - Button body

private struct NeumorphicControlsButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let base: Color
    let cornerRadius: CGFloat
    let isSelected: Bool

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let isIn = (configuration.isPressed || isSelected) && isEnabled
        let rest = NeumorphicControlsContrastingForeground(background: base).opacity(contrast == .increased ? 1 : 0.6)
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        configuration.label
            .font(.headline)
            .foregroundStyle(isIn ? AnyShapeStyle(.tint) : AnyShapeStyle(rest))
            .padding(16)
            .frame(minWidth: 44, minHeight: 44)
            .background { NeumorphicControlsSurface(shape: shape, base: base, isRaised: !isIn) }
            .scaleEffect(isIn && !reduceMotion ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(shape)
            .animation(reduceMotion ? .easeInOut(duration: 0.15) : .snappy(duration: 0.22), value: isIn)
    }
}

// MARK: - Toggle style

/// A toggle style whose raised knob slides along a track sunk into the surface.
///
/// On, the track takes a wash of the tint and a light on the knob turns to
/// the tint, so the state reads without the shadows. The whole row is
/// tappable, and VoiceOver reads it as a standard switch. With Reduce Motion
/// on, the knob fades to its new end instead of sliding.
struct NeumorphicControlsToggleStyle: ToggleStyle {
    /// The color of the track, the knob and the surface they sit on.
    var base: Color = NeumorphicControls.base
    /// The radius of the corners of the track, in points. The knob follows it. Half the height or more draws a capsule.
    var cornerRadius: CGFloat = 100

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            configuration.label
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(NeumorphicControlsToggleRow(isOn: configuration.isOn, base: base, cornerRadius: cornerRadius))
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) {
                configuration.label
            }
        }
    }
}

private struct NeumorphicControlsToggleRow: ButtonStyle {
    let isOn: Bool
    let base: Color
    let cornerRadius: CGFloat

    @ScaledMetric(relativeTo: .body) private var trackHeight = 34.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let inset = 4.0

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 16) {
            configuration.label

            let track = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            NeumorphicControlsSurface(shape: track, base: base, isRaised: false)
                .overlay(track.fill(.tint.opacity(isOn ? 0.18 : 0)))
                .overlay {
                    if reduceMotion {
                        ZStack {
                            knob.frame(maxWidth: .infinity, alignment: .leading).opacity(isOn ? 0 : 1)
                            knob.frame(maxWidth: .infinity, alignment: .trailing).opacity(isOn ? 1 : 0)
                        }
                    } else {
                        knob.frame(maxWidth: .infinity, alignment: isOn ? .trailing : .leading)
                    }
                }
                .frame(width: trackHeight * 1.8, height: trackHeight)
        }
        .frame(minHeight: 44)
        .contentShape(.rect)
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(duration: 0.35, bounce: 0.25), value: isOn)
    }

    private var knob: some View {
        let side = trackHeight - inset * 2
        return NeumorphicControlsSurface(
            shape: RoundedRectangle(cornerRadius: max(0, cornerRadius - inset), style: .continuous),
            base: base,
            isRaised: true,
            depth: 3
        )
        .overlay {
            Circle()
                .fill(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(NeumorphicControlsContrastingForeground(background: base).opacity(0.25)))
                .frame(width: side * 0.3, height: side * 0.3)
        }
        .frame(width: side, height: side)
        .padding(inset)
    }
}

// MARK: - Icon button

/// A round button with a symbol that stands out of the surface, and stays
/// pressed in while selected, like a device that is on.
///
/// Selected, the symbol takes the tint and its filled variant. VoiceOver
/// reads the title and the selected trait. The circle grows with Dynamic Type.
struct NeumorphicControlsIconButton: View {
    private let title: LocalizedStringResource
    private let systemImage: String
    private let isSelected: Bool
    private let base: Color
    private let action: () -> Void

    @ScaledMetric(relativeTo: .title2) private var iconSide = 30.0

    /// Creates a round button that shows a symbol and runs an action when tapped.
    ///
    /// - Parameters:
    ///   - title: What the button does, read by VoiceOver.
    ///   - systemImage: The SF Symbol on the button. Selected, its filled variant shows where there is one.
    ///   - isSelected: Holds the button pressed in and tinted.
    ///   - base: The color of the button and of the surface it sits on.
    ///   - action: What to do when the button is tapped.
    init(
        _ title: LocalizedStringResource,
        systemImage: String,
        isSelected: Bool = false,
        base: Color = NeumorphicControls.base,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isSelected = isSelected
        self.base = base
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage)
                    .font(.title2.weight(.semibold))
                    .symbolVariant(isSelected ? .fill : .none)
                    .frame(width: iconSide, height: iconSide)
            }
            .labelStyle(.iconOnly)
        }
        .buttonStyle(NeumorphicControls(base: base, cornerRadius: 100, isSelected: isSelected))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Surface

private struct NeumorphicControlsSurface<S: InsettableShape>: View {
    let shape: S
    let base: Color
    let isRaised: Bool
    var depth: CGFloat = 6

    @Environment(\.self) private var environment
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let shadows = NeumorphicControlsLogic.shadows(of: base.resolve(in: environment), in: environment.colorScheme)
        let light = Color(shadows.light)
        let dark = Color(shadows.dark)

        ZStack {
            shape
                .fill(base
                    .shadow(.drop(color: dark, radius: depth, x: depth, y: depth))
                    .shadow(.drop(color: light, radius: depth, x: -depth, y: -depth)))
                .opacity(isRaised ? 1 : 0)
            shape
                .fill(base
                    .shadow(.inner(color: dark, radius: depth / 2, x: depth / 2, y: depth / 2))
                    .shadow(.inner(color: light, radius: depth / 2, x: -depth / 2, y: -depth / 2)))
                .opacity(isRaised ? 0 : 1)
        }
        .overlay {
            if contrast == .increased {
                shape.strokeBorder(NeumorphicControlsContrastingForeground(background: base).opacity(0.5), lineWidth: 1.5)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Demo

struct NeumorphicControlsDemo: View {
    @State private var devicesOn: Set<NeumorphicControlsDemoDevice> = [.lights, .music]
    @State private var scene: NeumorphicControlsDemoScene? = .relax
    @State private var motionSensor = true
    @State private var ecoMode = false
    @State private var nightLight = false
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                header
                devices
                scenes
                settings
            }
            .padding(28)
            .frame(maxWidth: .infinity, minHeight: 720)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(NeumorphicControls.base.ignoresSafeArea())
        .tint(.blue)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task { await autoPlay() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Living Room")
                .font(.largeTitle.bold())
            Text("\(devicesOn.count) of \(NeumorphicControlsDemoDevice.allCases.count) devices on")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var devices: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 16), count: dynamicTypeSize.isAccessibilitySize ? 2 : 4)

        return LazyVGrid(columns: columns, spacing: 20) {
            ForEach(NeumorphicControlsDemoDevice.allCases, id: \.self) { device in
                VStack(spacing: 10) {
                    NeumorphicControlsIconButton(device.title, systemImage: device.systemImage, isSelected: devicesOn.contains(device)) {
                        toggle(device)
                    }
                    Text(device.title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private var scenes: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Scenes")
                .font(.headline)
            let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: 16))
            layout {
                ForEach(NeumorphicControlsDemoScene.allCases, id: \.self) { item in
                    Button {
                        apply(item)
                    } label: {
                        Text(item.title)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(NeumorphicControls(isSelected: scene == item))
                    .accessibilityAddTraits(scene == item ? .isSelected : [])
                }
            }
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Automations")
                .font(.headline)
            Toggle(isOn: $motionSensor) { Label("Motion sensor", systemImage: "sensor") }
            Toggle(isOn: $ecoMode) { Label("Eco mode", systemImage: "leaf") }
            Toggle(isOn: $nightLight) { Label("Night light", systemImage: "moon") }
        }
        .toggleStyle(NeumorphicControlsToggleStyle())
    }

    private func toggle(_ device: NeumorphicControlsDemoDevice) {
        withAnimation {
            if devicesOn.contains(device) { devicesOn.remove(device) } else { devicesOn.insert(device) }
            scene = nil
        }
    }

    private func apply(_ item: NeumorphicControlsDemoScene) {
        withAnimation {
            scene = item
            devicesOn = item.devices
        }
    }

    private func autoPlay() async {
        let steps: [() -> Void] = [
            { toggle(.fan) },
            { ecoMode.toggle() },
            { apply(.focus) },
            { nightLight.toggle() },
            { toggle(.lock) },
            { apply(.relax) },
            { ecoMode.toggle() },
            { nightLight.toggle() },
        ]
        var step = 0
        while isAutoPlaying {
            try? await Task.sleep(for: .seconds(0.9))
            guard !Task.isCancelled, isAutoPlaying else { return }
            steps[step % steps.count]()
            step += 1
        }
    }
}

private enum NeumorphicControlsDemoDevice: String, CaseIterable {
    case lights, fan, lock, music

    var title: LocalizedStringResource {
        switch self {
        case .lights: "Lights"
        case .fan: "Fan"
        case .lock: "Lock"
        case .music: "Music"
        }
    }

    var systemImage: String {
        switch self {
        case .lights: "lightbulb"
        case .fan: "fan"
        case .lock: "lock"
        case .music: "speaker.wave.2"
        }
    }
}

private enum NeumorphicControlsDemoScene: String, CaseIterable {
    case relax, focus, away

    var title: LocalizedStringResource {
        switch self {
        case .relax: "Relax"
        case .focus: "Focus"
        case .away: "Away"
        }
    }

    var devices: Set<NeumorphicControlsDemoDevice> {
        switch self {
        case .relax: [.lights, .music]
        case .focus: [.lights, .fan]
        case .away: [.lock]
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
    NeumorphicControlsDemo()
}
