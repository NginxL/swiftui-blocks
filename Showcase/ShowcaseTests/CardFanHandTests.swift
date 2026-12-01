// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct CardFanHandTests {
    private let geometry = CardFanHandGeometry(spacing: .degrees(8), maximumSpread: .degrees(40), radius: 400)

    @Test func aSingleCardStandsStraightInTheMiddle() {
        #expect(geometry.angle(of: 0, count: 1) == .zero)
        #expect(geometry.offset(of: 0, count: 1) == .zero)
    }

    @Test(arguments: [2, 3, 6, 7, 12])
    func anglesAreSymmetricAroundTheMiddle(count: Int) {
        for index in 0..<count {
            let angle = geometry.angle(of: index, count: count).degrees
            let mirrored = geometry.angle(of: count - 1 - index, count: count).degrees

            #expect(abs(angle + mirrored) < 0.0001)
        }
    }

    @Test func aSmallHandKeepsTheSpacingBetweenCards() {
        let first = geometry.angle(of: 0, count: 4).degrees
        let second = geometry.angle(of: 1, count: 4).degrees

        #expect(abs(second - first - 8) < 0.0001)
        #expect(abs(first + 12) < 0.0001)
    }

    @Test(arguments: [6, 9, 20, 52])
    func aLargeHandNeverSpreadsPastTheMaximum(count: Int) {
        let first = geometry.angle(of: 0, count: count).degrees
        let last = geometry.angle(of: count - 1, count: count).degrees

        #expect(last - first <= 40.0001)
    }

    @Test func cardsOverlapMoreAsTheHandGrows() {
        let small = geometry.offset(of: 1, count: 5).width - geometry.offset(of: 0, count: 5).width
        let large = geometry.offset(of: 1, count: 12).width - geometry.offset(of: 0, count: 12).width

        #expect(large < small)
    }

    @Test func outerCardsSitLowerOnTheArc() {
        let middle = geometry.offset(of: 3, count: 7)
        let edge = geometry.offset(of: 0, count: 7)

        #expect(middle == .zero)
        #expect(edge.width < 0)
        #expect(edge.height > 0)
    }

    @Test func theExtentIsSymmetricAndHoldsEveryCard() {
        let card = CGSize(width: 70, height: 100)
        let extent = geometry.extent(count: 7, card: card)

        #expect(abs(extent.minX + extent.maxX) < 0.0001)
        #expect(extent.width > geometry.offset(of: 6, count: 7).width * 2 + card.width * 0.9)
        #expect(extent.minY <= -card.height / 2)
    }

    @Test func aPositionOverOverlappingCardsPicksTheOneOnTop() {
        let x = (geometry.offset(of: 2, count: 5).width + geometry.offset(of: 3, count: 5).width) / 2

        #expect(geometry.index(at: x, count: 5, cardWidth: 70) == 3)
    }

    @Test func thePositionOfTheMiddlePicksTheMiddleCard() {
        #expect(geometry.index(at: 0, count: 7, cardWidth: 40) == 3)
    }

    @Test func aPositionPastTheEdgesPicksNoCard() {
        let edge = geometry.offset(of: 6, count: 7).width

        #expect(geometry.index(at: edge + 36, count: 7, cardWidth: 70) == nil)
        #expect(geometry.index(at: -edge - 36, count: 7, cardWidth: 70) == nil)
        #expect(geometry.index(at: edge + 34, count: 7, cardWidth: 70) == 6)
    }

    @Test func anEmptyHandPicksNoCard() {
        #expect(geometry.index(at: 0, count: 0, cardWidth: 70) == nil)
        #expect(geometry.extent(count: 0, card: CGSize(width: 70, height: 100)) == .zero)
    }

    @Test func aNegativeSpacingIsTreatedAsNone() {
        let flat = CardFanHandGeometry(spacing: .degrees(-5), maximumSpread: .degrees(40), radius: 400)

        #expect(flat.angle(of: 0, count: 3) == .zero)
    }
}
