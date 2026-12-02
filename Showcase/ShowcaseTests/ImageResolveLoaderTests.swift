// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct ImageResolveLoaderTests {
    private let sweep = stride(from: -0.2, through: 1.2, by: 0.01).map { $0 }

    @Test func theBlocksNeverGrowAsTheProgressRises() {
        let sizes = sweep.map { ImageResolveLoaderLogic.blockSize(for: $0, coarsest: 32) }

        #expect(zip(sizes, sizes.dropFirst()).allSatisfy { $0 >= $1 })
    }

    @Test func theBlurNeverGrowsAsTheProgressRises() {
        let radii = sweep.map { ImageResolveLoaderLogic.blurRadius(for: $0, coarsest: 32) }

        #expect(zip(radii, radii.dropFirst()).allSatisfy { $0 >= $1 })
    }

    @Test func theBlurLiftsWhileLoading() {
        let start = ImageResolveLoaderLogic.blurRadius(for: 0, coarsest: 32)
        let halfway = ImageResolveLoaderLogic.blurRadius(for: 0.5, coarsest: 32)

        #expect(start > halfway)
        #expect(halfway > 0)
    }

    @Test func theBlocksHalveAtEachStage() {
        #expect(ImageResolveLoaderLogic.blockSize(for: 0, coarsest: 32) == CGFloat(32))
        #expect(ImageResolveLoaderLogic.blockSize(for: 0.3, coarsest: 32) == CGFloat(16))
        #expect(ImageResolveLoaderLogic.blockSize(for: 0.6, coarsest: 32) == CGFloat(8))
        #expect(ImageResolveLoaderLogic.blockSize(for: 0.99, coarsest: 32) == CGFloat(4))
    }

    @Test func theBlocksAndTheBlurAreZeroOnceResolved() {
        #expect(ImageResolveLoaderLogic.blockSize(for: 1, coarsest: 32) == 0)
        #expect(ImageResolveLoaderLogic.blurRadius(for: 1, coarsest: 32) == 0)
        #expect(ImageResolveLoaderLogic.blockSize(for: 1.5, coarsest: 32) == 0)
    }

    @Test func theStageStepsAtEachQuarterAndEndsResolved() {
        #expect(ImageResolveLoaderLogic.stage(for: 0) == 0)
        #expect(ImageResolveLoaderLogic.stage(for: 0.249) == 0)
        #expect(ImageResolveLoaderLogic.stage(for: 0.25) == 1)
        #expect(ImageResolveLoaderLogic.stage(for: 0.5) == 2)
        #expect(ImageResolveLoaderLogic.stage(for: 0.75) == 3)
        #expect(ImageResolveLoaderLogic.stage(for: 0.999) == 3)
        #expect(ImageResolveLoaderLogic.stage(for: 1) == ImageResolveLoaderLogic.stageCount)
        #expect(ImageResolveLoaderLogic.isResolved(1))
        #expect(!ImageResolveLoaderLogic.isResolved(0.999))
    }

    @Test func theMosaicIsDrawnAtAWholeNumberOfBlocks() {
        let grid = ImageResolveLoaderLogic.gridSize(for: CGSize(width: 354, height: 340), block: 32)

        #expect(grid == CGSize(width: 352, height: 352))
    }

    @Test func aViewSmallerThanABlockStillGetsOneBlock() {
        let grid = ImageResolveLoaderLogic.gridSize(for: CGSize(width: 10, height: 5), block: 32)

        #expect(grid == CGSize(width: 32, height: 32))
    }

    @Test func aProgressOutsideTheRangeOrNotANumberIsClamped() {
        #expect(ImageResolveLoaderLogic.clamped(-1) == 0)
        #expect(ImageResolveLoaderLogic.clamped(3) == 1)
        #expect(ImageResolveLoaderLogic.clamped(.nan) == 0)
        #expect(ImageResolveLoaderLogic.stage(for: -1) == 0)
        #expect(ImageResolveLoaderLogic.blockSize(for: .nan, coarsest: 32) == CGFloat(32))
    }
}
