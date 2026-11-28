// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Foundation
import simd
import Testing
@testable import Showcase

struct IconCloudSphereTests {
    private let tolerance = 0.000_001
    private let front = SIMD3<Double>(0, 0, 1)

    // MARK: - Fibonacci points

    @Test(arguments: [(0, 0), (-3, 0), (1, 1), (30, 30)])
    func theLatticeHasOnePointPerItem(count: Int, expected: Int) {
        #expect(IconCloudSphereLogic.points(count: count).count == expected)
    }

    @Test func everyPointLiesOnTheUnitSphere() {
        let points = IconCloudSphereLogic.points(count: 40)

        #expect(points.allSatisfy { abs(simd_length($0) - 1) < tolerance })
    }

    @Test func thePointsAreSpreadEvenly() {
        let points = IconCloudSphereLogic.points(count: 30)
        let centroid = points.reduce(SIMD3<Double>(), +) / Double(points.count)

        #expect(simd_length(centroid) < 0.05)
    }

    @Test func noTwoPointsCrowdTogether() {
        let points = IconCloudSphereLogic.points(count: 30)
        var closest = Double.infinity
        for first in points.indices {
            for second in points.indices where second > first {
                closest = min(closest, simd_distance(points[first], points[second]))
            }
        }

        #expect(closest > 0.4)
    }

    // MARK: - Rotation

    @Test func draggingRightMovesTheFrontToTheRight() {
        let rotation = IconCloudSphereLogic.dragRotation(by: CGSize(width: 40, height: 0), radius: 130)

        let moved = rotation.act(front)

        #expect(moved.x > 0)
        #expect(abs(moved.y) < tolerance)
    }

    @Test func draggingDownMovesTheFrontDown() {
        let rotation = IconCloudSphereLogic.dragRotation(by: CGSize(width: 0, height: 40), radius: 130)

        let moved = rotation.act(front)

        #expect(moved.y < 0)
        #expect(abs(moved.x) < tolerance)
    }

    @Test func noDragTurnsNothing() {
        let rotation = IconCloudSphereLogic.dragRotation(by: .zero, radius: 130)

        #expect(simd_distance(rotation.act(front), front) < tolerance)
    }

    @Test(arguments: [CGFloat(200), 300, 500])
    func aSmallDragMovesTheSymbolInTheMiddleWithTheFinger(side: CGFloat) throws {
        let size = CGSize(width: side, height: side)
        let radius = IconCloudSphereLogic.radius(in: size, symbolSize: 40)
        let rotation = IconCloudSphereLogic.dragRotation(by: CGSize(width: 2, height: -1.5), radius: radius)

        let moved = try #require(
            IconCloudSphereLogic.placements(of: [front], turnedBy: rotation, in: size, symbolSize: 40).first
        )

