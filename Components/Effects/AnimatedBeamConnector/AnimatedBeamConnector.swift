// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum AnimatedBeamConnectorLogic {
    /// The control point of the curve between two points, `curvature` points away from their midpoint.
    ///
    /// The bend is at right angles to the line, and positive values bend it upward whichever way
    /// it runs, so mirroring both points mirrors the curve. A vertical line bends toward the
    /// trailing side of `layoutDirection`: right in left-to-right, left in right-to-left.
    static func controlPoint(
        from start: CGPoint, to end: CGPoint, curvature: CGFloat, layoutDirection: LayoutDirection = .leftToRight
    ) -> CGPoint {
        let middle = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
        let dx = end.x - start.x
        let dy = end.y - start.y
        let length = (dx * dx + dy * dy).squareRoot()
        guard length > 0, curvature != 0 else { return middle }

        var normal = CGVector(dx: dy / length, dy: -dx / length)
        let trailing: CGFloat = layoutDirection == .rightToLeft ? -1 : 1
        if normal.dy > 0 || (normal.dy == 0 && normal.dx * trailing < 0) {
            normal = CGVector(dx: -normal.dx, dy: -normal.dy)
        }
        return CGPoint(x: middle.x + normal.dx * curvature, y: middle.y + normal.dy * curvature)
    }

    /// The stretch of the line the pulse covers at `time`, as fractions of its length, tail first.
    ///
    /// The pulse enters at 0 and leaves past 1 once every `duration` seconds, so the window
    /// reaches outside 0...1 while it does. Returns `nil` before `delay` and for invalid timing.
    static func pulseWindow(time: Double, duration: Double, delay: Double = 0, length: Double) -> ClosedRange<Double>? {
        guard duration > 0, length > 0, time.isFinite, time >= delay else { return nil }
        let length = min(length, 1)
        let progress = ((time - delay) / duration).truncatingRemainder(dividingBy: 1)
        let head = progress * (1 + length)
        return (head - length)...head
    }

    /// How far the lines may reach outside the frame of the nodes, in points.
    ///
    /// A curve passes half its bend away from the straight line, and the glow of the pulse
    /// spreads a few line widths further.
    static func overflow(curvatures: [CGFloat], lineWidth: CGFloat) -> CGFloat {
        let bend = curvatures.map { abs($0) }.max() ?? 0
        return bend / 2 + max(lineWidth, 0) * 4
    }
}

/// A line between two nodes of an ``AnimatedBeamConnector``.
nonisolated struct AnimatedBeamConnectorConnection: Sendable {
    /// The id the start node passed to `animatedBeamConnectorNode(_:)`.
    var from: String
    /// The id the end node passed to `animatedBeamConnectorNode(_:)`.
    var to: String
    /// The seconds the first pulse waits after the connector appears.
    var delay: Double = 0
    /// Whether the pulse travels from `to` back to `from`.
    var isReversed = false
    /// The bend of this line in points, which replaces the connector's own.
    ///
    /// Positive bends upward, and a vertical line toward the trailing side.
    var curvature: CGFloat?
}

private struct AnimatedBeamConnectorAnchorKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Marks this view as a node that the lines of the enclosing ``AnimatedBeamConnector`` join.
    ///
    /// - Parameters:
    ///   - id: The name a connection uses for this node in `from` or `to`.
    func animatedBeamConnectorNode(_ id: String) -> some View {
        anchorPreference(key: AnimatedBeamConnectorAnchorKey.self, value: .bounds) { [id: $0] }
    }
}

