// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import simd
import SwiftUI

/// One symbol of an ``IconCloudSphere``.
struct IconCloudSphereItem: Identifiable {
    /// The identity the selection holds, unique among the items of one sphere.
    var id: String
    /// The name VoiceOver reads for the symbol's button.
    var title: LocalizedStringResource
    /// The name of the SF Symbol.
    var systemImage: String
    /// The color of the symbol and of the disc behind it.
    var color: Color

    /// Creates an item whose identity is the name of its symbol, unless `id` gives another.
    init(_ title: LocalizedStringResource, systemImage: String, color: Color, id: String? = nil) {
        self.id = id ?? systemImage
        self.title = title
        self.systemImage = systemImage
        self.color = color
    }
}

/// A cloud of symbols on the surface of an invisible sphere that turns slowly.
///
/// The symbols are spread evenly over the sphere and drawn with perspective: those in front are
/// larger and brighter, those behind smaller and fainter. Drag in any direction to turn it, and it
/// coasts to a stop after the finger lifts. Tap a symbol on the front half to select it: the sphere
/// turns it to the middle and holds it there. A drag or a tap on an empty spot clears the selection
/// and lets it turn by itself again. Setting `selection` from outside turns it too.
///
/// A drag moves the symbol in the middle with the finger on the screen, so a right-to-left layout
/// turns it the same way. With
/// Reduce Motion on, it does not turn by itself or coast, and it jumps to a selected symbol. VoiceOver
/// reads the items as a list of buttons instead of the sphere.
struct IconCloudSphere: View {
    /// The symbols, placed on the sphere in this order.
    let items: [IconCloudSphereItem]
    /// The ``IconCloudSphereItem/id`` of the symbol held in the middle, or `nil` while it turns freely.
    @Binding var selection: String?
    /// The diameter of a symbol in front, in points. The ones at the very back are half of it.
    var symbolSize: CGFloat = 44
    /// How fast it turns by itself while nothing is selected, in radians per second. 0 keeps it still.
    var speed = 0.25

    @State private var motion = IconCloudSphereMotion(start: .now)
    @State private var size = CGSize.zero
    @State private var dragStart: CGPoint?
    @State private var lastTranslation = CGSize.zero
    @GestureState private var isDragging = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var idleSpeed: Double { selection == nil && dragStart == nil && !reduceMotion ? speed : 0 }
    private var points: [SIMD3<Double>] { IconCloudSphereLogic.points(count: items.count) }

