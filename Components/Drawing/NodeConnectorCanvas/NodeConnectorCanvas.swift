// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A box on a ``NodeConnectorCanvas``, with an input port on its leading side and an output port
/// on its trailing side.
nonisolated struct NodeConnectorCanvasNode: Identifiable, Equatable, Sendable {
    /// What connections refer to. Unique in a graph.
    var id: String
    /// The name shown on the node and read by VoiceOver.
    var title: LocalizedStringResource
    /// The SF Symbol drawn before the title.
    var systemImage: String
    /// Where the center of the node sits, in points from the top-left corner of the canvas.
    var position: CGPoint
}

/// A wire from the output of one node to the input of another.
nonisolated struct NodeConnectorCanvasConnection: Hashable, Sendable {
    /// The node whose output the wire leaves.
    var from: String
    /// The node whose input the wire enters.
    var to: String
}

/// The two ports of a node.
nonisolated enum NodeConnectorCanvasPort: Sendable {
    case input, output
}

/// The nodes of a ``NodeConnectorCanvas`` and the connections between them, as a value an app
/// can store.
nonisolated struct NodeConnectorCanvasGraph: Equatable, Sendable {
    /// The nodes, drawn in this order, so the last one is on top.
    var nodes: [NodeConnectorCanvasNode]
    /// The wires between them.
    var connections: Set<NodeConnectorCanvasConnection> = []

    /// Whether a wire from the output of `from` to the input of `to` may be added: both nodes
    /// exist, they are different, the wire is not there yet and it would not close a cycle.
    func canConnect(_ from: String, to: String) -> Bool {
        guard from != to, contains(from), contains(to) else { return false }
        guard !connections.contains(NodeConnectorCanvasConnection(from: from, to: to)) else { return false }
        return !reaches(from: to, target: from)
    }

    /// Adds the wire when ``canConnect(_:to:)`` allows it.
    ///
    /// - Returns: Whether the wire was added.
    @discardableResult
    mutating func connect(_ from: String, to: String) -> Bool {
        guard canConnect(from, to: to) else { return false }
        connections.insert(NodeConnectorCanvasConnection(from: from, to: to))
        return true
    }

    /// The nodes the output of a node sends to, in the order of ``nodes``.
    func outputs(of id: String) -> [NodeConnectorCanvasNode] {
        nodes.filter { connections.contains(NodeConnectorCanvasConnection(from: id, to: $0.id)) }
    }

    /// The nodes the input of a node receives from, in the order of ``nodes``.
    func inputs(of id: String) -> [NodeConnectorCanvasNode] {
        nodes.filter { connections.contains(NodeConnectorCanvasConnection(from: $0.id, to: id)) }
    }

    private func contains(_ id: String) -> Bool {
        nodes.contains { $0.id == id }
    }

    private func reaches(from start: String, target: String) -> Bool {
        var visited: Set<String> = []
        var pending = [start]
        while let id = pending.popLast() {
            if id == target { return true }
            guard visited.insert(id).inserted else { continue }
            pending += connections.filter { $0.from == id }.map(\.to)
        }
        return false
    }
}

