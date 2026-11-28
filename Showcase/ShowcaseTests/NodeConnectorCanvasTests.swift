// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct NodeConnectorCanvasTests {
    private let size = CGSize(width: 120, height: 40)

    private func graph(_ links: [(String, String)] = []) -> NodeConnectorCanvasGraph {
        NodeConnectorCanvasGraph(
            nodes: [
                NodeConnectorCanvasNode(id: "a", title: "A", systemImage: "a.circle", position: CGPoint(x: 100, y: 100)),
                NodeConnectorCanvasNode(id: "b", title: "B", systemImage: "b.circle", position: CGPoint(x: 300, y: 100)),
                NodeConnectorCanvasNode(id: "c", title: "C", systemImage: "c.circle", position: CGPoint(x: 300, y: 300)),
            ],
            connections: Set(links.map { NodeConnectorCanvasConnection(from: $0.0, to: $0.1) })
        )
    }

    // MARK: - Connections

    @Test func aNodeCannotConnectToItself() {
        #expect(!graph().canConnect("a", to: "a"))
    }

    @Test func aDuplicateConnectionIsRefused() {
        #expect(!graph([("a", "b")]).canConnect("a", to: "b"))
    }

    @Test func aConnectionThatClosesACycleIsRefused() {
        let chain = graph([("a", "b"), ("b", "c")])

        #expect(!chain.canConnect("c", to: "a"))
        #expect(!chain.canConnect("b", to: "a"))
    }

    @Test func twoPathsToTheSameNodeAreNotACycle() {
        #expect(graph([("a", "b"), ("b", "c")]).canConnect("a", to: "c"))
    }

    @Test func aConnectionToAnUnknownNodeIsRefused() {
        #expect(!graph().canConnect("a", to: "z"))
        #expect(!graph().canConnect("z", to: "a"))
    }

    @Test func connectAddsOnlyAnAllowedConnection() {
        var model = graph([("a", "b")])

        let added = model.connect("b", to: "c")
        let refused = model.connect("c", to: "a")

        #expect(added)
        #expect(!refused)
        #expect(model.connections == [NodeConnectorCanvasConnection(from: "a", to: "b"), NodeConnectorCanvasConnection(from: "b", to: "c")])
    }

    @Test func theNeighboursOfANodeFollowTheOrderOfTheNodes() {
        let model = graph([("a", "c"), ("a", "b"), ("b", "c")])

        #expect(model.outputs(of: "a").map(\.id) == ["b", "c"])
        #expect(model.inputs(of: "c").map(\.id) == ["a", "b"])
        #expect(model.inputs(of: "a").isEmpty)
    }

    // MARK: - Wires

    @Test func aWireLeavesAndEntersItsPortsHorizontally() {
        let (first, second) = NodeConnectorCanvasLogic.controlPoints(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 120, y: 80))

        #expect(first == CGPoint(x: 60, y: 0))
        #expect(second == CGPoint(x: 60, y: 80))
    }

    @Test func aShortWireStillBendsByTheMinimum() {
        let (first, second) = NodeConnectorCanvasLogic.controlPoints(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 10, y: 50), minimumBend: 40)

        #expect(first.x == 40)
        #expect(second.x == -30)
    }

    @Test func aLongOrBackwardWireBendsByTheMaximumOutwardFromItsPorts() {
        let (first, second) = NodeConnectorCanvasLogic.controlPoints(from: CGPoint(x: 300, y: 0), to: CGPoint(x: 20, y: 100), maximumBend: 90)

        #expect(first == CGPoint(x: 390, y: 0))
        #expect(second == CGPoint(x: -70, y: 100))
    }

    @Test func theMiddleOfAWireIsHalfwayAlongTheCurve() {
        let middle = NodeConnectorCanvasLogic.midpoint(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 120, y: 80))

        #expect(middle == CGPoint(x: 60, y: 40))
    }

    // MARK: - Hit testing

    @Test func portsSitInTheMiddleOfTheSidesOfANode() {
        let node = graph().nodes[0]

        #expect(NodeConnectorCanvasLogic.point(of: .input, of: node, nodeSize: size) == CGPoint(x: 40, y: 100))
        #expect(NodeConnectorCanvasLogic.point(of: .output, of: node, nodeSize: size) == CGPoint(x: 160, y: 100))
    }

    @Test func aTouchNearAPortFindsItsNode() {
        let nodes = graph().nodes

        #expect(NodeConnectorCanvasLogic.node(withPort: .output, at: CGPoint(x: 175, y: 110), in: nodes, nodeSize: size, radius: 22) == "a")
        #expect(NodeConnectorCanvasLogic.node(withPort: .input, at: CGPoint(x: 232, y: 296), in: nodes, nodeSize: size, radius: 22) == "c")
    }

    @Test func aTouchAwayFromEveryPortFindsNothing() {
        let nodes = graph().nodes

        #expect(NodeConnectorCanvasLogic.node(withPort: .output, at: CGPoint(x: 100, y: 100), in: nodes, nodeSize: size, radius: 22) == nil)
        #expect(NodeConnectorCanvasLogic.node(withPort: .input, at: CGPoint(x: 160, y: 100), in: nodes, nodeSize: size, radius: 22) == nil)
    }

    @Test func aTouchBetweenTwoPortsTakesTheNearest() {
        let nodes = [
            NodeConnectorCanvasNode(id: "top", title: "Top", systemImage: "circle", position: CGPoint(x: 100, y: 100)),
            NodeConnectorCanvasNode(id: "bottom", title: "Bottom", systemImage: "circle", position: CGPoint(x: 100, y: 130)),
        ]

        #expect(NodeConnectorCanvasLogic.node(withPort: .input, at: CGPoint(x: 40, y: 120), in: nodes, nodeSize: size, radius: 22) == "bottom")
    }

    @Test func aTouchOnOverlappingNodesTakesTheOneDrawnOnTop() {
        let nodes = [
            NodeConnectorCanvasNode(id: "under", title: "Under", systemImage: "circle", position: CGPoint(x: 100, y: 100)),
            NodeConnectorCanvasNode(id: "over", title: "Over", systemImage: "circle", position: CGPoint(x: 130, y: 110)),
        ]

        #expect(NodeConnectorCanvasLogic.node(at: CGPoint(x: 110, y: 105), in: nodes, nodeSize: size) == "over")
        #expect(NodeConnectorCanvasLogic.node(at: CGPoint(x: 50, y: 85), in: nodes, nodeSize: size) == "under")
        #expect(NodeConnectorCanvasLogic.node(at: CGPoint(x: 400, y: 400), in: nodes, nodeSize: size) == nil)
    }

    @Test func aNodeStaysInsideTheCanvas() {
        let canvas = CGSize(width: 300, height: 200)

        #expect(NodeConnectorCanvasLogic.clamped(CGPoint(x: -50, y: 500), nodeSize: size, in: canvas) == CGPoint(x: 60, y: 180))
        #expect(NodeConnectorCanvasLogic.clamped(CGPoint(x: 150, y: 90), nodeSize: size, in: canvas) == CGPoint(x: 150, y: 90))
        #expect(NodeConnectorCanvasLogic.clamped(CGPoint(x: 150, y: 90), nodeSize: size, in: .zero) == CGPoint(x: 150, y: 90))
    }
}