        #expect(abs(moved.center.x - (side / 2 + 2)) < 0.01)
        #expect(abs(moved.center.y - (side / 2 - 1.5)) < 0.01)
    }

    @Test func aSphereWithNoRoomDoesNotTurn() {
        let rotation = IconCloudSphereLogic.dragRotation(by: CGSize(width: 30, height: 10), radius: 0)

        #expect(simd_distance(rotation.act(front), front) < tolerance)
        #expect(IconCloudSphereLogic.coastAngle(forVelocity: CGSize(width: 900, height: 0), radius: 0) == 0)
    }

    @Test(arguments: [
        SIMD3<Double>(1, 0, 0), SIMD3<Double>(0.3, -0.8, 0.52), SIMD3<Double>(0, 0, -1), SIMD3<Double>(0, 0, 1),
    ])
    func centeringBringsAPointToTheFront(point: SIMD3<Double>) {
        let rotation = IconCloudSphereLogic.centering(simd_normalize(point))

        #expect(simd_distance(rotation.act(simd_normalize(point)), front) < tolerance)
    }

    // MARK: - Projection

    @Test func theFrontPointIsInTheMiddleAtFullSize() {
        let projection = IconCloudSphereLogic.project(front)

        #expect(abs(projection.offset.x) < tolerance)
        #expect(abs(projection.offset.y) < tolerance)
        #expect(abs(projection.scale - 1) < tolerance)
    }

    @Test func theBackPointIsHalfTheSize() {
        let projection = IconCloudSphereLogic.project(SIMD3<Double>(0, 0, -1))

        #expect(abs(projection.scale - 0.5) < tolerance)
    }

    @Test func aPointAboveTheMiddleIsDrawnHigherOnTheScreen() {
        let projection = IconCloudSphereLogic.project(SIMD3<Double>(0, 1, 0))

        #expect(projection.offset.y < 0)
    }

    @Test func everyPointFitsInsideTheUnitDisc() {
        let offsets = IconCloudSphereLogic.points(count: 200).map { IconCloudSphereLogic.project($0).offset }

        #expect(offsets.allSatisfy { hypot($0.x, $0.y) <= 1 + tolerance })
    }

    // MARK: - Placements and depth order

    @Test func placementsAreOrderedFromBackToFront() {
        let placements = IconCloudSphereLogic.placements(
            of: IconCloudSphereLogic.points(count: 30),
            turnedBy: simd_quatd(angle: 0.7, axis: simd_normalize(SIMD3<Double>(1, 2, 0))),
            in: CGSize(width: 300, height: 300),
            symbolSize: 40
        )

        #expect(placements.count == 30)
        #expect(zip(placements, placements.dropFirst()).allSatisfy { $0.depth <= $1.depth })
        #expect(Set(placements.map(\.index)).count == 30)
    }

    @Test func symbolsInFrontAreBrighterThanSymbolsBehind() throws {
        let back = try #require(frontAndBack.first)
        let near = try #require(frontAndBack.last)

        #expect(near.opacity > back.opacity)
        #expect(near.center == CGPoint(x: 150, y: 150))
    }

    // MARK: - Hit testing

    private var frontAndBack: [IconCloudSpherePlacement] {
        IconCloudSphereLogic.placements(
            of: [front, SIMD3<Double>(0, 0, -1)],
            turnedBy: simd_quatd(ix: 0, iy: 0, iz: 0, r: 1),
            in: CGSize(width: 300, height: 300),
            symbolSize: 40
        )
    }

    @Test func aTapOnTheMiddlePicksTheSymbolInFront() throws {
        let hit = try #require(IconCloudSphereLogic.hit(at: CGPoint(x: 160, y: 145), in: frontAndBack, symbolSize: 40))

        #expect(hit == 0)
    }

    @Test func aTapWhereTwoFrontSymbolsOverlapPicksTheNearerOne() throws {
        let placements = IconCloudSphereLogic.placements(
            of: [SIMD3<Double>(sin(0.1), 0, cos(0.1)), front],
            turnedBy: simd_quatd(ix: 0, iy: 0, iz: 0, r: 1),
            in: CGSize(width: 300, height: 300),
            symbolSize: 40
        )
        let midpoint = CGPoint(
            x: (placements[0].center.x + placements[1].center.x) / 2,
            y: (placements[0].center.y + placements[1].center.y) / 2
        )

        let hit = try #require(IconCloudSphereLogic.hit(at: midpoint, in: placements, symbolSize: 40))

        #expect(hit == 1)
    }

    @Test func aTapAwayFromEverySymbolPicksNothing() {
        #expect(IconCloudSphereLogic.hit(at: CGPoint(x: 20, y: 20), in: frontAndBack, symbolSize: 40) == nil)
    }

    @Test func aSymbolBehindCannotBeTapped() {
        let onlyBack = Array(frontAndBack.prefix(1))

        #expect(IconCloudSphereLogic.hit(at: CGPoint(x: 150, y: 150), in: onlyBack, symbolSize: 40) == nil)
    }

    @Test func aSmallSymbolStillAnswersAcrossFortyFourPoints() {
        let small = IconCloudSphereLogic.placements(
            of: [front],
            turnedBy: simd_quatd(ix: 0, iy: 0, iz: 0, r: 1),
            in: CGSize(width: 300, height: 300),
            symbolSize: 20
        )

        #expect(IconCloudSphereLogic.hit(at: CGPoint(x: 171, y: 150), in: small, symbolSize: 20) == 0)
    }

    // MARK: - Motion

    @Test func aTurnReachesItsWholeAngle() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let motion = IconCloudSphereMotion(start: start, axis: SIMD3<Double>(0, 1, 0), angle: .pi / 2)

        let moved = motion.rotation(at: start.addingTimeInterval(10)).act(front)

        #expect(simd_distance(moved, SIMD3<Double>(1, 0, 0)) < 0.001)
    }

    @Test func aTurnStartsWithoutAJump() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let motion = IconCloudSphereMotion(start: start, axis: SIMD3<Double>(0, 1, 0), angle: 2)

        let moved = motion.rotation(at: start.addingTimeInterval(-5)).act(front)

        #expect(simd_distance(moved, front) < tolerance)
    }

    @Test func aStillMotionIgnoresTheClock() {
        let motion = IconCloudSphereMotion(start: .distantPast)

        #expect(motion.isStill)
        #expect(simd_distance(motion.rotation(at: .now).act(front), front) < tolerance)
    }

    @Test func restartingKeepsTheCurrentOrientation() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let now = start.addingTimeInterval(0.4)
        let motion = IconCloudSphereMotion(start: start, axis: SIMD3<Double>(1, 0, 0), angle: 1.5, idleSpeed: 0.3)

        let restarted = motion.restarted(at: now, idleSpeed: 0)

        #expect(restarted.isStill)
        #expect(simd_distance(restarted.rotation(at: now).act(front), motion.rotation(at: now).act(front)) < tolerance)
    }

    @Test func aFlickCoastsFurtherTheFasterItIs() {
        let slow = IconCloudSphereLogic.coastAngle(forVelocity: CGSize(width: 200, height: 0), radius: 130)
        let fast = IconCloudSphereLogic.coastAngle(forVelocity: CGSize(width: 2_000, height: 0), radius: 130)
        let wild = IconCloudSphereLogic.coastAngle(forVelocity: CGSize(width: 90_000, height: 0), radius: 130)

        #expect(slow > 0)
        #expect(fast > slow)
        #expect(wild <= 2 * .pi)
    }
}
