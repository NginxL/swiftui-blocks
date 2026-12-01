// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A color as hue, saturation and brightness, each from 0 to 1.
nonisolated struct ColorWheelPickerHSB: Equatable, Sendable {
    var hue: Double
    var saturation: Double
    var brightness: Double

    var rgb: ColorWheelPickerRGB { ColorWheelPickerLogic.rgb(self) }
    var color: Color { Color(hue: hue, saturation: saturation, brightness: brightness) }
}

/// A color as red, green and blue in sRGB, each from 0 to 1.
nonisolated struct ColorWheelPickerRGB: Equatable, Sendable {
    var red: Double
    var green: Double
    var blue: Double

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// The sRGB channels of a resolved color, kept inside 0...1 when it comes from a wider gamut.
    init(_ resolved: Color.Resolved) {
        self.init(red: Double(min(max(resolved.red, 0), 1)), green: Double(min(max(resolved.green, 0), 1)), blue: Double(min(max(resolved.blue, 0), 1)))
    }

    var hex: String { ColorWheelPickerLogic.hex(self) }
    var color: Color { Color(red: red, green: green, blue: blue) }
}

/// One of the three values VoiceOver adjusts.
nonisolated enum ColorWheelPickerChannel: Sendable {
    case hue, saturation, brightness
}

nonisolated enum ColorWheelPickerLogic {
    private static let channelMax = 255.0

    /// `hsb` with one channel moved by `steps`: 5 degrees of hue, which wraps around the wheel, or
    /// 5 percent of saturation or brightness, which stop at the ends.
    static func adjusted(_ hsb: ColorWheelPickerHSB, _ channel: ColorWheelPickerChannel, steps: Int) -> ColorWheelPickerHSB {
        var result = hsb
        switch channel {
        case .hue: result.hue = wrapped(hsb.hue + Double(steps) / 72)
        case .saturation: result.saturation = min(max(hsb.saturation + Double(steps) * 0.05, 0), 1)
        case .brightness: result.brightness = min(max(hsb.brightness + Double(steps) * 0.05, 0), 1)
        }
        return result
    }

    /// A hue moved into 0..<1, so a turn and a bit is a bit.
    static func wrapped(_ hue: Double) -> Double {
        guard hue.isFinite else { return 0 }
        let fraction = hue - hue.rounded(.down)
        return fraction >= 1 ? 0 : fraction
    }

    /// The hue and saturation under a point measured from the center of a wheel.
    ///
    /// The hue grows clockwise on screen from the right edge, as `AngularGradient` draws it. A point
    /// past the rim gives full saturation, so the thumb stays on the rim. The center has no hue:
    /// it keeps `hue`.
    static func hueAndSaturation(at point: CGPoint, radius: CGFloat, keepingHue hue: Double) -> (hue: Double, saturation: Double) {
        let distance = hypot(point.x, point.y)
        guard radius > 0, distance > 0 else { return (hue, 0) }
        return (wrapped(atan2(point.y, point.x) / (2 * .pi)), min(distance / radius, 1))
    }

    /// Where a hue and a saturation sit, measured from the center of a wheel of `radius`.
    static func offset(hue: Double, saturation: Double, radius: CGFloat) -> CGPoint {
        let angle = wrapped(hue) * 2 * .pi
        let distance = min(max(saturation, 0), 1) * radius
        return CGPoint(x: cos(angle) * distance, y: sin(angle) * distance)
    }

    /// Where a touch at `x` sits along a track of `length` whose thumb stops `inset` from each end, from 0 to 1.
    static func fraction(along x: CGFloat, length: CGFloat, inset: CGFloat) -> Double {
        let travel = length - inset * 2
        guard travel > 0 else { return 0 }
        return min(max((x - inset) / travel, 0), 1)
    }

    static func rgb(_ hsb: ColorWheelPickerHSB) -> ColorWheelPickerRGB {
        let sector = wrapped(hsb.hue) * 6
        let s = min(max(hsb.saturation, 0), 1)
        let v = min(max(hsb.brightness, 0), 1)
        let f = sector - sector.rounded(.down)
        let p = v * (1 - s)
        let q = v * (1 - s * f)
        let t = v * (1 - s * (1 - f))

        switch Int(sector) {
        case 0: return ColorWheelPickerRGB(red: v, green: t, blue: p)
        case 1: return ColorWheelPickerRGB(red: q, green: v, blue: p)
        case 2: return ColorWheelPickerRGB(red: p, green: v, blue: t)
        case 3: return ColorWheelPickerRGB(red: p, green: q, blue: v)
        case 4: return ColorWheelPickerRGB(red: t, green: p, blue: v)
        default: return ColorWheelPickerRGB(red: v, green: p, blue: q)
        }
    }

    /// The hue, saturation and brightness of `rgb`.
    ///
    /// A gray has no hue and black has no saturation either: they keep the ones of `previous`, so
    /// the thumb does not jump to red or to the center on the way through them.
    static func hsb(_ rgb: ColorWheelPickerRGB, keeping previous: ColorWheelPickerHSB) -> ColorWheelPickerHSB {
        let r = min(max(rgb.red, 0), 1)
        let g = min(max(rgb.green, 0), 1)
        let b = min(max(rgb.blue, 0), 1)
        let highest = max(r, g, b)
        let delta = highest - min(r, g, b)

        guard highest > 0 else { return ColorWheelPickerHSB(hue: previous.hue, saturation: previous.saturation, brightness: 0) }
        guard delta > 0 else { return ColorWheelPickerHSB(hue: previous.hue, saturation: 0, brightness: highest) }

        let sector: Double
        switch highest {
        case r: sector = (g - b) / delta
        case g: sector = (b - r) / delta + 2
        default: sector = (r - g) / delta + 4
        }
        return ColorWheelPickerHSB(hue: wrapped(sector / 6), saturation: delta / highest, brightness: highest)
    }

    /// `rgb` as `#RRGGBB`, in capitals.
    static func hex(_ rgb: ColorWheelPickerRGB) -> String {
        let channels = [rgb.red, rgb.green, rgb.blue].map { Int((min(max($0, 0), 1) * channelMax).rounded()) }
        return "#" + channels.map { String(format: "%02X", $0) }.joined()
    }

    /// The color a hexadecimal code names, like `#FF8000`, `ff8000` or the short `#F80`, or `nil`.
    static func rgb(hex: String) -> ColorWheelPickerRGB? {
        var digits = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if digits.hasPrefix("#") { digits.removeFirst() }
        guard digits.allSatisfy(\.isHexDigit) else { return nil }
        if digits.count == 3 { digits = digits.map { "\($0)\($0)" }.joined() }
        guard digits.count == 6, let value = Int(digits, radix: 16) else { return nil }

        return ColorWheelPickerRGB(
            red: Double((value >> 16) & 0xFF) / channelMax,
            green: Double((value >> 8) & 0xFF) / channelMax,
            blue: Double(value & 0xFF) / channelMax
        )
    }
}