    var body: some View {
        let items = items
        let points = points
        let current = motion
        let symbolSize = symbolSize
        let selected = items.firstIndex { $0.id == selection }

        TimelineView(.animation(paused: current.isStill)) { timeline in
            let rotation = current.rotation(at: timeline.date)
            Canvas { context, size in
                let placements = IconCloudSphereLogic.placements(
                    of: points,
                    turnedBy: rotation,
                    in: size,
                    symbolSize: symbolSize
                )
                for placement in placements {
                    guard let symbol = context.resolveSymbol(id: placement.index) else { continue }
                    var layer = context
                    layer.opacity = placement.opacity
                    layer.translateBy(x: placement.center.x, y: placement.center.y)
                    layer.scaleBy(x: placement.scale, y: placement.scale)
                    layer.draw(symbol, at: .zero)
                    if placement.index == selected {
                        let ring = symbolSize / 2 + 5
                        layer.stroke(
                            Path(ellipseIn: CGRect(x: -ring, y: -ring, width: ring * 2, height: ring * 2)),
                            with: .color(items[placement.index].color),
                            lineWidth: 2.5
                        )
                    }
                }
            } symbols: {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    IconCloudSphereSymbol(item: item, size: symbolSize)
                        .tag(index)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 4)
                .updating($isDragging) { _, isDragging, _ in isDragging = true }
                .onChanged { value in
                    if value.startLocation != dragStart {
                        dragStart = value.startLocation
                        lastTranslation = .zero
                        motion = motion.restarted(at: .now, idleSpeed: 0)
                        selection = nil
                    }
                    let delta = CGSize(
                        width: value.translation.width - lastTranslation.width,
                        height: value.translation.height - lastTranslation.height
                    )
                    lastTranslation = value.translation
                    let radius = IconCloudSphereLogic.radius(in: size, symbolSize: symbolSize)
                    motion.base = simd_normalize(IconCloudSphereLogic.dragRotation(by: delta, radius: radius) * motion.base)
                }
                .onEnded { value in
                    dragStart = nil
                    var next = motion.restarted(at: .now, idleSpeed: idleSpeed)
                    if !reduceMotion, let axis = IconCloudSphereLogic.axis(for: value.velocity) {
                        next.axis = axis
                        next.angle = IconCloudSphereLogic.coastAngle(
                            forVelocity: value.velocity,
                            radius: IconCloudSphereLogic.radius(in: size, symbolSize: symbolSize)
                        )
                    }
                    motion = next
                }
        )
        .onTapGesture { location in
            let placements = IconCloudSphereLogic.placements(
                of: points,
                turnedBy: motion.rotation(at: .now),
                in: size,
                symbolSize: symbolSize
            )
            let id = IconCloudSphereLogic.hit(at: location, in: placements, symbolSize: symbolSize).map { items[$0].id }
            if id == selection { restart(centering: id) } else { selection = id }
        }
        .onAppear { restart(centering: selection) }
        .onChange(of: selection) { restart(centering: selection) }
        .onChange(of: reduceMotion) { restart(centering: selection) }
        .onChange(of: speed) { restart(centering: selection) }
        .onChange(of: isDragging) {
            guard !isDragging, dragStart != nil else { return }
            dragStart = nil
            restart()
        }
        .task(id: motion) {
            guard motion.angle != 0 else { return }
            try? await Task.sleep(for: .seconds(IconCloudSphereMotion.settleTime))
            guard !Task.isCancelled else { return }
            motion = motion.restarted(at: .now, idleSpeed: motion.idleSpeed)
        }
        .accessibilityElement(children: .contain)
        .accessibilityChildren {
            ZStack {
                ForEach(items) { item in
                    Button {
                        selection = item.id
                    } label: {
                        Text(item.title)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .accessibilityAddTraits(item.id == selection ? .isSelected : [])
                }
            }
        }
    }

    /// Starts again from where the sphere is now, turning the symbol of `id` to the middle when there is one.
    private func restart(centering id: String? = nil) {
        var next = motion.restarted(at: .now, idleSpeed: idleSpeed)
        if let index = items.firstIndex(where: { $0.id == id }) {
            let turn = IconCloudSphereLogic.centering(next.base.act(points[index]))
            if reduceMotion {
                next.base = simd_normalize(turn * next.base)
            } else if turn.angle > 0.000_1 {
                next.axis = turn.axis
                next.angle = turn.angle
            }
        }
        motion = next
    }
}

/// The view a symbol is drawn from, at the size it has in front.
private struct IconCloudSphereSymbol: View {
    let item: IconCloudSphereItem
    let size: CGFloat

