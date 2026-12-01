// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct HandDrawnHighlightTextTests {
    private typealias Segment = HandDrawnHighlightTextSegment

    private func parse(_ markup: String, kind: HandDrawnHighlightTextKind = .highlight) -> [Segment] {
        HandDrawnHighlightTextLogic.segments(in: markup, defaultKind: kind)
    }

    // MARK: - Markup

    @Test func aBracketedPhraseTakesTheDefaultKind() {
        #expect(parse("Plans in [minutes], not hours.", kind: .underline) == [
            Segment(text: "Plans in "),
            Segment(text: "minutes", kind: .underline),
            Segment(text: ", not hours."),
        ])
    }

    @Test func aNamedKindAfterThePhraseOverridesTheDefault() {
        #expect(parse("Works [offline](circle) too") == [
            Segment(text: "Works "),
            Segment(text: "offline", kind: .circle),
            Segment(text: " too"),
        ])
    }

    @Test func anUnknownKindNameStaysInTheText() {
        #expect(parse("[fast](bold) sync") == [
            Segment(text: "fast", kind: .highlight),
            Segment(text: "(bold) sync"),
        ])
    }

    @Test func adjacentPhrasesStaySeparate() {
        #expect(parse("[one](wavy)[two]") == [
            Segment(text: "one", kind: .wavy),
            Segment(text: "two", kind: .highlight),
        ])
    }

    @Test(arguments: ["Open [bracket", "Empty [] pair", "Blank [  ] pair", "Only ] closing"])
    func bracketsThatMarkNothingStayInTheText(markup: String) {
        #expect(parse(markup) == [Segment(text: markup)])
    }

    @Test func anInnerOpeningBracketLeavesTheOuterOneAsText() {
        #expect(parse("a [b [c] d") == [
            Segment(text: "a [b "),
            Segment(text: "c", kind: .highlight),
            Segment(text: " d"),
        ])
    }

    @Test func accentsAndEmojiKeepTheirCharacters() {
        #expect(parse("Él [añadió 🎉 café](underline).") == [
            Segment(text: "Él "),
            Segment(text: "añadió 🎉 café", kind: .underline),
            Segment(text: "."),
        ])
    }

    @Test func thePlainTextDropsOnlyTheMarkup() {
        let segments = parse("Turns [notes] into [plans](circle), [fast](wavy).")

        #expect(segments.map(\.text).joined() == "Turns notes into plans, fast.")
        #expect(segments.compactMap(\.kind) == [.highlight, .circle, .wavy])
    }

    @Test func textWithoutMarkupIsOnePlainSegment() {
        #expect(parse("Nothing to mark.") == [Segment(text: "Nothing to mark.")])
        #expect(parse("").isEmpty)
    }

    @Test func aPhraseSplitsIntoWordsAndTheSpacesBetweenThem() {
        #expect(HandDrawnHighlightTextLogic.wordsAndSpaces(in: "sync in  seconds") == ["sync", " ", "in", "  ", "seconds"])
        #expect(HandDrawnHighlightTextLogic.wordsAndSpaces(in: " café ") == [" ", "café", " "])
        #expect(HandDrawnHighlightTextLogic.wordsAndSpaces(in: "").isEmpty)
    }

    // MARK: - Jitter

    @Test func jitterIsTheSameForTheSameSeedAndDraw() {
        let first = (0..<20).map { HandDrawnHighlightTextLogic.jitter(seed: 7, draw: $0) }
        let second = (0..<20).map { HandDrawnHighlightTextLogic.jitter(seed: 7, draw: $0) }

        #expect(first == second)
    }

    @Test func jitterChangesWithTheSeed() {
        let first = (0..<8).map { HandDrawnHighlightTextLogic.jitter(seed: 1, draw: $0) }
        let second = (0..<8).map { HandDrawnHighlightTextLogic.jitter(seed: 2, draw: $0) }

        #expect(first != second)
    }

    @Test func jitterStaysBetweenMinusOneAndOneAndUsesBothSigns() {
        let values = (0..<64).flatMap { seed in (0..<16).map { HandDrawnHighlightTextLogic.jitter(seed: seed, draw: $0) } }

        #expect(values.allSatisfy { (-1...1).contains($0) })
        #expect(values.contains { $0 < -0.5 })
        #expect(values.contains { $0 > 0.5 })
    }

    @Test func theSamePhraseDrawsTheSamePathEveryTime() {
        let rect = CGRect(x: 10, y: 20, width: 120, height: 28)

        for kind in HandDrawnHighlightTextKind.allCases {
            let first = HandDrawnHighlightTextLogic.path(kind, around: rect, seed: 3, rightToLeft: false)
            let second = HandDrawnHighlightTextLogic.path(kind, around: rect, seed: 3, rightToLeft: false)
            #expect(first.description == second.description)
        }
    }

    // MARK: - Wavy path

    @Test(arguments: [CGFloat(13), 80, 241.5, 600])
    func theWaveSpansExactlyTheWidth(width: CGFloat) {
        let bounds = HandDrawnHighlightTextLogic.wavyPath(width: width, amplitude: 1.5, wavelength: 11, seed: 4).boundingRect

        #expect(abs(bounds.minX) < 0.001)
        #expect(abs(bounds.width - width) < 0.001)
    }

    @Test func theWaveStaysNearItsAmplitude() {
        let bounds = HandDrawnHighlightTextLogic.wavyPath(width: 200, amplitude: 2, wavelength: 12, seed: 9).boundingRect

        #expect(bounds.minY < 0)
        #expect(bounds.maxY > 0)
        #expect(bounds.minY >= -2.5)
        #expect(bounds.maxY <= 2.5)
    }

    @Test(arguments: [CGFloat(0), -40])
    func aWaveWithoutWidthIsEmpty(width: CGFloat) {
        #expect(HandDrawnHighlightTextLogic.wavyPath(width: width, amplitude: 2, wavelength: 12, seed: 1).isEmpty)
    }

    @Test(arguments: HandDrawnHighlightTextKind.allCases)
    func aRightToLeftStrokeStartsOnTheRightOfTheWords(kind: HandDrawnHighlightTextKind) throws {
        let rect = CGRect(x: 40, y: 0, width: 100, height: 24)
        let leftToRight = try #require(firstPoint(of: HandDrawnHighlightTextLogic.path(kind, around: rect, seed: 5, rightToLeft: false)))
        let rightToLeft = try #require(firstPoint(of: HandDrawnHighlightTextLogic.path(kind, around: rect, seed: 5, rightToLeft: true)))

        #expect(leftToRight.x < rect.midX)
        #expect(rightToLeft.x > rect.midX)
        #expect(abs((leftToRight.x + rightToLeft.x) / 2 - rect.midX) < 0.001)
    }

    private func firstPoint(of path: Path) -> CGPoint? {
        var first: CGPoint?
        path.forEach { element in
            if first == nil, case .move(let point) = element { first = point }
        }
        return first
    }

    // MARK: - Timing

    @Test func annotationsStartOneDelayApart() {
        let progress = { (index: Int) in
            HandDrawnHighlightTextLogic.progress(index: index, elapsed: 0.9, delay: 0.5, duration: 0.8)
        }

        #expect(progress(0) > progress(1))
        #expect(progress(1) > 0)
        #expect(progress(2) == 0)
    }

    @Test func anAnnotationFinishesAfterItsDuration() {
        #expect(HandDrawnHighlightTextLogic.progress(index: 2, elapsed: 2.0, delay: 0.6, duration: 0.8) == 1)
        #expect(HandDrawnHighlightTextLogic.progress(index: 0, elapsed: -1, delay: 0.6, duration: 0.8) == 0)
    }

    @Test func theTotalDurationEndsWhenTheLastAnnotationDoes() {
        #expect(abs(HandDrawnHighlightTextLogic.totalDuration(count: 4, delay: 0.5, duration: 0.8) - 2.3) < 0.000_001)
        #expect(HandDrawnHighlightTextLogic.totalDuration(count: 1, delay: 0.5, duration: 0.8) == 0.8)
        #expect(HandDrawnHighlightTextLogic.totalDuration(count: 0, delay: 0.5, duration: 0.8) == 0)
    }

    @Test func aWrappedPhraseFillsItsLinesInOrderAtOneSpeed() {
        #expect(HandDrawnHighlightTextLogic.fills(widths: [100, 50], progress: 0.5) == [0.75, 0])
        let fills = HandDrawnHighlightTextLogic.fills(widths: [100, 50], progress: 0.8)
        #expect(fills[0] == 1)
        #expect(abs(fills[1] - 0.4) < 0.000_001)
        #expect(HandDrawnHighlightTextLogic.fills(widths: [100, 50], progress: 1) == [1, 1])
    }
}
