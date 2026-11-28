// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct FolderOpenCardTests {
    // MARK: - Fan

    @Test(arguments: 1...5)
    func theOpenFanIsSymmetric(count: Int) {
        for index in 0..<count {
            let paper = FolderOpenCardLogic.placement(index: index, count: count, state: .open)
            let mirror = FolderOpenCardLogic.placement(index: count - 1 - index, count: count, state: .open)

            #expect(paper.x == -mirror.x)
            #expect(paper.angle == -mirror.angle)
            #expect(paper.y == mirror.y)
        }
    }

    @Test func aSinglePaperRisesStraightUp() {
        let paper = FolderOpenCardLogic.placement(index: 0, count: 1, state: .open)

        #expect(paper.x == 0)
        #expect(paper.angle == 0)
        #expect(paper.y < 0)
    }

    @Test func theMiddlePaperOfAnOddCountStandsHighestAndUpright() {
        let papers = (0..<5).map { FolderOpenCardLogic.placement(index: $0, count: 5, state: .open) }

        #expect(papers[2].x == 0)
        #expect(papers[2].angle == 0)
        #expect(papers.allSatisfy { $0.y >= papers[2].y })
        #expect(papers[0].y > papers[1].y)
    }

    @Test func papersFanFromLeadingToTrailingInOrder() {
        let papers = (0..<4).map { FolderOpenCardLogic.placement(index: $0, count: 4, state: .open) }

        #expect(papers.map(\.x) == papers.map(\.x).sorted())
        #expect(papers.map(\.angle) == papers.map(\.angle).sorted())
    }

    @Test func countsAboveFiveFanLikeFive() {
        let seven = FolderOpenCardLogic.placement(index: 0, count: 7, state: .open)
        let five = FolderOpenCardLogic.placement(index: 0, count: 5, state: .open)

        #expect(seven == five)
        #expect(FolderOpenCardLogic.visibleCount(7) == 5)
        #expect(FolderOpenCardLogic.visibleCount(0) == 0)
    }

    @Test func aClosedFolderKeepsItsPapersInside() {
        let papers = (0..<3).map { FolderOpenCardLogic.placement(index: $0, count: 3, state: .closed) }

        #expect(papers.allSatisfy { $0.x == 0 && $0.y == 0 && $0.scale == 1 })
    }

    @Test func thePaperInFrontStandsCenteredUprightAndLarger() {
        let front = FolderOpenCardLogic.placement(index: 0, count: 3, state: .front(0))
        let open = FolderOpenCardLogic.placement(index: 0, count: 3, state: .open)

        #expect(front.x == 0)
        #expect(front.angle == 0)
        #expect(front.y < open.y)
        #expect(front.scale > 1)
    }

    @Test func theOtherPapersKeepTheFanWhileOneIsInFront() {
        let other = FolderOpenCardLogic.placement(index: 2, count: 3, state: .front(0))
        let open = FolderOpenCardLogic.placement(index: 2, count: 3, state: .open)

        #expect(other == open)
    }

    @Test func aMissingPaperInFrontLeavesTheFanOpen() {
        let paper = FolderOpenCardLogic.placement(index: 1, count: 3, state: .front(8))
        let open = FolderOpenCardLogic.placement(index: 1, count: 3, state: .open)

        #expect(paper == open)
    }

    // MARK: - States

    @Test func tappingTheFolderOpensAndClosesIt() {
        #expect(FolderOpenCardState.closed.tappingFolder() == .open)
        #expect(FolderOpenCardState.open.tappingFolder() == .closed)
        #expect(FolderOpenCardState.front(1).tappingFolder() == .closed)
    }

    @Test func tappingAPaperOfAClosedFolderOpensIt() {
        #expect(FolderOpenCardState.closed.tappingPaper(2) == .open)
    }

    @Test func tappingAPaperBringsItForward() {
        #expect(FolderOpenCardState.open.tappingPaper(2) == .front(2))
        #expect(FolderOpenCardState.front(0).tappingPaper(2) == .front(2))
    }

    @Test func tappingThePaperInFrontPutsItBack() {
        #expect(FolderOpenCardState.front(2).tappingPaper(2) == .open)
    }

    @Test func onlyAClosedFolderReadsAsClosed() {
        #expect(!FolderOpenCardState.closed.isOpen)
        #expect(FolderOpenCardState.open.isOpen)
        #expect(FolderOpenCardState.front(0).isOpen)
    }
}