    var body: some View {
        Image(systemName: item.systemImage)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(item.color)
            .frame(width: size, height: size)
            .background(item.color.opacity(0.18), in: .circle)
            .background(.background, in: .circle)
            .overlay { Circle().strokeBorder(item.color.opacity(0.45), lineWidth: 1) }
    }
}

/// Where a symbol lands on the screen, and how near it is.
nonisolated struct IconCloudSpherePlacement: Equatable {
    /// The position of the item in the list.
    var index: Int
    var center: CGPoint
    /// 1 in front, down to 0.5 at the back.
    var scale: Double
    /// From -1 at the back to 1 in front.
    var depth: Double

    var opacity: Double { 0.2 + 0.8 * (depth + 1) / 2 }
}

/// Where the sphere is turned at any moment: a starting orientation, a turn it eases into, and a
/// steady idle turn around the vertical axis. Only gestures change it, never the clock.
nonisolated struct IconCloudSphereMotion: Equatable {
    /// How quickly a turn eases in, per second. A turn is nearly done after `1 / rate` seconds.
    static let rate = 4.0
    /// After this many seconds a turn counts as done.
    static let settleTime = 2.0

    var base = simd_quatd(ix: 0, iy: 0, iz: 0, r: 1)
    var start: Date
    var axis = SIMD3<Double>(0, 1, 0)
    var angle = 0.0
    var idleSpeed = 0.0

    var isStill: Bool { angle == 0 && idleSpeed == 0 }

    func rotation(at date: Date) -> simd_quatd {
        guard !isStill else { return base }
        let elapsed = max(date.timeIntervalSince(start), 0)
        let eased = simd_quatd(angle: angle * (1 - exp(-Self.rate * elapsed)), axis: axis)
        let idle = simd_quatd(angle: idleSpeed * elapsed, axis: SIMD3(0, 1, 0))
        return simd_normalize(idle * eased * base)
    }

    /// A motion that starts at `date` from the orientation this one has then, with no turn left.
    func restarted(at date: Date, idleSpeed: Double) -> Self {
        IconCloudSphereMotion(base: rotation(at: date), start: date, idleSpeed: idleSpeed)
    }
}

/// The geometry of the sphere: `x` points right, `y` up and `z` at the viewer.
nonisolated enum IconCloudSphereLogic {
    /// How far the eye is from the center, in radii of the sphere.
    static let cameraDistance = 3.0

    /// `count` points spread evenly over the unit sphere, on a Fibonacci lattice.
    static func points(count: Int) -> [SIMD3<Double>] {
        guard count > 0 else { return [] }
        let goldenAngle = Double.pi * (3 - sqrt(5))
        return (0..<count).map { index in
            let y = 1 - 2 * (Double(index) + 0.5) / Double(count)
            let ring = sqrt(1 - y * y)
            let angle = goldenAngle * Double(index)
            return SIMD3(cos(angle) * ring, y, sin(angle) * ring)
        }
    }

    /// The axis a drag or a flick in this direction turns the sphere around, or `nil` without one.
    static func axis(for translation: CGSize) -> SIMD3<Double>? {
        let length = hypot(translation.width, translation.height)
        guard length > 0, length.isFinite else { return nil }
        return SIMD3(translation.height / length, translation.width / length, 0)
    }

    /// The radius of the sphere in a view of `size`, in points, leaving room for the symbols at its edge.
    static func radius(in size: CGSize, symbolSize: CGFloat) -> Double {
        max(min(size.width, size.height) - symbolSize, 0) / 2
    }

    /// How far a symbol in the middle moves on the screen when the sphere turns by one radian, in points.
    static func pointsPerRadian(radius: Double) -> Double {
        radius * sqrt((cameraDistance + 1) / (cameraDistance - 1))
    }

    /// The turn that moves the symbol in the middle by `translation` on a sphere of `radius` points.
    ///
    /// A symbol in the middle keeps up with the finger; one nearer the edge moves less, as on a globe.
    static func dragRotation(by translation: CGSize, radius: Double) -> simd_quatd {
        let scale = pointsPerRadian(radius: radius)
        guard scale > 0, let axis = axis(for: translation) else { return simd_quatd(ix: 0, iy: 0, iz: 0, r: 1) }
        return simd_quatd(angle: hypot(translation.width, translation.height) / scale, axis: axis)
    }

    /// How far a sphere of `radius` points coasts after a flick at `velocity`, in points per second,
    /// up to one whole turn.
    static func coastAngle(forVelocity velocity: CGSize, radius: Double) -> Double {
        let scale = pointsPerRadian(radius: radius)
        guard scale > 0 else { return 0 }
        return min(hypot(velocity.width, velocity.height) / scale / IconCloudSphereMotion.rate, 2 * .pi)
    }

    /// The shortest turn that brings `point`, on the unit sphere, to the front.
    static func centering(_ point: SIMD3<Double>) -> simd_quatd {
        let front = SIMD3<Double>(0, 0, 1)
        if simd_dot(point, front) < -0.999_999 { return simd_quatd(angle: .pi, axis: SIMD3(0, 1, 0)) }
        return simd_quatd(from: simd_normalize(point), to: front)
    }

    /// A point of the unit sphere seen in perspective.
    ///
    /// - Returns: The offset from the middle, with `y` pointing down, in a disc of radius 1 that
    ///   holds the whole sphere, and the scale, 1 in front and 0.5 at the back.
    static func project(_ point: SIMD3<Double>) -> (offset: CGPoint, scale: Double) {
        let distance = cameraDistance
        let perspective = distance / (distance - point.z)
        let extent = distance / sqrt(distance * distance - 1)
        return (
            CGPoint(x: point.x * perspective / extent, y: -point.y * perspective / extent),
            (distance - 1) / (distance - point.z)
        )
    }

    /// Every point turned and placed in a view of `size`, ordered from the back to the front.
    static func placements(
        of points: [SIMD3<Double>],
        turnedBy rotation: simd_quatd,
        in size: CGSize,
        symbolSize: CGFloat
    ) -> [IconCloudSpherePlacement] {
        let radius = Self.radius(in: size, symbolSize: symbolSize)
        return points.enumerated()
            .map { index, point in
                let turned = rotation.act(point)
                let projection = project(turned)
                return IconCloudSpherePlacement(
                    index: index,
                    center: CGPoint(
                        x: size.width / 2 + projection.offset.x * radius,
                        y: size.height / 2 + projection.offset.y * radius
                    ),
                    scale: projection.scale,
                    depth: turned.z
                )
            }
            .sorted { $0.depth < $1.depth }
    }

    /// The index of the front-most symbol on the front half under `location`, which answers across
    /// at least 44 points.
    static func hit(at location: CGPoint, in placements: [IconCloudSpherePlacement], symbolSize: CGFloat) -> Int? {
        placements.reversed().first { placement in
            let reach = max(symbolSize * placement.scale, 44) / 2
            return placement.depth > 0
                && hypot(location.x - placement.center.x, location.y - placement.center.y) <= reach
        }?.index
    }
}

// MARK: - Demo

struct IconCloudSphereDemo: View {
    @State private var selection: String?
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let items: [IconCloudSphereItem] = [
        .init("Hammer", systemImage: "hammer.fill", color: .orange),
        .init("Camera", systemImage: "camera.fill", color: .cyan),
        .init("Paintbrush", systemImage: "paintbrush.fill", color: .pink),
        .init("Headphones", systemImage: "headphones", color: .mint),
        .init("Wrench", systemImage: "wrench.adjustable.fill", color: .yellow),
        .init("Film", systemImage: "film.fill", color: .purple),
        .init("Pencil", systemImage: "pencil", color: .orange),
        .init("Microphone", systemImage: "mic.fill", color: .cyan),
        .init("Scissors", systemImage: "scissors", color: .pink),
        .init("Music", systemImage: "music.note", color: .mint),
        .init("Ruler", systemImage: "ruler.fill", color: .yellow),
        .init("Video", systemImage: "video.fill", color: .purple),
        .init("Screwdriver", systemImage: "screwdriver.fill", color: .orange),
        .init("Photos", systemImage: "photo.fill", color: .cyan),
        .init("Palette", systemImage: "paintpalette.fill", color: .pink),
        .init("Speaker", systemImage: "speaker.wave.2.fill", color: .mint),
        .init("Level", systemImage: "level.fill", color: .yellow),
        .init("Guitars", systemImage: "guitars.fill", color: .purple),
        .init("Eyedropper", systemImage: "eyedropper.full", color: .orange),
        .init("Television", systemImage: "tv.fill", color: .cyan),
        .init("Pen", systemImage: "paintbrush.pointed.fill", color: .pink),
        .init("Waveform", systemImage: "waveform", color: .mint),
        .init("Toolbox", systemImage: "wrench.and.screwdriver.fill", color: .yellow),
        .init("Game Controller", systemImage: "gamecontroller.fill", color: .purple),
        .init("Aperture", systemImage: "camera.aperture", color: .orange),
        .init("Piano", systemImage: "pianokeys", color: .cyan),
        .init("Book", systemImage: "book.fill", color: .pink),
        .init("Radio", systemImage: "radio.fill", color: .mint),
        .init("Lightbulb", systemImage: "lightbulb.fill", color: .yellow),
        .init("Theater", systemImage: "theatermasks.fill", color: .purple),
    ]

