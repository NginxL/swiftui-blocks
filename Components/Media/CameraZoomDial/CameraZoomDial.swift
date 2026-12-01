// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum CameraZoomDialLogic {
    /// How close a factor has to come to a stop to snap to it, in doublings of the zoom.
    static let snapTolerance = 0.06
    /// How far one VoiceOver swipe moves the zoom, in doublings.
    static let voiceOverStep = 0.25

    /// `factor` kept inside `range`. Anything that is not a positive number becomes the lower end.
    static func clamped(_ factor: Double, to range: ClosedRange<Double>) -> Double {
        guard factor.isFinite, factor > 0 else { return range.lowerBound }
        return min(max(factor, range.lowerBound), range.upperBound)
    }

    /// The zoom range: `range` when it is given, or the smallest lens to the largest.
    static func bounds(lenses: [Double], range: ClosedRange<Double>?) -> ClosedRange<Double> {
        if let range, range.lowerBound > 0 { return range }
        let valid = lenses.filter { $0.isFinite && $0 > 0 }
        guard let lowest = valid.min(), let highest = valid.max() else { return 1...1 }
        return lowest...highest
    }

    /// The zoom after the dial turns `offset` points from `start`, on a logarithmic scale.
    ///
    /// Every `pointsPerDoubling` points doubles the zoom, so equal drags multiply it by equal
    /// amounts. A positive offset zooms in.
    static func factor(from start: Double, offset: Double, pointsPerDoubling: Double, in range: ClosedRange<Double>) -> Double {
        guard pointsPerDoubling > 0, offset.isFinite else { return clamped(start, to: range) }
        return clamped(start * pow(2, offset / pointsPerDoubling), to: range)
    }

    /// The stop `factor` is within `tolerance` doublings of, or `factor` itself.
    static func snapped(_ factor: Double, to stops: [Double], tolerance: Double = snapTolerance) -> Double {
        guard factor > 0 else { return factor }
        return stops.first { $0 > 0 && abs(log2(factor / $0)) < tolerance } ?? factor
    }

    /// Whether going from `old` to `new` reaches or passes a stop. Leaving one does not count.
    static func crossesStop(from old: Double, to new: Double, stops: [Double]) -> Bool {
        stops.contains { (old < $0 && new >= $0) || (old > $0 && new <= $0) }
    }

    /// The lens nearest to `factor` on the logarithmic scale, the smaller one halfway between two.
    static func activeLens(for factor: Double, in lenses: [Double]) -> Double? {
        let valid = lenses.filter { $0.isFinite && $0 > 0 }.sorted()
        guard factor.isFinite, factor > 0 else { return valid.first }
        var nearest: Double?
        var shortest = Double.infinity
        for lens in valid {
            let distance = abs(log2(factor / lens))
            if distance < shortest - 1e-9 {
                nearest = lens
                shortest = distance
            }
        }
        return nearest
    }

    /// The zoom one VoiceOver swipe up or down reaches: a quarter of a doubling, or the first
    /// stop on the way.
    static func nudged(_ factor: Double, up: Bool, stops: [Double], in range: ClosedRange<Double>) -> Double {
        let target = factor * pow(2, up ? voiceOverStep : -voiceOverStep)
        let passed = stops.filter { up ? ($0 > factor * (1 + 1e-9) && $0 < target) : ($0 < factor * (1 - 1e-9) && $0 > target) }
        return clamped((up ? passed.min() : passed.max()) ?? target, to: range)
    }

    /// The angle, in radians clockwise from the top, of the tick for `factor` while the dial
    /// shows `zoom`, on a dial whose ticks sit `radius` points from its center.
    static func angle(of factor: Double, at zoom: Double, pointsPerDoubling: Double, radius: Double) -> Double {
        guard factor > 0, zoom > 0, radius > 0 else { return 0 }
        return log2(factor / zoom) * pointsPerDoubling / radius
    }

    /// The radius of the circle whose arc spans `chord` points and rises `sagitta` points.
    static func radius(chord: Double, sagitta: Double) -> Double {
        guard sagitta > 0 else { return .infinity }
        return (chord * chord / 4 + sagitta * sagitta) / (2 * sagitta)
    }

    /// The factor in the middle of the dial, with one decimal: `2.3×`.
    static func readout(for zoom: Double, locale: Locale = .autoupdatingCurrent) -> String {
        "\(text(zoom, decimals: 1...1, locale: locale))×"
    }

    /// What a lens button shows: the current factor on the active lens, its own factor on the rest.
    static func buttonText(lens: Double, zoom: Double, lenses: [Double], locale: Locale = .autoupdatingCurrent) -> String {
        guard activeLens(for: zoom, in: lenses) == lens else { return text(lens, decimals: 0...1, locale: locale) }
        return "\(text(zoom, decimals: 0...1, locale: locale))×"
    }

    static func text(_ factor: Double, decimals: ClosedRange<Int>, locale: Locale = .autoupdatingCurrent) -> String {
        factor.formatted(.number.precision(.fractionLength(decimals)).locale(locale))
    }
}

