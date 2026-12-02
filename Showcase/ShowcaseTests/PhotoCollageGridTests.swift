// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct PhotoCollageGridTests {
    private let size = CGSize(width: 300, height: 200)
    private let spacing: CGFloat = 4
    private let tolerance: CGFloat = 0.0001

    private func isClose(_ first: CGRect, _ second: CGRect) -> Bool {
        abs(first.minX - second.minX) < tolerance && abs(first.minY - second.minY) < tolerance
            && abs(first.width - second.width) < tolerance && abs(first.height - second.height) < tolerance
    }

    @Test func oneTileFillsTheCollage() {
        let frames = PhotoCollageGridLogic.frames(count: 1, in: size, spacing: spacing)

        #expect(frames == [CGRect(origin: .zero, size: size)])
    }

    @Test func twoTilesSplitItSideBySide() throws {
        let frames = PhotoCollageGridLogic.frames(count: 2, in: size, spacing: spacing)

        #expect(frames.count == 2)
        #expect(isClose(try #require(frames.first), CGRect(x: 0, y: 0, width: 148, height: 200)))
        #expect(isClose(try #require(frames.last), CGRect(x: 152, y: 0, width: 148, height: 200)))
    }

    @Test func threeTilesAreOneLargeAndTwoStacked() {
        let frames = PhotoCollageGridLogic.frames(count: 3, in: size, spacing: spacing)
        let expected = [
            CGRect(x: 0, y: 0, width: 148, height: 200),
            CGRect(x: 152, y: 0, width: 148, height: 98),
            CGRect(x: 152, y: 102, width: 148, height: 98),
        ]

        #expect(frames.count == 3)
        #expect(zip(frames, expected).allSatisfy(isClose))
    }

    @Test func fourTilesAreATwoByTwoGrid() {
        let frames = PhotoCollageGridLogic.frames(count: 4, in: size, spacing: spacing)
        let expected = [
            CGRect(x: 0, y: 0, width: 148, height: 98),
            CGRect(x: 152, y: 0, width: 148, height: 98),
            CGRect(x: 0, y: 102, width: 148, height: 98),
            CGRect(x: 152, y: 102, width: 148, height: 98),
        ]

        #expect(frames.count == 4)
        #expect(zip(frames, expected).allSatisfy(isClose))
    }

    @Test func fiveTilesAreOneLargeBesideATwoByTwoGrid() throws {
        let frames = PhotoCollageGridLogic.frames(count: 5, in: size, spacing: spacing)

        #expect(frames.count == 5)
        #expect(isClose(try #require(frames.first), CGRect(x: 0, y: 0, width: 148, height: 200)))
        #expect(frames.dropFirst().allSatisfy { abs($0.width - 72) < tolerance && abs($0.height - 98) < tolerance })
    }

    @Test(arguments: 1...12)
    func tilesLeaveNoGapsAndNoOverlaps(count: Int) {
        let frames = PhotoCollageGridLogic.frames(count: count, in: size, spacing: spacing)
        let grown = frames.map { $0.insetBy(dx: -spacing / 2, dy: -spacing / 2) }
        let area = grown.reduce(CGFloat(0)) { $0 + $1.width * $1.height }
        let overlaps = grown.indices.flatMap { first in
            grown.indices.filter { $0 > first }.map { grown[first].intersection(grown[$0]) }
        }

        #expect(frames.count == count)
        #expect(abs(area - (size.width + spacing) * (size.height + spacing)) < 0.01)
        #expect(overlaps.allSatisfy { $0.isNull || $0.width * $0.height < 0.01 })
        #expect(frames.allSatisfy { CGRect(origin: .zero, size: size).insetBy(dx: -tolerance, dy: -tolerance).contains($0) })
    }

    @Test func noTilesGiveNoFrames() {
        #expect(PhotoCollageGridLogic.frames(count: 0, in: size, spacing: spacing).isEmpty)
    }

    @Test func aCollageSmallerThanItsSpacingGivesNoNegativeTiles() {
        let frames = PhotoCollageGridLogic.frames(count: 7, in: CGSize(width: 3, height: 2), spacing: spacing)

        #expect(frames.count == 7)
        #expect(frames.allSatisfy { $0.width >= 0 && $0.height >= 0 })
    }

    @Test(arguments: [(7, 5, 5, 2), (3, 5, 3, 0), (5, 5, 5, 0), (4, 0, 1, 3), (0, 5, 0, 0)])
    func extraTilesAreHiddenAndCounted(total: Int, maximum: Int, visible: Int, hidden: Int) {
        #expect(PhotoCollageGridLogic.visibleCount(total: total, maximum: maximum) == visible)
        #expect(PhotoCollageGridLogic.hiddenCount(total: total, maximum: maximum) == hidden)
    }
}