/// A color wheel with a brightness slider, the previous and the new color, and the hex code.
///
/// The angle around the wheel is the hue and the distance from the center is the saturation.
/// Drag the thumb anywhere on the disc: past the rim it stays on the rim. The slider below goes
/// from black to the color at full brightness. Tap the previous color to swap back to it, and the
/// hex code to copy it.
///
/// The wheel keeps red on the right in a right-to-left layout, like a color wheel on paper, while
/// the slider follows the direction of reading. VoiceOver reads hue in degrees and saturation and
/// brightness in percent, each an adjustable value.
struct ColorWheelPicker: View {
    /// The color picked. The picker writes it as the thumb or the slider moves.
    ///
    /// A color set from outside moves the thumb; animate the change to animate the thumb. Gray and
    /// black have no hue, so on the way through them the thumb keeps the one it had.
    @Binding var color: Color

    private let thumbSize: CGFloat = 30
    private let trackHeight: CGFloat = 28
    private let rowHeight: CGFloat = 44
    private let gap: CGFloat = 12

    private static let hueStops = 12
    private static let hues = (0...hueStops).map { Color(hue: Double($0 % hueStops) / Double(hueStops), saturation: 1, brightness: 1) }

    /// The value the picker wrote last, which keeps the hue of gray and black.
    @State private var written: ColorWheelPickerHSB?
    @State private var previous: ColorWheelPickerHSB?
    @State private var isChanging = false
    @State private var copies = 0
    @State private var showsCopied = false
    @Environment(\.self) private var environment
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The binding as hue, saturation and brightness, through what the picker wrote while it still names the same color.
    private var hsb: ColorWheelPickerHSB {
        let rgb = ColorWheelPickerRGB(color.resolve(in: environment))
        if let written, written.rgb.hex == rgb.hex { return written }
        return ColorWheelPickerLogic.hsb(rgb, keeping: written ?? ColorWheelPickerHSB(hue: 0, saturation: 0, brightness: 1))
    }

