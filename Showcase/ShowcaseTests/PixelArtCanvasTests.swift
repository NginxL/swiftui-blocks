// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Foundation
import Testing
@testable import Showcase

struct PixelArtCanvasTests {
    private typealias Cell = PixelArtCanvasCell

    // MARK: - Cell for a point

    @Test func aPointFallsInTheCellUnderIt() {
        let cell = PixelArtCanvasLogic.cell(at: CGPoint(x: 25, y: 75), side: 160, size: 16)

        #expect(cell == Cell(column: 2, row: 7))
    }

    @Test func thePointOnTheFarEdgeBelongsToTheLastCell() {
        let cell = PixelArtCanvasLogic.cell(at: CGPoint(x: 160, y: 160), side: 160, size: 16)

        #expect(cell == Cell(column: 15, row: 15))
    }

    @Test(arguments: [CGPoint(x: -1, y: 10), CGPoint(x: 10, y: 161), CGPoint(x: 200, y: -5)])
    func aPointOutsideTheGridHasNoCell(point: CGPoint) {
        #expect(PixelArtCanvasLogic.cell(at: point, side: 160, size: 16) == nil)
    }

    // MARK: - Cells between two points

    @Test(arguments: [
        (CGPoint(x: 5, y: 5), CGPoint(x: 155, y: 5)),
        (CGPoint(x: 5, y: 5), CGPoint(x: 155, y: 155)),
        (CGPoint(x: 15, y: 2), CGPoint(x: 42, y: 158)),
        (CGPoint(x: 150, y: 140), CGPoint(x: 3, y: 30)),
    ])
    func aFastStrokeCoversEveryCellBetweenItsSamples(start: CGPoint, end: CGPoint) throws {
        let cells = PixelArtCanvasLogic.cells(from: start, to: end, side: 160, size: 16)

        #expect(cells.first == PixelArtCanvasLogic.cell(at: start, side: 160, size: 16))
        #expect(cells.last == PixelArtCanvasLogic.cell(at: end, side: 160, size: 16))
        for (cell, next) in zip(cells, cells.dropFirst()) {
            #expect(max(abs(cell.column - next.column), abs(cell.row - next.row)) == 1)
        }
    }

    @Test func aDiagonalStrokeStaysOnePixelThin() {
        let cells = PixelArtCanvasLogic.cells(from: CGPoint(x: 5, y: 5), to: CGPoint(x: 35, y: 35), side: 160, size: 16)

        #expect(cells == [Cell(column: 0, row: 0), Cell(column: 1, row: 1), Cell(column: 2, row: 2), Cell(column: 3, row: 3)])
    }

    @Test func aStrokeThatLeavesTheGridDropsTheCellsOutside() {
        let cells = PixelArtCanvasLogic.cells(from: CGPoint(x: 135, y: 5), to: CGPoint(x: 195, y: 5), side: 160, size: 16)

        #expect(cells == [Cell(column: 13, row: 0), Cell(column: 14, row: 0), Cell(column: 15, row: 0)])
    }

    // MARK: - Flood fill

