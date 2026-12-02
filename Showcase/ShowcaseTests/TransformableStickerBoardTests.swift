// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct TransformableStickerBoardTests {
    private typealias Item = TransformableStickerBoardItem<String>
    private let tolerance: CGFloat = 0.0001

    private func board(_ names: [String]) -> [Item] {
        names.enumerated().map { index, name in
            Item(value: name, position: CGPoint(x: 10, y: 10), order: index)
        }
    }

    private func frontToBack(_ items: [Item]) -> [String] {
        items.sorted { $0.order > $1.order }.map(\.value)
    }

    // MARK: - Handle

    @Test func handleDraggedTwiceAsFarFromTheCenterDoublesTheScale() {
        let result = TransformableStickerBoardLogic.handleTransform(
            center: CGPoint(x: 100, y: 100),
            start: CGPoint(x: 150, y: 100),
            location: CGPoint(x: 200, y: 100)
        )

        #expect(abs(result.scale - 2) < tolerance)
        #expect(abs(result.rotation.degrees) < tolerance)
    }

    @Test func handleSwungAQuarterTurnRotatesClockwiseOnScreen() {
        let result = TransformableStickerBoardLogic.handleTransform(
            center: .zero,
            start: CGPoint(x: 100, y: 0),
            location: CGPoint(x: 0, y: 50)
        )

        #expect(abs(result.scale - 0.5) < tolerance)
        #expect(abs(result.rotation.degrees - 90) < tolerance)
    }

    @Test func handleCrossingTheLeftOfTheCenterTurnsTheShortWay() {
        let result = TransformableStickerBoardLogic.handleTransform(
            center: .zero,
            start: CGPoint(x: -100, y: -10),
            location: CGPoint(x: -100, y: 10)
        )

        #expect(result.rotation.degrees < 0)
        #expect(result.rotation.degrees > -20)
    }

    @Test func handleGrabbedAtTheCenterChangesNothing() {
        let result = TransformableStickerBoardLogic.handleTransform(
            center: CGPoint(x: 50, y: 50),
            start: CGPoint(x: 50, y: 50.5),
            location: CGPoint(x: 300, y: 300)
        )

        #expect(result.scale == 1)
        #expect(result.rotation == .zero)
    }

    // MARK: - Clamping

    @Test(arguments: [(0.1, 0.5), (0.5, 0.5), (1.7, 1.7), (3, 3), (12, 3)] as [(CGFloat, CGFloat)])
    func scaleStaysInsideItsRange(scale: CGFloat, expected: CGFloat) {
        #expect(TransformableStickerBoardLogic.clampedScale(scale, to: 0.5...3) == expected)
    }

    @Test func positionStaysInsideTheBoard() {
        let size = CGSize(width: 300, height: 500)

        #expect(TransformableStickerBoardLogic.clampedPosition(CGPoint(x: -40, y: 900), in: size) == CGPoint(x: 0, y: 500))
        #expect(TransformableStickerBoardLogic.clampedPosition(CGPoint(x: 120, y: 80), in: size) == CGPoint(x: 120, y: 80))
    }

    @Test func gestureMovesInsideTheBoardMultipliesTheScaleAndAddsTheTurn() {
        let item = Item(value: "a", position: CGPoint(x: 250, y: 100), scale: 2, rotation: .degrees(30))

        let result = TransformableStickerBoardLogic.applying(
            translation: CGSize(width: 100, height: 40),
            scale: 2,
            rotation: .degrees(15),
            to: item,
            in: CGSize(width: 300, height: 500),
            scaleRange: 0.5...3
        )

        #expect(result.position == CGPoint(x: 300, y: 140))
        #expect(result.scale == 3)
        #expect(abs(result.rotation.degrees - 45) < tolerance)
    }

    @Test func rotationIsReadAsAWholeTurnFromZeroTo359() {
        #expect(TransformableStickerBoardLogic.degrees(.degrees(-30)) == 330)
        #expect(TransformableStickerBoardLogic.degrees(.degrees(725)) == 5)
    }

    // MARK: - Order

    @Test func bringingToFrontPutsTheItemOnTopAndKeepsTheRestInOrder() throws {
        var items = board(["a", "b", "c", "d"])
        let id = try #require(items.first { $0.value == "b" }).id

        TransformableStickerBoardLogic.bringToFront(id, in: &items)

        #expect(frontToBack(items) == ["b", "d", "c", "a"])
        #expect(items.map(\.order).sorted() == [0, 1, 2, 3])
    }

    @Test func bringingTheFrontItemToFrontChangesNothing() throws {
        var items = board(["a", "b", "c"])
        let id = try #require(items.last).id

        TransformableStickerBoardLogic.bringToFront(id, in: &items)

        #expect(items.map(\.order) == [0, 1, 2])
    }

    @Test func deletingAMiddleItemClosesTheGapInTheOrder() throws {
        var items = board(["a", "b", "c", "d"])
        let id = try #require(items.first { $0.value == "b" }).id

        TransformableStickerBoardLogic.delete(id, from: &items)

        #expect(frontToBack(items) == ["d", "c", "a"])
        #expect(items.map(\.order).sorted() == [0, 1, 2])
    }

    @Test func addingPutsTheNewItemOnTopAtThePoint() throws {
        var items = board(["a", "b"])

        let id = TransformableStickerBoardLogic.add("c", at: CGPoint(x: 40, y: 60), to: &items)

        let added = try #require(items.first { $0.id == id })
        #expect(frontToBack(items) == ["c", "b", "a"])
        #expect(added.position == CGPoint(x: 40, y: 60))
    }
}