/// The zoom control of a camera: a pill of lens buttons that opens a curved dial when dragged.
///
/// Tapping a lens jumps to its factor. Dragging on the pill opens a dial of zoom values above it
/// that turns under the finger, with a light haptic and a gentle snap at each lens. The dial
/// closes a moment after release, and the lens nearest to the zoom shows its factor. The scale
/// is logarithmic, so equal drags multiply the zoom by equal amounts.
///
/// The control takes the full width it is given, and the dial opens above it without taking
/// room in the layout. A zoom scale grows to the right in every language, so neither the pill nor
/// the dial mirrors right to left. VoiceOver reads the zoom as an adjustable value and each lens
/// as a button. With Reduce Motion on, the dial fades in instead of unrolling.
struct CameraZoomDial: View {
    /// The zoom factor, inside the range. The control writes it from a tap or a drag.
    @Binding var zoom: Double
    /// The factors of the lens buttons, from the widest to the longest.
    var lenses: [Double] = [0.5, 1, 2, 5]
    /// The smallest and largest zoom. `nil` goes from the smallest lens to the largest.
    var range: ClosedRange<Double>?
    /// How far a drag goes to double the zoom, in points.
    var pointsPerDoubling = 80.0
    /// The color of the active lens, the readout and the center mark.
    var accent: Color = .yellow

    private let faceHeight: CGFloat = 76
    private let gap: CGFloat = 10
    private let spacing: CGFloat = 4

    @ScaledMetric(relativeTo: .footnote) private var scaledLensSize = 38.0
    @State private var grab: CameraZoomDialGrab?
    @State private var isOpen = false
    @State private var stopHits = 0
    @GestureState private var isDragging = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var bounds: ClosedRange<Double> { CameraZoomDialLogic.bounds(lenses: lenses, range: range) }
    private var lensSize: CGFloat { min(scaledLensSize, 64) }

    var body: some View {
        pill
            .frame(maxWidth: .infinity)
            .overlay(alignment: .top) {
                dial
                    .alignmentGuide(.top) { $0[.bottom] + gap }
                    .allowsHitTesting(isOpen)
                    .accessibilityHidden(true)
            }
            .environment(\.layoutDirection, .leftToRight)
            .sensoryFeedback(.impact(weight: .light), trigger: stopHits)
            .onChange(of: isDragging) { _, dragging in
                if !dragging { grab = nil }
            }
            .task(id: isDragging) {
                guard !isDragging, isOpen else { return }
                try? await Task.sleep(for: .seconds(0.9))
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? .easeOut(duration: 0.25) : .smooth(duration: 0.4)) { isOpen = false }
            }
    }

    private var pill: some View {
        let active = CameraZoomDialLogic.activeLens(for: zoom, in: lenses)

        return HStack(spacing: spacing) {
            ForEach(lenses, id: \.self) { lens in
                let isActive = lens == active
                Button {
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { set(lens) }
                } label: {
                    Text(CameraZoomDialLogic.buttonText(lens: lens, zoom: zoom, lenses: lenses))
                        .font(.footnote.weight(.semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(2)
                        .foregroundStyle(isActive ? accent : .white)
                        .frame(width: lensSize, height: lensSize)
                        .background(.black.opacity(isActive ? 0.6 : 0.35), in: .circle)
                        .scaleEffect(isActive ? 1 : 0.8)
                        .padding(3)
                        .contentShape(.rect)
                        .padding(-3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("\(CameraZoomDialLogic.text(lens, decimals: 0...1))× lens"))
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }
        }
        .padding(spacing)
        .background(.black.opacity(0.25), in: .capsule)
        .contentShape(.capsule)
        .highPriorityGesture(drag)
        .background {
            Color.clear
                .accessibilityElement()
                .accessibilityLabel(Text("Zoom"))
                .accessibilityValue(Text(CameraZoomDialLogic.readout(for: zoom)))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: set(CameraZoomDialLogic.nudged(zoom, up: true, stops: lenses, in: bounds))
                    case .decrement: set(CameraZoomDialLogic.nudged(zoom, up: false, stops: lenses, in: bounds))
                    @unknown default: break
                    }
                }
        }
    }

    private var dial: some View {
        VStack(spacing: spacing) {
            Text(CameraZoomDialLogic.readout(for: zoom))
                .font(.footnote.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(.black.opacity(0.55), in: .capsule)

            CameraZoomDialFace(zoom: zoom, lenses: lenses, bounds: bounds, pointsPerDoubling: pointsPerDoubling, accent: accent)
                .frame(height: faceHeight)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .mask {
                    LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.2), .init(color: .black, location: 0.8), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing)
                        .scaleEffect(x: isOpen || reduceMotion ? 1 : 0.05)
                }
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .gesture(drag)
        .opacity(isOpen ? 1 : 0)
        .scaleEffect(isOpen || reduceMotion ? 1 : 0.92, anchor: .bottom)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 6)
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { value in
                if grab == nil {
                    grab = CameraZoomDialGrab(zoom: zoom, x: value.location.x)
                    withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.35)) { isOpen = true }
                }
                guard let grab else { return }
                let factor = CameraZoomDialLogic.factor(from: grab.zoom, offset: grab.x - value.location.x, pointsPerDoubling: pointsPerDoubling, in: bounds)
                set(CameraZoomDialLogic.snapped(factor, to: lenses))
            }
            .onEnded { _ in grab = nil }
    }

    private func set(_ new: Double) {
        let new = CameraZoomDialLogic.clamped(new, to: bounds)
        guard new != zoom else { return }
        if CameraZoomDialLogic.crossesStop(from: zoom, to: new, stops: lenses) { stopHits += 1 }
        zoom = new
    }
}