    var body: some View {
        let hsb = hsb

        VStack(spacing: 20) {
            wheel(hsb)
            brightnessSlider(hsb)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: gap) {
                    swatch(hsb)
                    copyButton(hsb)
                }
                VStack(spacing: gap) {
                    swatch(hsb)
                    copyButton(hsb)
                }
            }
        }
        .onAppear { previous = hsb }
        .sensoryFeedback(.success, trigger: copies)
        .task(id: copies) {
            guard showsCopied else { return }
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            showsCopied = false
        }
    }

    // MARK: - Wheel

    private func wheel(_ hsb: ColorWheelPickerHSB) -> some View {
        GeometryReader { proxy in
            let radius = min(proxy.size.width, proxy.size.height) / 2
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let offset = ColorWheelPickerLogic.offset(hue: hsb.hue, saturation: hsb.saturation, radius: radius)

            ZStack {
                Circle()
                    .fill(AngularGradient(colors: Self.hues, center: .center, startAngle: .zero, endAngle: .degrees(360)))
                Circle()
                    .fill(RadialGradient(colors: [.white, .white.opacity(0)], center: .center, startRadius: 0, endRadius: radius))
                Circle()
                    .fill(.black.opacity(1 - hsb.brightness))

                thumb(hsb.color)
                    .position(x: center.x + offset.x, y: center.y + offset.y)
            }
            .contentShape(.circle)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let point = CGPoint(x: value.location.x - center.x, y: value.location.y - center.y)
                        let picked = ColorWheelPickerLogic.hueAndSaturation(at: point, radius: radius, keepingHue: hsb.hue)
                        change(to: ColorWheelPickerHSB(hue: picked.hue, saturation: picked.saturation, brightness: hsb.brightness))
                    }
                    .onEnded { _ in isChanging = false }
            )
        }
        .aspectRatio(1, contentMode: .fit)
        .padding(thumbSize / 2)
        .environment(\.layoutDirection, .leftToRight)
        .overlay {
            VStack(spacing: 0) {
                adjustable(.hue, hsb, label: "Hue", value: degrees(hsb.hue))
                adjustable(.saturation, hsb, label: "Saturation", value: percent(hsb.saturation))
            }
        }
    }

    private func thumb(_ fill: Color) -> some View {
        Circle()
            .fill(fill)
            .overlay(Circle().strokeBorder(.white, lineWidth: 3))
            .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
            .frame(width: thumbSize, height: thumbSize)
    }

    // MARK: - Brightness

    private func brightnessSlider(_ hsb: ColorWheelPickerHSB) -> some View {
        let full = ColorWheelPickerHSB(hue: hsb.hue, saturation: hsb.saturation, brightness: 1).color

        return GeometryReader { proxy in
            let travel = max(proxy.size.width - thumbSize, 0)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(LinearGradient(colors: [.black, full], startPoint: .leading, endPoint: .trailing))
                    .overlay(Capsule().strokeBorder(.separator))
                    .frame(height: trackHeight)

                thumb(hsb.color)
                    .offset(x: hsb.brightness * travel)
            }
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        // The track is mirrored in a right-to-left layout and the gesture is not.
                        let x = layoutDirection == .rightToLeft ? proxy.size.width - value.location.x : value.location.x
                        let brightness = ColorWheelPickerLogic.fraction(along: x, length: proxy.size.width, inset: thumbSize / 2)
                        change(to: ColorWheelPickerHSB(hue: hsb.hue, saturation: hsb.saturation, brightness: brightness))
                    }
                    .onEnded { _ in isChanging = false }
            )
        }
        .frame(height: rowHeight)
        .overlay {
            adjustable(.brightness, hsb, label: "Brightness", value: percent(hsb.brightness))
        }
    }

    // MARK: - Swatch and hex

    private func swatch(_ hsb: ColorWheelPickerHSB) -> some View {
        let before = previous ?? hsb

        return HStack(spacing: 0) {
            Button {
                guard let previous else { return }
                self.previous = hsb
                withAnimation(reduceMotion ? nil : .smooth) { write(previous) }
            } label: {
                Rectangle()
                    .fill(before.color)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Previous color")
            .accessibilityValue(before.rgb.hex)
            .accessibilityHint("Swaps it with the new color.")

            Rectangle()
                .fill(hsb.color)
                .accessibilityHidden(true)
        }
        .frame(minWidth: 120, maxWidth: .infinity, minHeight: rowHeight)
        .clipShape(.capsule)
        .overlay(Capsule().strokeBorder(.separator))
    }

    private func copyButton(_ hsb: ColorWheelPickerHSB) -> some View {
        let hex = hsb.rgb.hex

        return Button {
            UIPasteboard.general.string = hex
            copies += 1
            showsCopied = true
            AccessibilityNotification.Announcement(String(localized: "Copied")).post()
        } label: {
            HStack(spacing: 8) {
                Text(hex)
                    .monospaced()
                    .contentTransition(.identity)
                Image(systemName: showsCopied ? "checkmark" : "doc.on.doc")
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(.secondary)
            }
            .font(.body.weight(.medium))
            .padding(.horizontal, 16)
            .frame(minHeight: rowHeight)
            .background(.fill.tertiary, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel("Copy hex code")
        .accessibilityValue(hex)
    }

    // MARK: - Changes

    private func adjustable(_ channel: ColorWheelPickerChannel, _ hsb: ColorWheelPickerHSB, label: LocalizedStringResource, value: String) -> some View {
        Color.clear
            .accessibilityElement()
            .accessibilityLabel(Text(label))
            .accessibilityValue(value)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: write(ColorWheelPickerLogic.adjusted(hsb, channel, steps: 1))
                case .decrement: write(ColorWheelPickerLogic.adjusted(hsb, channel, steps: -1))
                @unknown default: break
                }
            }
    }

    /// Writes a value a drag picks, keeping the color the drag started from as the previous one.
    private func change(to new: ColorWheelPickerHSB) {
        if !isChanging {
            isChanging = true
            previous = hsb
        }
        write(new)
    }

    private func write(_ new: ColorWheelPickerHSB) {
        written = new
        color = new.color
    }

    private func degrees(_ hue: Double) -> String {
        Measurement(value: (hue * 360).rounded(), unit: UnitAngle.degrees)
            .formatted(.measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    private func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }
}

// MARK: - Demo

struct ColorWheelPickerDemo: View {
    /// Colors picked before, stored as their hex codes.
    private let recents = ["#FF6B6B", "#FFB347", "#F7D154", "#5CC98B", "#4DA3FF", "#8E7CFF", "#2D3142"]
    /// The colors the demo travels through while it plays by itself.
    private let tour = [
        ColorWheelPickerHSB(hue: 0.74, saturation: 0.6, brightness: 0.9),
        ColorWheelPickerHSB(hue: 0.9, saturation: 0.85, brightness: 0.95),
        ColorWheelPickerHSB(hue: 0.05, saturation: 0.7, brightness: 0.85),
        ColorWheelPickerHSB(hue: 0.22, saturation: 0.9, brightness: 0.7),
        ColorWheelPickerHSB(hue: 0.4, saturation: 0.65, brightness: 0.8),
        ColorWheelPickerHSB(hue: 0.58, saturation: 0.7, brightness: 0.95),
    ]

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var color = Color(hue: 0.58, saturation: 0.7, brightness: 0.95)
    @Environment(\.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                product
                ColorWheelPicker(color: $color)
                recentColors
            }
            .padding(20)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 28))
            .padding(16)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            var index = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.1))
                guard !Task.isCancelled, isAutoPlaying else { return }
                withAnimation(.smooth(duration: 0.8)) { color = tour[index].color }
                index = (index + 1) % tour.count
            }
        }
    }

    private var product: some View {
        HStack(spacing: 16) {
            Image(systemName: "mug.fill")
                .font(.system(size: 44))
                .foregroundStyle(color)
                .shadow(color: .primary.opacity(0.3), radius: 1)
                .frame(width: 84, height: 84)
                .background(color.opacity(0.18), in: .rect(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.separator))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text("Glaze your mug")
                    .font(.title3.bold())
                Text("Stoneware, 350 ml. Fired with the color you pick.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var recentColors: some View {
        let current = ColorWheelPickerRGB(color.resolve(in: environment)).hex

        return VStack(alignment: .leading, spacing: 10) {
            Text("Recent")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 0) {
                ForEach(recents, id: \.self) { hex in
                    if let rgb = ColorWheelPickerLogic.rgb(hex: hex) {
                        Button {
                            withAnimation(reduceMotion ? nil : .smooth) { color = rgb.color }
                        } label: {
                            Circle()
                                .fill(rgb.color)
                                .overlay(Circle().strokeBorder(.separator))
                                .padding(4)
                                .overlay(Circle().strokeBorder(hex == current ? AnyShapeStyle(.primary) : AnyShapeStyle(.clear), lineWidth: 2))
                                .frame(width: 44, height: 44)
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(Text(hex))
                        .accessibilityAddTraits(hex == current ? .isSelected : [])
                    }
                }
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
    ColorWheelPickerDemo()
}
