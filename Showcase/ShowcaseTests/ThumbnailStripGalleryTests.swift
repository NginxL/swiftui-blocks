// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct ThumbnailStripGalleryTests {
    @Test(arguments: [(CGFloat(0), 0), (CGFloat(400), 1), (CGFloat(1200), 3)])
    func anOffsetOnAPageGivesThatPage(offset: CGFloat, page: Int) {
        #expect(ThumbnailStripGalleryLogic.index(offset: offset, width: 400, count: 8) == page)
    }

    @Test func thePageChangesPastHalfway() {
        #expect(ThumbnailStripGalleryLogic.index(offset: 199, width: 400, count: 8) == 0)
        #expect(ThumbnailStripGalleryLogic.index(offset: 201, width: 400, count: 8) == 1)
    }

    @Test func aBounceBeforeTheFirstPageStaysOnTheFirst() {
        #expect(ThumbnailStripGalleryLogic.index(offset: -260, width: 400, count: 8) == 0)
    }

    @Test func aBouncePastTheLastPageStaysOnTheLast() {
        #expect(ThumbnailStripGalleryLogic.index(offset: 3400, width: 400, count: 8) == 7)
    }

    @Test(arguments: [CGFloat(0), CGFloat(-10), CGFloat.nan])
    func aWidthThatCannotPageGivesTheFirstPage(width: CGFloat) {
        #expect(ThumbnailStripGalleryLogic.index(offset: 800, width: width, count: 8) == 0)
    }

    @Test func anEmptyGalleryGivesTheFirstPage() {
        #expect(ThumbnailStripGalleryLogic.index(offset: 800, width: 400, count: 0) == 0)
    }

    @Test(arguments: [(-3, 0), (5, 5), (12, 7)])
    func aSelectionOutsideThePagesIsClamped(selection: Int, page: Int) {
        #expect(ThumbnailStripGalleryLogic.clamped(selection, count: 8) == page)
    }
}