private struct CameraZoomDialGrab {
    /// The zoom when the drag began.
    var zoom: Double
    /// Where the finger was then, across the control.
    var x: CGFloat
}

/// The curved scale of a ``CameraZoomDial``: ticks every tenth of a doubling and a labelled one
/// at each lens, turned so the current zoom sits under the mark at the top.
private struct CameraZoomDialFace: View {
    let zoom: Double
    let lenses: [Double]
    let bounds: ClosedRange<Double>
    let pointsPerDoubling: Double
    let accent: Color

    private let band: CGFloat = 46
    private let ticksPerDoubling = 10.0

    var body: some View {
        let zoom = zoom
        let lenses = lenses
        let bounds = bounds
        let pointsPerDoubling = pointsPerDoubling
        let accent = accent
        let band = band
        let ticksPerDoubling = ticksPerDoubling

        Canvas { context, size in
            let outer = CameraZoomDialLogic.radius(chord: size.width, sagitta: max(size.height - band, 1))
            let center = CGPoint(x: size.width / 2, y: outer)
            let tickRadius = outer - 4

            func point(_ angle: Double, _ radius: Double) -> CGPoint {
                CGPoint(x: center.x + radius * sin(angle), y: center.y - radius * cos(angle))
            }
            func tick(_ factor: Double, length: Double, width: Double, color: Color) {
                let angle = CameraZoomDialLogic.angle(of: factor, at: zoom, pointsPerDoubling: pointsPerDoubling, radius: tickRadius)
                guard abs(angle) < .pi / 2, abs(point(angle, tickRadius).x - center.x) < size.width / 2 else { return }
                var line = Path()
                line.move(to: point(angle, tickRadius))
                line.addLine(to: point(angle, tickRadius - length))
                context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
            }

            context.stroke(Path(ellipseIn: CGRect(x: center.x - outer + band / 2, y: center.y - outer + band / 2, width: 2 * outer - band, height: 2 * outer - band)), with: .color(.black.opacity(0.5)), lineWidth: band)

            let first = Int((log2(bounds.lowerBound) * ticksPerDoubling).rounded(.up))
            let last = Int((log2(bounds.upperBound) * ticksPerDoubling).rounded(.down))
            if first <= last {
                for step in first...last {
                    tick(pow(2, Double(step) / ticksPerDoubling), length: 8, width: 1, color: .white.opacity(0.55))
                }
            }

            for lens in lenses where bounds.contains(lens) {
                tick(lens, length: 14, width: 2, color: .white)
                let angle = CameraZoomDialLogic.angle(of: lens, at: zoom, pointsPerDoubling: pointsPerDoubling, radius: tickRadius)
                guard abs(angle) < .pi / 2 else { continue }
                let label = Text(CameraZoomDialLogic.text(lens, decimals: 0...1)).font(.caption2.weight(.bold)).foregroundStyle(.white)
                context.draw(label, at: point(angle, tickRadius - 26))
            }

            var mark = Path()
            mark.move(to: CGPoint(x: center.x, y: 0))
            mark.addLine(to: CGPoint(x: center.x, y: 18))
            context.stroke(mark, with: .color(accent), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
    }
}

// MARK: - Demo

struct CameraZoomDialDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var zoom = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let zooms = [2.0, 5, 3.2, 1, 0.5, 1]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "bolt.slash.fill")
                Spacer()
                Image(systemName: "chevron.up")
                Spacer()
                Image(systemName: "livephoto")
            }
            .font(.title3)
            .foregroundStyle(.white)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .accessibilityHidden(true)

            CameraZoomDialDemoLandscape()
                .scaleEffect(zoom / 0.5, anchor: UnitPoint(x: 0.5, y: 0.6))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityHidden(true)
                .overlay(alignment: .bottom) {
                    CameraZoomDial(zoom: $zoom)
                        .padding(.bottom, 16)
                }

            VStack(spacing: 18) {
                Text("PHOTO")
                    .font(.footnote.weight(.semibold))
                    .tracking(1.5)
                    .foregroundStyle(.yellow)

                HStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(LinearGradient(colors: [.orange, .indigo], startPoint: .top, endPoint: .bottom))
                        .frame(width: 48, height: 48)
                    Spacer()
                    Circle()
                        .fill(.white)
                        .padding(6)
                        .overlay { Circle().strokeBorder(.white, lineWidth: 4) }
                        .frame(width: 76, height: 76)
                    Spacer()
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.title3)
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(.white.opacity(0.15), in: .circle)
                }
                .padding(.horizontal, 28)
            }
            .padding(.vertical, 20)
            .accessibilityHidden(true)
        }
        .background(Color.black.ignoresSafeArea())
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                for level in Self.zooms {
                    try? await Task.sleep(for: .seconds(1.3))
                    guard !Task.isCancelled, isAutoPlaying else { return }
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.9)) { zoom = level }
                }
                guard !reduceMotion else { return }
            }
        }
    }
}

