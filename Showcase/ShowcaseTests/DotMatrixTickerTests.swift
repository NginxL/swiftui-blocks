// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct DotMatrixTickerTests {
    private typealias Logic = DotMatrixTickerLogic

    // MARK: - Font

    @Test func everyGlyphIsFiveDotsWideAndSevenTall() {
        for (character, glyph) in Logic.glyphs {
            let rows = glyph.split(separator: " ")

            #expect(rows.count == Logic.rows, "\(character)")
            #expect(rows.allSatisfy { $0.count == Logic.glyphWidth }, "\(character)")
        }
    }

    @Test func noTwoGlyphsLookTheSame() {
        #expect(Set(Logic.glyphs.values).count == Logic.glyphs.count)
    }

    @Test func aLetterBecomesItsColumnsFromTheTop() {
        #expect(Logic.columns(of: "A") == [0x7E, 0x09, 0x09, 0x09, 0x7E])
    }

    @Test func narrowGlyphsDropTheirEmptyColumns() {
        #expect(Logic.columns(of: "!") == [0x5F])
        #expect(Logic.columns(of: "1").count == 3)
    }

    @Test(arguments: ["€", "👩‍💻", "~"])
    func unknownCharactersBecomeABlock(character: String) {
        #expect(Logic.columns(of: character) == Array(repeating: 0x7F, count: Logic.glyphWidth))
    }

    // MARK: - Text

    @Test func charactersAreSeparatedByOneBlankColumn() {
        #expect(Logic.columns(of: "II") == Logic.columns(of: "I") + [0] + Logic.columns(of: "I"))
    }

    @Test func aSpaceIsThreeBlankColumns() {
        #expect(Logic.columns(of: " ") == [0, 0, 0])
        #expect(Logic.columns(of: "A A").count == 15)
    }

    @Test func lowercaseAndAccentsUseTheCapitals() {
        #expect(Logic.columns(of: "gate") == Logic.columns(of: "GATE"))
        #expect(Logic.columns(of: "Ñé") == Logic.columns(of: "NE"))
    }

    @Test func anEmptyTextHasNoColumns() {
        #expect(Logic.columns(of: "").isEmpty)
    }

    @Test(arguments: [("DON’T", "DON'T"), ("‘GO’", "'GO'"), ("“GO”", "\"GO\""), ("12:58 – 13:04", "12:58 - 13:04"), ("A—B", "A-B")])
    func typographicPunctuationUsesTheStraightGlyphs(typed: String, plain: String) {
        #expect(Logic.columns(of: typed) == Logic.columns(of: plain))
    }

    @Test func anEllipsisIsThreeFullStops() {
        #expect(Logic.columns(of: "WAIT…") == Logic.columns(of: "WAIT..."))
    }

    // MARK: - Dot size

    @Test(arguments: [CGFloat(0), -3, .nan, .infinity])
    func aDotSizeThatIsNotPositiveAndFiniteFallsBackToTheSmallestDot(size: CGFloat) {
        #expect(Logic.dotDiameter(size: size, scale: 1) == Logic.smallestDot)
    }

    @Test func theDotGrowsWithDynamicTypeUpToTwice() {
        #expect(Logic.dotDiameter(size: 5, scale: 1.5) == CGFloat(7.5))
        #expect(Logic.dotDiameter(size: 5, scale: 3) == CGFloat(10))
    }

    @Test func theColumnCountIsTheWholeDotsThatFit() {
        #expect(Logic.columnCount(width: 334, pitch: 7) == 47)
    }

    @Test(arguments: [(CGFloat(334), CGFloat(0)), (334, -7), (0, 0), (-10, 7), (334, .nan)])
    func aWidthOrPitchThatIsNotPositiveFitsNoColumns(width: CGFloat, pitch: CGFloat) {
        #expect(Logic.columnCount(width: width, pitch: pitch) == 0)
    }

    // MARK: - Scrolling window

    @Test func theWindowStartsWithTheMessageAtTheLeadingEdge() {
        #expect(Logic.window(of: [1, 2, 3], offset: 0, width: 5, gap: 2) == [1, 2, 3, 0, 0])
    }

    @Test func anOffsetMovesTheMessageOneColumnPerStep() {
        #expect(Logic.window(of: [1, 2, 3, 4, 5, 6], offset: 2, width: 3, gap: 2) == [3, 4, 5])
    }

    @Test func theMessageWrapsAroundAfterTheGap() {
        let columns: [UInt8] = [1, 2, 3, 4]

        #expect(Logic.window(of: columns, offset: 3, width: 4, gap: 2) == [4, 0, 0, 1])
        #expect(Logic.window(of: columns, offset: 6, width: 4, gap: 2) == [1, 2, 3, 4])
        #expect(Logic.window(of: columns, offset: 6 * 5 + 1, width: 4, gap: 2) == [2, 3, 4, 0])
    }

    @Test func aNegativeOffsetCountsBackFromTheEnd() {
        #expect(Logic.window(of: [1, 2, 3, 4], offset: -1, width: 3, gap: 2) == [0, 1, 2])
    }

    @Test func aShortMessageNeverShowsTwiceOnAWidePanel() {
        let window = Logic.window(of: [1, 2], offset: 1, width: 6, gap: 1)

        #expect(window == [2, 0, 0, 0, 0, 1])
        #expect(window.filter { $0 != 0 }.count == 2)
    }

    @Test func noMessageOrNoWidthGivesBlankColumns() {
        #expect(Logic.window(of: [], offset: 4, width: 3, gap: 2) == [0, 0, 0])
        #expect(Logic.window(of: [1, 2], offset: 4, width: 0, gap: 2).isEmpty)
    }

    // MARK: - Still pages

    @Test func centeringSplitsTheSpareColumnsBetweenTheSides() {
        #expect(Logic.centered([7, 7], width: 7) == [0, 0, 7, 7, 0, 0, 0])
    }

    @Test func centeringCutsWhatDoesNotFit() {
        #expect(Logic.centered([1, 2, 3, 4], width: 2) == [1, 2])
    }

    @Test func aMessageThatFitsIsOnePage() {
        #expect(Logic.pages(of: "GATE 4", width: 40) == ["GATE 4"])
    }

    @Test func pagesBreakBetweenWords() {
        #expect(Logic.pages(of: "GATE 4 NOW", width: 40) == ["GATE 4", "NOW"])
        #expect(Logic.pages(of: "GATE 4 NOW", width: 55) == ["GATE 4 NOW"])
    }

    @Test func aWordLongerThanAPageIsSplitByCharacters() {
        #expect(Logic.pages(of: "ABCDEFGH", width: 17) == ["ABC", "DEF", "GH"])
    }

    @Test func aPageAlwaysHoldsAtLeastOneCharacter() {
        #expect(Logic.pages(of: "AB", width: 2) == ["A", "B"])
    }

    @Test func extraSpacesAndAnEmptyMessageGiveNoEmptyPages() {
        #expect(Logic.pages(of: "  GO   NOW ", width: 40) == ["GO NOW"])
        #expect(Logic.pages(of: "", width: 40) == [""])
    }
}