/// A container that joins its nodes with curved lines, along which a bright pulse of gradient travels.
///
/// Mark the views inside `content` with `animatedBeamConnectorNode(_:)`, then name the pairs to
/// join in `connections`. The lines run from the center of one node to the center of the other,
/// behind them, so give the nodes an opaque background. They follow the real frames, which keeps
/// them right in a right-to-left layout. A bent line may pass outside the container by half its
/// bend: leave that room around the nodes if a parent clips its content.
///
/// With Reduce Motion on, the lines stay still with the gradient along their whole length. The
/// lines are hidden from VoiceOver; the nodes keep their own labels.
struct AnimatedBeamConnector<Content: View>: View {
    /// The pairs of nodes to join, drawn in order.
    var connections: [AnimatedBeamConnectorConnection]
    /// How far each line bends from straight, in points.
    ///
    /// Positive bends upward, and a vertical line toward the trailing side, so a right-to-left
    /// layout mirrors it. The middle of the curve passes half this distance from the straight line.
    var curvature: CGFloat = 0
    /// The color at the back of the pulse, where it fades out.
    var tail: Color = .orange
    /// The color at the front of the pulse.
    var head: Color = .purple
    /// The color of the line the pulse travels along.
    var lineColor: Color = .secondary.opacity(0.25)
    /// The thickness of the lines, in points.
    var lineWidth: CGFloat = 2
    /// The seconds a pulse takes to travel a line and leave it.
    var duration: Double = 3
    /// How much of a line the pulse covers, as a fraction from 0 to 1.
    var pulseLength: Double = 0.35
    /// The nodes and anything else the lines go behind.
    @ViewBuilder var content: Content

    @State private var start = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        let connections = connections
        let style = AnimatedBeamConnectorStyle(
            curvature: curvature, tail: tail, head: head, lineColor: lineColor,
            lineWidth: lineWidth, duration: duration, pulseLength: pulseLength, layoutDirection: layoutDirection
        )
        let margin = AnimatedBeamConnectorLogic.overflow(
            curvatures: [curvature] + connections.compactMap(\.curvature), lineWidth: lineWidth
        )
        let start = start
        let reduceMotion = reduceMotion

