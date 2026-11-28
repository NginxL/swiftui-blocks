// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct ShatterTransitionTests {
    private let size = CGSize(width: 320, height: 200)

    private func shards(count: Int = 48, seed: UInt64 = 7) -> [ShatterTransitionShard] {
        ShatterTransitionLogic.shards(count: count, in: size, origin: CGPoint(x: 160, y: 100), seed: seed)
    }

    @Test func theShardsTileTheRectangleWithoutGaps() {
        let shards = shards()
        let total = shards.map(\.area).reduce(0, +)

        #expect(abs(total - size.width * size.height) < 0.001)
        #expect(shards.allSatisfy { $0.area > 0 })
        #expect(shards.allSatisfy { shard in
            shard.vertices.allSatisfy { (0...size.width).contains($0.x) && (0...size.height).contains($0.y) }
        })
    }

    @Test func theCountAsksForAboutThatManyShards() {
        #expect(shards(count: 48).count == 48)
        #expect(shards(count: 1).count == 2)
    }

    @Test func anEmptyRectangleHasNoShards() {
        let shards = ShatterTransitionLogic.shards(count: 48, in: .zero, origin: .zero, seed: 7)

        #expect(shards.isEmpty)
    }

    @Test func theSameSeedGivesTheSameShards() {
        #expect(shards(seed: 3) == shards(seed: 3))
        #expect(shards(seed: 3) != shards(seed: 4))
    }

    @Test func noShardHasMovedAtTheStart() {
        let shards = shards()

        #expect(shards.allSatisfy { $0.offset(progress: 0, force: 240, gravity: 480) == .zero })
        #expect(shards.allSatisfy { $0.rotation(progress: 0) == 0 })
        #expect(shards.allSatisfy { $0.opacity(progress: 0) == 1 })
    }

    @Test func theOffsetGrowsWithTheProgress() throws {
        let shard = try #require(shards().last)
        let distances = stride(from: 0.0, through: 1.0, by: 0.1).map { progress in
            let offset = shard.offset(progress: progress, force: 240, gravity: 0)
            return hypot(offset.width, offset.height)
        }

        #expect(distances == distances.sorted())
        #expect(try #require(distances.last) > 100)
    }

    @Test func everyShardIsGoneAtTheEnd() {
        #expect(shards().allSatisfy { $0.opacity(progress: 1) == 0 })
    }

    @Test func gravityPullsEveryShardDownByItsAmount() {
        let shards = shards()

        #expect(shards.allSatisfy { shard in
            let falling = shard.offset(progress: 1, force: 240, gravity: 480)
            let floating = shard.offset(progress: 1, force: 240, gravity: 0)
            return abs(falling.height - floating.height - 480) < 0.001
        })
    }

    @Test(arguments: [(-0.3, 0.0), (1.4, 1.0)])
    func aSpringThatOvershootsStaysInRange(progress: Double, limit: Double) throws {
        let shard = try #require(shards().first)

        #expect(shard.offset(progress: progress, force: 240, gravity: 480) == shard.offset(progress: limit, force: 240, gravity: 480))
    }
}