/// The geometry of a ``NodeConnectorCanvas``: ports, wires and what lies under a touch.
nonisolated enum NodeConnectorCanvasLogic {
    /// Where a port of a node sits: the middle of its leading side for the input, of its
    /// trailing side for the output.
    static func point(of port: NodeConnectorCanvasPort, of node: NodeConnectorCanvasNode, nodeSize: CGSize) -> CGPoint {
        let offset = nodeSize.width / 2
        return CGPoint(x: node.position.x + (port == .input ? -offset : offset), y: node.position.y)
    }

    /// The two control points of the bezier between an output and an input.
    ///
    /// The wire leaves and enters horizontally, bent by half the horizontal distance, kept
    /// between `minimumBend` and `maximumBend` so a short wire still curves and a backward one
    /// does not swing far outside its nodes.
    static func controlPoints(from start: CGPoint, to end: CGPoint, minimumBend: CGFloat = 40, maximumBend: CGFloat = 90) -> (CGPoint, CGPoint) {
        let bend = min(max(abs(end.x - start.x) / 2, minimumBend), maximumBend)
        return (CGPoint(x: start.x + bend, y: start.y), CGPoint(x: end.x - bend, y: end.y))
    }

    /// The wire between an output and an input.
    static func wire(from start: CGPoint, to end: CGPoint) -> Path {
        let (first, second) = controlPoints(from: start, to: end)
        var path = Path()
        path.move(to: start)
        path.addCurve(to: end, control1: first, control2: second)
        return path
    }

    /// The point halfway along the wire between an output and an input.
    static func midpoint(from start: CGPoint, to end: CGPoint) -> CGPoint {
        let (first, second) = controlPoints(from: start, to: end)
        func half(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat { (a + 3 * (b + c) + d) / 8 }
        return CGPoint(x: half(start.x, first.x, second.x, end.x), y: half(start.y, first.y, second.y, end.y))
    }

    /// The node whose port of that kind is nearest to `point`, if it lies within `radius`.
    static func node(withPort port: NodeConnectorCanvasPort, at point: CGPoint, in nodes: [NodeConnectorCanvasNode], nodeSize: CGSize, radius: CGFloat) -> String? {
        let distances = nodes.map { node in
            let center = self.point(of: port, of: node, nodeSize: nodeSize)
            return (id: node.id, distance: hypot(center.x - point.x, center.y - point.y))
        }
        return distances.filter { $0.distance <= radius }.min { $0.distance < $1.distance }?.id
    }

    /// The topmost node whose box holds `point`.
    static func node(at point: CGPoint, in nodes: [NodeConnectorCanvasNode], nodeSize: CGSize) -> String? {
        nodes.last { node in
            CGRect(x: node.position.x - nodeSize.width / 2, y: node.position.y - nodeSize.height / 2, width: nodeSize.width, height: nodeSize.height).contains(point)
        }?.id
    }

    /// The center of a node moved so the whole node stays inside a canvas of `size`. An empty
    /// size, before the canvas is laid out, leaves it where it is.
    static func clamped(_ center: CGPoint, nodeSize: CGSize, in size: CGSize) -> CGPoint {
        guard size.width > 0, size.height > 0 else { return center }
        let halfWidth = nodeSize.width / 2
        let halfHeight = nodeSize.height / 2
        return CGPoint(
            x: min(max(center.x, halfWidth), max(size.width - halfWidth, halfWidth)),
            y: min(max(center.y, halfHeight), max(size.height - halfHeight, halfHeight))
        )
    }
}

/// A wire as a shape whose ends animate, so it follows a node that moves with an animation.
nonisolated struct NodeConnectorCanvasWire: Shape {
    /// The output the wire leaves.
    var start: CGPoint
    /// The input the wire enters.
    var end: CGPoint

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { AnimatablePair(start.animatableData, end.animatableData) }
        set {
            start.animatableData = newValue.first
            end.animatableData = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        NodeConnectorCanvasLogic.wire(from: start, to: end)
    }
}

/// A small node editor: boxes on a dotted grid joined by bezier wires.
///
/// Drag a node to move it; its wires follow. Drag from the output port on the trailing side of
/// a node to draw a wire, and release it on the input of another node, which lights up when it
/// can take it. A wire to the same node, a repeated wire or one that closes a cycle is refused.
/// Tap a wire to select it and its button to delete it. A wire added from outside, like by
/// VoiceOver, draws itself in, unless Reduce Motion is on.
///
/// The canvas stays left to right in a right-to-left layout, like any diagram, and its text
/// stops growing at the largest size that is not an accessibility one, because the nodes keep
/// their size and place. VoiceOver reads each node with its connections and offers actions to
/// connect it to the nodes that can take it and to remove its wires. The accent is the tint.
struct NodeConnectorCanvas: View {
    /// The nodes and their connections. The canvas writes it as nodes move and wires change.
    @Binding var graph: NodeConnectorCanvasGraph
    /// The size of every node, in points.
    var nodeSize = CGSize(width: 136, height: 52)

    private let portSize: CGFloat = 12
    private let portReach: CGFloat = 24
    private let cornerRadius: CGFloat = 14

    @State private var size = CGSize.zero
    @State private var drag: NodeConnectorCanvasDrag?
    @State private var selection: NodeConnectorCanvasConnection?
    @State private var dropped: NodeConnectorCanvasConnection?
    @State private var hasAppeared = false
    @GestureState private var isDragging = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The room a node keeps inside the canvas: its box, its ports and a margin around them.
    private var footprint: CGSize {
        CGSize(width: nodeSize.width + portSize * 2, height: nodeSize.height + portSize)
    }

    var body: some View {
        let nodes = graph.nodes.map { node in
            var node = node
            node.position = NodeConnectorCanvasLogic.clamped(node.position, nodeSize: footprint, in: size)
            return node
        }
        let target = target(in: nodes)

        ZStack {
            grid
                .onTapGesture { selection = nil }

            ForEach(Array(graph.connections), id: \.self) { connection in
                if let ends = ends(of: connection, in: nodes) {
                    NodeConnectorCanvasWireView(
                        start: ends.start,
                        end: ends.end,
                        isSelected: selection == connection,
                        drawsIn: hasAppeared && !reduceMotion && connection != dropped
                    ) {
                        selection = selection == connection ? nil : connection
                    }
                    .transition(.opacity)
                }
            }

            if case .wire(let from, let point) = drag, let node = nodes.first(where: { $0.id == from }) {
                let end = nodes.first { $0.id == target }.map { NodeConnectorCanvasLogic.point(of: .input, of: $0, nodeSize: nodeSize) } ?? point
                NodeConnectorCanvasWire(start: NodeConnectorCanvasLogic.point(of: .output, of: node, nodeSize: nodeSize), end: end)
                    .stroke(.tint, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [6, 5]))
                    .allowsHitTesting(false)
            }

            ForEach(nodes) { node in
                nodeView(node, isTarget: node.id == target)
            }

            if let selection, graph.connections.contains(selection), let ends = ends(of: selection, in: nodes) {
                deleteButton(selection)
                    .position(NodeConnectorCanvasLogic.midpoint(from: ends.start, to: ends.end))
                    .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .contentShape(.rect)
        .simultaneousGesture(move(nodes))
        .onChange(of: isDragging) { _, dragging in
            if !dragging { drag = nil }
        }
        .animation(.snappy(duration: 0.25), value: selection)
        .sensoryFeedback(.selection, trigger: target) { _, new in new != nil }
        .sensoryFeedback(.impact(weight: .light), trigger: graph.connections.count) { old, new in new > old }
        .onAppear { hasAppeared = true }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
    }

    private var grid: some View {
        Canvas { context, size in
            let spacing: CGFloat = 20
            var dots = Path()
            for x in stride(from: spacing / 2, through: size.width, by: spacing) {
                for y in stride(from: spacing / 2, through: size.height, by: spacing) {
                    dots.addEllipse(in: CGRect(x: x - 1, y: y - 1, width: 2, height: 2))
                }
            }
            context.fill(dots, with: .color(.secondary.opacity(0.35)))
        }
        .background(Color(.secondarySystemBackground))
        .contentShape(.rect)
        .accessibilityHidden(true)
    }

    private func nodeView(_ node: NodeConnectorCanvasNode, isTarget: Bool) -> some View {
        let isMoving = drag?.movedNode == node.id

        return HStack(spacing: 8) {
            Image(systemName: node.systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tint)
                .frame(width: 28, height: 28)
                .background(.tint.opacity(0.15), in: .rect(cornerRadius: 8))
                .accessibilityHidden(true)
            Text(node.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(width: nodeSize.width, height: nodeSize.height)
        .background(Color(.tertiarySystemBackground), in: .rect(cornerRadius: cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(isMoving || isTarget ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator), lineWidth: isTarget ? 2 : 1)
        }
        .overlay(alignment: .leading) {
            port(isFilled: !graph.inputs(of: node.id).isEmpty || isTarget)
                .scaleEffect(isTarget ? 1.5 : 1)
                .offset(x: -portSize / 2)
        }
        .overlay(alignment: .trailing) {
            port(isFilled: true)
                .offset(x: portSize / 2)
        }
        .shadow(color: .black.opacity(isMoving ? 0.2 : 0.08), radius: isMoving ? 10 : 3, y: isMoving ? 5 : 1)
        .scaleEffect(isMoving && !reduceMotion ? 1.04 : 1)
        .animation(.snappy(duration: 0.2), value: [isMoving, isTarget])
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(node.title))
        .accessibilityValue(connectionsText(of: node))
        .accessibilityActions {
            ForEach(graph.nodes.filter { graph.canConnect(node.id, to: $0.id) }) { other in
                Button {
                    graph.connect(node.id, to: other.id)
                } label: {
                    Text("Connect to \(Text(other.title))")
                }
            }
            ForEach(graph.nodes.filter { isConnected(node.id, $0.id) }) { other in
                Button {
                    graph.connections.remove(NodeConnectorCanvasConnection(from: node.id, to: other.id))
                    graph.connections.remove(NodeConnectorCanvasConnection(from: other.id, to: node.id))
                } label: {
                    Text("Disconnect from \(Text(other.title))")
                }
            }
        }
        .position(node.position)
        .zIndex(isMoving ? 1 : 0)
    }

    private func port(isFilled: Bool) -> some View {
        Circle()
            .fill(isFilled ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(.tertiarySystemBackground)))
            .strokeBorder(.tint, lineWidth: 2)
            .frame(width: portSize, height: portSize)
    }

    private func deleteButton(_ connection: NodeConnectorCanvasConnection) -> some View {
        Button("Delete connection", systemImage: "trash", role: .destructive) {
            graph.connections.remove(connection)
            selection = nil
        }
        .labelStyle(.iconOnly)
        .font(.footnote.weight(.bold))
        .foregroundStyle(.white)
        .frame(width: 32, height: 32)
        .background(.red, in: .circle)
        .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
        .padding(6)
        .contentShape(.circle)
        .padding(-6)
    }

    private func move(_ nodes: [NodeConnectorCanvasNode]) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { value in
                if drag == nil { drag = start(at: value.startLocation, in: nodes) }
                switch drag {
                case .wire(let from, _):
                    drag = .wire(from: from, to: value.location)
                case .node(let id, let origin):
                    guard let index = graph.nodes.firstIndex(where: { $0.id == id }) else { return }
                    let moved = CGPoint(x: origin.x + value.translation.width, y: origin.y + value.translation.height)
                    graph.nodes[index].position = NodeConnectorCanvasLogic.clamped(moved, nodeSize: footprint, in: size)
                default:
                    break
                }
            }
            .onEnded { value in
                if case .wire(let from, _) = drag,
                   let to = NodeConnectorCanvasLogic.node(withPort: .input, at: value.location, in: nodes, nodeSize: nodeSize, radius: portReach),
                   graph.canConnect(from, to: to) {
                    dropped = NodeConnectorCanvasConnection(from: from, to: to)
                    graph.connect(from, to: to)
                }
                drag = nil
            }
    }

    private func start(at point: CGPoint, in nodes: [NodeConnectorCanvasNode]) -> NodeConnectorCanvasDrag {
        if let id = NodeConnectorCanvasLogic.node(withPort: .output, at: point, in: nodes, nodeSize: nodeSize, radius: portReach) {
            selection = nil
            return .wire(from: id, to: point)
        }
        if let id = NodeConnectorCanvasLogic.node(at: point, in: nodes, nodeSize: nodeSize), let node = nodes.first(where: { $0.id == id }) {
            return .node(id, from: node.position)
        }
        return .ignored
    }

    private func target(in nodes: [NodeConnectorCanvasNode]) -> String? {
        guard case .wire(let from, let point) = drag,
              let id = NodeConnectorCanvasLogic.node(withPort: .input, at: point, in: nodes, nodeSize: nodeSize, radius: portReach),
              graph.canConnect(from, to: id) else { return nil }
        return id
    }

    private func ends(of connection: NodeConnectorCanvasConnection, in nodes: [NodeConnectorCanvasNode]) -> (start: CGPoint, end: CGPoint)? {
        guard let from = nodes.first(where: { $0.id == connection.from }),
              let to = nodes.first(where: { $0.id == connection.to }) else { return nil }
        return (NodeConnectorCanvasLogic.point(of: .output, of: from, nodeSize: nodeSize), NodeConnectorCanvasLogic.point(of: .input, of: to, nodeSize: nodeSize))
    }

    private func isConnected(_ first: String, _ second: String) -> Bool {
        graph.connections.contains(NodeConnectorCanvasConnection(from: first, to: second))
            || graph.connections.contains(NodeConnectorCanvasConnection(from: second, to: first))
    }

    private func connectionsText(of node: NodeConnectorCanvasNode) -> Text {
        let inputs = graph.inputs(of: node.id).map { String(localized: $0.title) }
        let outputs = graph.outputs(of: node.id).map { String(localized: $0.title) }
        switch (inputs.isEmpty, outputs.isEmpty) {
        case (true, true): return Text("Not connected")
        case (true, false): return Text("Sends to \(outputs.formatted(.list(type: .and)))")
        case (false, true): return Text("Receives from \(inputs.formatted(.list(type: .and)))")
        case (false, false): return Text("Receives from \(inputs.formatted(.list(type: .and))), sends to \(outputs.formatted(.list(type: .and)))")
        }
    }
}

private enum NodeConnectorCanvasDrag {
    case node(String, from: CGPoint)
    case wire(from: String, to: CGPoint)
    case ignored

    var movedNode: String? {
        if case .node(let id, _) = self { id } else { nil }
    }
}

private struct NodeConnectorCanvasWireView: View {
    var start: CGPoint
    var end: CGPoint
    var isSelected: Bool
    var onTap: () -> Void

    private let hitWidth: CGFloat = 44

    @State private var drawn: CGFloat

    init(start: CGPoint, end: CGPoint, isSelected: Bool, drawsIn: Bool, onTap: @escaping () -> Void) {
        self.start = start
        self.end = end
        self.isSelected = isSelected
        self.onTap = onTap
        _drawn = State(initialValue: drawsIn ? 0 : 1)
    }

    var body: some View {
        let wire = NodeConnectorCanvasWire(start: start, end: end)

        wire.trim(from: 0, to: drawn)
            .stroke(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary), style: StrokeStyle(lineWidth: isSelected ? 4 : 2.5, lineCap: .round))
            .contentShape(wire.stroke(style: StrokeStyle(lineWidth: hitWidth, lineCap: .round)))
            .onTapGesture(perform: onTap)
            .accessibilityHidden(true)
            .onAppear {
                guard drawn < 1 else { return }
                withAnimation(.easeOut(duration: 0.6)) { drawn = 1 }
            }
    }
}