    @Test func theFillStopsAtOtherColorsAndDoesNotLeakThroughCorners() {
        var artwork = PixelArtCanvasArtwork(size: 4, cells: [
            nil, 1, nil, nil,
            1, nil, nil, nil,
            nil, nil, 1, 1,
            nil, nil, 1, nil,
        ])

        artwork.fill(from: Cell(column: 1, row: 1), with: 2)

        #expect(artwork.cells == [
            nil, 1, 2, 2,
            1, 2, 2, 2,
            2, 2, 1, 1,
            2, 2, 1, nil,
        ])
        #expect(artwork.canUndo)
    }

    @Test func fillingWithTheSameColorChangesNothing() {
        var artwork = PixelArtCanvasArtwork(size: 2, cells: [3, 3, nil, 3])

        artwork.fill(from: Cell(column: 0, row: 0), with: 3)

        #expect(artwork.cells == [3, 3, nil, 3])
        #expect(!artwork.canUndo)
    }

    // MARK: - Undo

    @Test func aStrokeOfManySamplesIsUndoneInOneStep() {
        var artwork = PixelArtCanvasArtwork(size: 4)
        artwork.paint([Cell(column: 0, row: 0)], with: 1, startsStroke: true)
        artwork.paint([Cell(column: 1, row: 0), Cell(column: 2, row: 0)], with: 1, startsStroke: false)
        artwork.paint([Cell(column: 3, row: 0)], with: 1, startsStroke: false)

        artwork.undo()

        #expect(artwork.cells == PixelArtCanvasArtwork(size: 4).cells)
        #expect(!artwork.canUndo)
    }

    @Test func aStrokeThatChangesNothingAddsNoStep() {
        var artwork = PixelArtCanvasArtwork(size: 2, cells: [1, nil, nil, nil])

        artwork.paint([Cell(column: 0, row: 0)], with: 1, startsStroke: true)
        artwork.paint([Cell(column: 1, row: 1)], with: nil, startsStroke: false)

        #expect(!artwork.canUndo)
    }

    @Test func aStrokeThatStartsOnItsOwnColorIsStillItsOwnStep() {
        var artwork = PixelArtCanvasArtwork(size: 2, cells: [1, nil, nil, nil])
        artwork.paint([Cell(column: 1, row: 0)], with: 2, startsStroke: true)
        artwork.paint([Cell(column: 0, row: 0)], with: 1, startsStroke: true)
        artwork.paint([Cell(column: 0, row: 1)], with: 1, startsStroke: false)

        artwork.undo()

        #expect(artwork.cells == [1, 2, nil, nil])
        #expect(artwork.canUndo)
    }

    @Test func clearingIsUndoable() {
        var artwork = PixelArtCanvasArtwork(size: 2, cells: [1, nil, 4, nil])

        artwork.clear()
        #expect(artwork.isEmpty)
        artwork.undo()

        #expect(artwork.cells == [1, nil, 4, nil])
    }

    @Test func clearingAnEmptyGridAddsNoStep() {
        var artwork = PixelArtCanvasArtwork(size: 2)

        artwork.clear()

        #expect(!artwork.canUndo)
    }

    @Test func undoKeepsOnlyTheNewestSteps() {
        var artwork = PixelArtCanvasArtwork(size: 1)
        for color in 0..<(PixelArtCanvasArtwork.undoLimit + 5) {
            artwork.paint([Cell(column: 0, row: 0)], with: color, startsStroke: true)
        }

        for _ in 0..<PixelArtCanvasArtwork.undoLimit {
            artwork.undo()
        }

        #expect(artwork.cells == [4])
        #expect(!artwork.canUndo)
    }

    // MARK: - Saving

    @Test func savingKeepsTheCellsAndLeavesTheHistoryBehind() throws {
        var artwork = PixelArtCanvasArtwork(size: 2)
        artwork.paint([Cell(column: 1, row: 1)], with: 5, startsStroke: true)

        let data = try JSONEncoder().encode(artwork)
        let restored = try JSONDecoder().decode(PixelArtCanvasArtwork.self, from: data)

        #expect(restored.size == 2)
        #expect(restored.cells == [nil, nil, nil, 5])
        #expect(!restored.canUndo)
    }

    @Test func aSavedSizeBelowOneIsReadAsOne() throws {
        let data = Data(#"{"size":0,"cells":[]}"#.utf8)

        let restored = try JSONDecoder().decode(PixelArtCanvasArtwork.self, from: data)

        #expect(restored.size == 1)
        #expect(restored.color(at: PixelArtCanvasCell(column: 0, row: 0)) == nil)
    }

    @Test func aDecodedCopyEqualsTheOriginal() throws {
        var artwork = PixelArtCanvasArtwork(size: 2)
        artwork.paint([Cell(column: 0, row: 1)], with: 3, startsStroke: true)

        let data = try JSONEncoder().encode(artwork)
        let restored = try JSONDecoder().decode(PixelArtCanvasArtwork.self, from: data)

        #expect(restored == artwork)
    }

    @Test func picturesWithTheSamePixelsAreEqualWhateverTheirHistory() {
        var edited = PixelArtCanvasArtwork(size: 2)
        edited.paint([Cell(column: 1, row: 0)], with: 2, startsStroke: true)
        edited.paint([Cell(column: 1, row: 0)], with: nil, startsStroke: true)

        #expect(edited == PixelArtCanvasArtwork(size: 2))
        #expect(edited != PixelArtCanvasArtwork(size: 1))
    }

    @Test func aCellOutsideTheGridReadsAsEmpty() {
        let artwork = PixelArtCanvasArtwork(size: 2, cells: [1, 2, 3, 4])

        #expect(artwork.color(at: Cell(column: 1, row: 0)) == 2)
        #expect(artwork.color(at: Cell(column: 5, row: 0)) == nil)
    }

    @Test func aShortSavedGridIsPaddedSoEveryCellCanBePainted() {
        var artwork = PixelArtCanvasArtwork(size: 2, cells: [1, 2])

        artwork.paint([Cell(column: 0, row: 1)], with: 5, startsStroke: true)
        artwork.fill(from: Cell(column: 1, row: 1), with: 6)

        #expect(artwork.cells == [1, 2, 5, 6])
    }

    @Test func aLongSavedGridDropsTheCellsBeyondIt() {
        let artwork = PixelArtCanvasArtwork(size: 2, cells: [1, nil, nil, 2, 3, 4])

        #expect(artwork.cells == [1, nil, nil, 2])
        #expect(artwork.paintedCount == 2)
    }
}