        content.backgroundPreferenceValue(AnimatedBeamConnectorAnchorKey.self) { anchors in
            GeometryReader { proxy in
                let frames = anchors.mapValues { proxy[$0] }

                TimelineView(.animation(paused: reduceMotion)) { timeline in
                    let time = timeline.date.timeIntervalSince(start)

                    Canvas { context, _ in
                        for connection in connections {
                            guard let from = frames[connection.from], let to = frames[connection.to] else { continue }
                            style.draw(connection, from: from, to: to, time: reduceMotion ? nil : time, in: context)
                        }
                    }
                }
            }
            .padding(-margin)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

private nonisolated struct AnimatedBeamConnectorStyle: Sendable {
    let curvature: CGFloat
    let tail: Color
    let head: Color
    let lineColor: Color
    let lineWidth: CGFloat
    let duration: Double
    let pulseLength: Double
    let layoutDirection: LayoutDirection

    private let slices = 24

    func draw(_ connection: AnimatedBeamConnectorConnection, from: CGRect, to: CGRect, time: Double?, in context: GraphicsContext) {
        let width = max(lineWidth, 0)
        guard width > 0 else { return }

        let start = CGPoint(x: connection.isReversed ? to.midX : from.midX, y: connection.isReversed ? to.midY : from.midY)
        let end = CGPoint(x: connection.isReversed ? from.midX : to.midX, y: connection.isReversed ? from.midY : to.midY)
        let control = AnimatedBeamConnectorLogic.controlPoint(
            from: start, to: end, curvature: connection.curvature ?? curvature, layoutDirection: layoutDirection
        )

        var line = Path()
        line.move(to: start)
        line.addQuadCurve(to: end, control: control)
        context.stroke(line, with: .color(lineColor), style: StrokeStyle(lineWidth: width, lineCap: .round))

        let window: ClosedRange<Double>? = if let time {
            AnimatedBeamConnectorLogic.pulseWindow(time: time, duration: duration, delay: connection.delay, length: pulseLength)
        } else {
            0...1
        }
        guard let window else { return }

        var pieces: [(path: Path, shading: GraphicsContext.Shading)] = []
        let step = (window.upperBound - window.lowerBound) / Double(slices)
        for slice in 0..<slices {
            let lower = max(window.lowerBound + step * Double(slice), 0)
            let upper = min(window.lowerBound + step * Double(slice + 1) + 0.002, 1)
            guard upper > lower else { continue }
            let fraction = Double(slice + 1) / Double(slices)
            pieces.append((line.trimmedPath(from: lower, to: upper), .color(tail.mix(with: head, by: fraction).opacity(fraction))))
        }

        var glow = context
        glow.addFilter(.blur(radius: width * 2))
        glow.drawLayer { layer in
            for piece in pieces {
                layer.stroke(piece.path, with: piece.shading, style: StrokeStyle(lineWidth: width * 2, lineCap: .round))
            }
        }
        for piece in pieces {
            context.stroke(piece.path, with: piece.shading, lineWidth: width)
        }
    }
}

// MARK: - Demo

struct AnimatedBeamConnectorDemo: View {
    @ScaledMetric(relativeTo: .title) private var nodeSize: CGFloat = 56
    @ScaledMetric(relativeTo: .title) private var hubSize: CGFloat = 84

    private var nodeDiameter: CGFloat { min(nodeSize, 80) }
    private var hubDiameter: CGFloat { min(hubSize, 112) }

    private let inputs: [(id: String, symbol: String, label: LocalizedStringResource)] = [
        ("mail", "envelope.fill", "Mail"),
        ("calendar", "calendar", "Calendar"),
        ("notes", "note.text", "Notes"),
    ]
    private let outputs: [(id: String, symbol: String, label: LocalizedStringResource)] = [
        ("phone", "smartphone", "Phone"),
        ("laptop", "laptopcomputer", "Laptop"),
        ("watch", "watch.analog", "Watch"),
    ]

    private var connections: [AnimatedBeamConnectorConnection] {
        let bends: [CGFloat] = [36, 0, -36]
        let left = inputs.indices.map { index in
            AnimatedBeamConnectorConnection(from: inputs[index].id, to: "hub", delay: Double(index) * 0.35, curvature: bends[index])
        }
        let right = outputs.indices.map { index in
            AnimatedBeamConnectorConnection(from: "hub", to: outputs[index].id, delay: 1.2 + Double(index) * 0.35, curvature: bends[index])
        }
        return left + right
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 36) {
                VStack(spacing: 8) {
                    Text("Everything in sync")
                        .font(.largeTitle.bold())
                    Text("Your mail, calendar and notes flow through one place to every device you own.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)

                AnimatedBeamConnector(connections: connections, tail: .cyan, head: .indigo, lineWidth: 3, duration: 2.4, pulseLength: 0.4) {
                    HStack {
                        column(inputs)
                        Spacer(minLength: 12)
                        hub
                        Spacer(minLength: 12)
                        column(outputs)
                    }
                }
                .padding(.vertical, 8)

                Label("Last synced just now", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 32)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }

    private func column(_ nodes: [(id: String, symbol: String, label: LocalizedStringResource)]) -> some View {
        VStack(spacing: nodeDiameter) {
            ForEach(nodes, id: \.id) { node in
                Image(systemName: node.symbol)
                    .font(.title2)
                    .foregroundStyle(.primary)
                    .frame(width: nodeDiameter, height: nodeDiameter)
                    .background(Color(.secondarySystemGroupedBackground), in: .circle)
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                    .animatedBeamConnectorNode(node.id)
                    .accessibilityLabel(Text(node.label))
            }
        }
    }

    private var hub: some View {
        Image(systemName: "arrow.triangle.2.circlepath")
            .font(.largeTitle.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: hubDiameter, height: hubDiameter)
            .background(
                LinearGradient(colors: [.cyan, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: .circle
            )
            .shadow(color: .indigo.opacity(0.35), radius: 14, y: 6)
            .animatedBeamConnectorNode("hub")
            .accessibilityLabel(Text("Sync hub"))
    }
}

#Preview {
    AnimatedBeamConnectorDemo()
}
