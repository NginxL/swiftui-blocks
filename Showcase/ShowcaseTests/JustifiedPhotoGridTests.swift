// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct JustifiedPhotoGridTests {
    private static let mixedRatios: [CGFloat] = [
        1.5, 0.75, 1, 1.78, 0.66, 1.33, 0.8, 1.5, 1, 2, 0.56, 1.25, 1.5, 0.75, 1.6, 0.9, 1.33,
    ]

    private func rows(of frames: [CGRect]) -> [[CGRect]] {
        var rows: [[CGRect]] = []
        for frame in frames {
            if let last = rows.last?.last, last.minY == frame.minY {
                rows[rows.count - 1].append(frame)
            } else {
                rows.append([frame])
            }
        }
        return rows
    }

    @Test(arguments: [CGFloat(320), 375, 402, 744, 1024])
    func everyRowButTheLastSpansTheWidthExactly(width: CGFloat) throws {
        let frames = JustifiedPhotoGridLogic.frames(aspectRatios: Self.mixedRatios, width: width, targetHeight: 120, spacing: 4)
        let fullRows = rows(of: frames).dropLast()

        #expect(!fullRows.isEmpty)
        for row in fullRows {
            let first = try #require(row.first)
            let last = try #require(row.last)
            #expect(first.minX == 0)
            #expect(last.maxX == width)
            #expect(row.allSatisfy { $0.height == first.height })
        }
    }

    @Test(arguments: [CGFloat(320), 375, 402, 744, 1024])
    func fullRowsStayWithinHalfAndTwiceTheTarget(width: CGFloat) {
        let frames = JustifiedPhotoGridLogic.frames(aspectRatios: Self.mixedRatios, width: width, targetHeight: 120, spacing: 4)

        for row in rows(of: frames).dropLast() {
            #expect(row[0].height >= 60)
            #expect(row[0].height <= 240)
        }
    }

    @Test func itemsKeepTheirAspectRatio() {
        let frames = JustifiedPhotoGridLogic.frames(aspectRatios: Self.mixedRatios, width: 402, targetHeight: 120, spacing: 4)

        for (frame, ratio) in zip(frames, Self.mixedRatios).dropLast() {
            #expect(abs(frame.width / frame.height - ratio) < 0.01)
        }
    }

    @Test func theLastRowKeepsTheTargetHeightAndIsNotStretched() throws {
        let frames = JustifiedPhotoGridLogic.frames(aspectRatios: [1, 1, 1, 1], width: 402, targetHeight: 120, spacing: 4)
        let last = try #require(rows(of: frames).last)

        #expect(last.allSatisfy { $0.height == 120 })
        #expect(try #require(last.last).maxX < 402)
    }

    @Test func rowsStackWithTheSpacingBetweenThem() {
        let frames = JustifiedPhotoGridLogic.frames(aspectRatios: [2, 2, 2, 2, 1], width: 404, targetHeight: 120, spacing: 4)

        #expect(frames.map(\.minY) == [0, 0, 104, 104, 208])
    }

    @Test func aVeryWideItemGetsARowToItself() {
        let rows = JustifiedPhotoGridLogic.rows(aspectRatios: [1, 1, 1, 8, 1, 1], width: 400, targetHeight: 120, spacing: 4)

        #expect(rows.map(\.items) == [0..<3, 3..<4, 4..<6])
        #expect(rows[1].height == 50)
        #expect(rows[1].isJustified)
        #expect(!rows[2].isJustified)
    }

    @Test func aVeryWideItemJoinsARowThatIsLessThanHalfFull() throws {
        let rows = JustifiedPhotoGridLogic.rows(aspectRatios: [0.5, 8, 1], width: 400, targetHeight: 120, spacing: 4)
        let first = try #require(rows.first)

        #expect(rows.map(\.items) == [0..<2, 2..<3])
        #expect(first.height <= 120)
        #expect(first.isJustified)
    }

    @Test(arguments: [CGFloat(0.5), 1, 1.5, 1.9, 2, 3])
    func aRowBeforeAVeryWideItemIsNeverTallerThanTwiceTheTarget(firstRatio: CGFloat) {
        let rows = JustifiedPhotoGridLogic.rows(aspectRatios: [firstRatio, 8, 1], width: 400, targetHeight: 120, spacing: 4)

        #expect(rows.filter(\.isJustified).allSatisfy { $0.height <= 240 })
        #expect(rows.last?.items == 2..<3)
    }

    @Test func noItemsGiveNoRows() {
        #expect(JustifiedPhotoGridLogic.rows(aspectRatios: [], width: 400, targetHeight: 120, spacing: 4).isEmpty)
    }

    @Test(arguments: [CGFloat.infinity, .nan])
    func anUnboundedWidthGivesOneRowAtTheTargetHeight(width: CGFloat) throws {
        let rows = JustifiedPhotoGridLogic.rows(aspectRatios: [1, 2, 0.5], width: width, targetHeight: 100, spacing: 4)
        let row = try #require(rows.first)

        #expect(rows.count == 1)
        #expect(row.height == 100)
        #expect(!row.isJustified)
    }

    @Test(arguments: [CGFloat(0), -1, .nan, .infinity])
    func invalidAspectRatiosCountAsSquare(ratio: CGFloat) {
        let frames = JustifiedPhotoGridLogic.frames(aspectRatios: [ratio], width: 400, targetHeight: 100, spacing: 4)

        #expect(frames == [CGRect(x: 0, y: 0, width: 100, height: 100)])
    }

    @Test(arguments: [
        (CGFloat(0), CGFloat(4), CGFloat(120)), (400, -10, 120), (400, 1000, 120), (400, 4, 0), (400, 4, .nan), (-50, 4, 120),
    ])
    func hostileInputsGiveNoNegativeOrNaNFrames(width: CGFloat, spacing: CGFloat, targetHeight: CGFloat) {
        let frames = JustifiedPhotoGridLogic.frames(aspectRatios: Self.mixedRatios, width: width, targetHeight: targetHeight, spacing: spacing)

        #expect(frames.count == Self.mixedRatios.count)
        for frame in frames {
            #expect(frame.width >= 0 && frame.height >= 0)
            #expect(!frame.minX.isNaN && !frame.minY.isNaN && !frame.width.isNaN && !frame.height.isNaN)
        }
    }
}