/// A landscape of flat shapes with a cabin at the point the demo zooms into.
private struct CameraZoomDialDemoLandscape: View {
    private let pine = Color(red: 0.1, green: 0.24, blue: 0.2)

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.16, green: 0.25, blue: 0.52), Color(red: 0.95, green: 0.62, blue: 0.45)], startPoint: .top, endPoint: .bottom)
            CameraZoomDialDemoPolygon(points: [(0.7, 0.3), (0.76, 0.3), (0.76, 0.33), (0.7, 0.33)], isRound: true)
                .fill(Color(red: 1, green: 0.86, blue: 0.55))
            CameraZoomDialDemoPolygon(points: [(0, 0.62), (0.18, 0.36), (0.33, 0.5), (0.52, 0.3), (0.72, 0.48), (0.86, 0.38), (1, 0.55), (1, 1), (0, 1)])
                .fill(Color(red: 0.36, green: 0.33, blue: 0.55))
            CameraZoomDialDemoPolygon(points: [(0, 0.66), (0.3, 0.6), (0.6, 0.62), (1, 0.56), (1, 1), (0, 1)])
                .fill(Color(red: 0.22, green: 0.42, blue: 0.36))
            CameraZoomDialDemoPolygon(points: [(0, 0.8), (0.4, 0.74), (1, 0.82), (1, 1), (0, 1)])
                .fill(Color(red: 0.13, green: 0.3, blue: 0.27))
            CameraZoomDialDemoPolygon(points: [(0.474, 0.616), (0.481, 0.585), (0.488, 0.616)])
                .fill(pine)
            CameraZoomDialDemoPolygon(points: [(0.49, 0.614), (0.49, 0.598), (0.5, 0.587), (0.51, 0.598), (0.51, 0.614)])
                .fill(Color(red: 0.55, green: 0.3, blue: 0.22))
            CameraZoomDialDemoPolygon(points: [(0.497, 0.609), (0.497, 0.601), (0.503, 0.601), (0.503, 0.609)])
                .fill(Color(red: 1, green: 0.82, blue: 0.4))
            CameraZoomDialDemoPolygon(points: [(0.513, 0.615), (0.521, 0.578), (0.529, 0.615)])
                .fill(pine)
        }
    }
}

/// A shape through corners given as fractions of the width and the height, or the ellipse inside them.
nonisolated private struct CameraZoomDialDemoPolygon: Shape {
    let points: [(Double, Double)]
    var isRound = false

    func path(in rect: CGRect) -> Path {
        let corners = points.map { CGPoint(x: rect.minX + $0.0 * rect.width, y: rect.minY + $0.1 * rect.height) }
        guard !isRound else {
            let box = corners.reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
            let side = min(box.width, box.height)
            return Path(ellipseIn: CGRect(x: box.midX - side / 2, y: box.midY - side / 2, width: side, height: side))
        }
        return Path { path in
            path.addLines(corners)
            path.closeSubpath()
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
    CameraZoomDialDemo()
}