    private var selectedItem: IconCloudSphereItem? { items.first { $0.id == selection } }

    var body: some View {
        ZStack {
            RadialGradient(
                colors: [Color(red: 0.12, green: 0.1, blue: 0.24), Color(red: 0.03, green: 0.03, blue: 0.07)],
                center: .center,
                startRadius: 20,
                endRadius: 520
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                VStack(spacing: 6) {
                    Text("Creative Toolkit")
                        .font(.largeTitle.bold())
                    Text("Drag to spin it. Tap a tool to bring it forward.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.65))
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 24)

                Spacer(minLength: 0)

                IconCloudSphere(items: items, selection: $selection)
                    .padding(.horizontal, 16)

                Spacer(minLength: 0)

                Group {
                    if let item = selectedItem {
                        HStack(spacing: 8) {
                            Image(systemName: item.systemImage)
                                .foregroundStyle(item.color)
                                .accessibilityHidden(true)
                            Text(item.title)
                        }
                        .accessibilityElement(children: .combine)
                    } else {
                        Text("Nothing selected")
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
                .font(.headline)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(.white.opacity(0.08), in: .capsule)
                .padding(.bottom, 32)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
        }
        .environment(\.colorScheme, .dark)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.6))
                guard !Task.isCancelled, isAutoPlaying, !reduceMotion else { return }
                step += 1
                selection = items[(step * 7) % items.count].id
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
    IconCloudSphereDemo()
}