// MARK: - Demo

struct NodeConnectorCanvasDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var graph = NodeConnectorCanvasGraph(
        nodes: [
            NodeConnectorCanvasNode(id: "trigger", title: "Trigger", systemImage: "bolt.fill", position: CGPoint(x: 100, y: 130)),
            NodeConnectorCanvasNode(id: "filter", title: "Filter", systemImage: "line.3.horizontal.decrease", position: CGPoint(x: 262, y: 240)),
            NodeConnectorCanvasNode(id: "transform", title: "Transform", systemImage: "arrow.triangle.2.circlepath", position: CGPoint(x: 108, y: 380)),
            NodeConnectorCanvasNode(id: "notify", title: "Notify", systemImage: "bell.fill", position: CGPoint(x: 262, y: 500)),
        ],
        connections: [
            NodeConnectorCanvasConnection(from: "trigger", to: "filter"),
            NodeConnectorCanvasConnection(from: "filter", to: "transform"),
        ]
    )
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("New order alert")
                    .font(.title2.bold())
                Text("Drag from a dot to connect two steps. Tap a wire to remove it.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            NodeConnectorCanvas(graph: $graph)
                .clipShape(.rect(cornerRadius: 24))
                .overlay {
                    RoundedRectangle(cornerRadius: 24)
                        .strokeBorder(.separator)
                }
        }
        .padding(16)
        .tint(.indigo)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(step == 0 ? 0.8 : 1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                play(step % 4)
                step += 1
            }
        }
    }

    private func play(_ step: Int) {
        let notifyWire = NodeConnectorCanvasConnection(from: "transform", to: "notify")
        withAnimation(.spring(duration: 0.9, bounce: 0.25)) {
            switch step {
            case 0: graph.nodes[1].position = CGPoint(x: 250, y: 160)
            case 1: graph.connections.insert(notifyWire)
            case 2: graph.nodes[1].position = CGPoint(x: 262, y: 240)
            default: graph.connections.remove(notifyWire)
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
    NodeConnectorCanvasDemo()
}
