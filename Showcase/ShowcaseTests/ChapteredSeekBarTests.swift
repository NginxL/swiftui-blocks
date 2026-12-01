// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

@Suite struct ChapteredSeekBarTests {
    private let spans = ChapteredSeekBarLogic.spans(
        of: [
            ChapteredSeekBarChapter("Intro", start: 0),
            ChapteredSeekBarChapter("Middle", start: 20),
            ChapteredSeekBarChapter("End", start: 60),
        ],
        duration: 100
    )

    // MARK: - Spans

    @Test func spansRunFromEachStartToTheNext() {
        #expect(spans.map(\.title) == ["Intro", "Middle", "End"])
        #expect(spans.map(\.start) == [0, 20, 60])
        #expect(spans.map(\.end) == [20, 60, 100])
    }

    @Test func spansAreSortedAndTheFirstStartsAtZero() {
        let spans = ChapteredSeekBarLogic.spans(
            of: [ChapteredSeekBarChapter("B", start: 50), ChapteredSeekBarChapter("A", start: 10)],
            duration: 80
        )

        #expect(spans.map(\.title) == ["A", "B"])
        #expect(spans.map(\.start) == [0, 50])
    }

    @Test func repeatedStartsAndStartsPastTheEndAreDropped() {
        let spans = ChapteredSeekBarLogic.spans(
            of: [
                ChapteredSeekBarChapter("A", start: 0),
                ChapteredSeekBarChapter("Twin", start: 0),
                ChapteredSeekBarChapter("B", start: 30),
                ChapteredSeekBarChapter("Late", start: 90),
                ChapteredSeekBarChapter("Broken", start: .nan),
            ],
            duration: 60
        )

        #expect(spans.map(\.title) == ["A", "B"])
        #expect(spans.last?.end == 60)
    }

    @Test func noChaptersGiveOneUntitledSpan() {
        let spans = ChapteredSeekBarLogic.spans(of: [], duration: 42)

        #expect(spans == [ChapteredSeekBarSpan(title: "", start: 0, end: 42)])
    }

    @Test func noDurationGivesNoSpans() {
        #expect(ChapteredSeekBarLogic.spans(of: [ChapteredSeekBarChapter("A", start: 0)], duration: 0).isEmpty)
        #expect(ChapteredSeekBarLogic.spans(of: [ChapteredSeekBarChapter("A", start: 0)], duration: .infinity).isEmpty)
    }

    // MARK: - Chapter at a time

    @Test(arguments: [(0.0, 0), (19.9, 0), (20, 1), (59, 1), (60, 2), (100, 2), (500, 2), (-5, 0)])
    func chapterAtATime(time: Double, index: Int) {
        #expect(ChapteredSeekBarLogic.index(at: time, in: spans) == index)
    }

    @Test func chapterAtABadTimeIsTheFirst() {
        #expect(ChapteredSeekBarLogic.index(at: .nan, in: spans) == 0)
        #expect(ChapteredSeekBarLogic.index(at: 10, in: []) == nil)
    }

    // MARK: - Widths

    @Test func widthsAreProportionalAndLeaveTheGaps() {
        let widths = ChapteredSeekBarLogic.widths(of: spans, width: 210, gap: 5)
        let gaps: CGFloat = 5 * 2
        let total: CGFloat = widths.reduce(0, +) + gaps

        #expect(widths == [40, 80, 80])
        #expect(total == 210)
    }

    @Test func widthsNeverGoNegative() {
        let widths = ChapteredSeekBarLogic.widths(of: spans, width: 6, gap: 5)

        #expect(widths == [0, 0, 0])
    }

    // MARK: - Positions

    @Test(arguments: [(CGFloat(0), 0.0), (20, 10), (40, 20), (45, 20), (85, 40), (210, 100), (-30, 0), (900, 100)])
    func timeForAPosition(x: CGFloat, time: Double) {
        let widths = ChapteredSeekBarLogic.widths(of: spans, width: 210, gap: 5)

        #expect(ChapteredSeekBarLogic.time(forX: x, widths: widths, gap: 5, in: spans) == time)
    }

    @Test func aPositionInAGapSeeksToTheNextChapter() {
        let widths = ChapteredSeekBarLogic.widths(of: spans, width: 210, gap: 5)

        let time = ChapteredSeekBarLogic.time(forX: 42, widths: widths, gap: 5, in: spans)

        #expect(time == 20)
        #expect(ChapteredSeekBarLogic.index(at: time, in: spans) == 1)
    }

    @Test(arguments: [(0.0, CGFloat(0)), (10, 20), (20, 45), (40, 85), (100, 210), (300, 210)])
    func positionForATime(time: Double, x: CGFloat) {
        let widths = ChapteredSeekBarLogic.widths(of: spans, width: 210, gap: 5)

        #expect(ChapteredSeekBarLogic.x(forTime: time, widths: widths, gap: 5, in: spans) == x)
    }

    @Test(arguments: [CGFloat(12), 60, 100, 170, 205])
    func aPositionInsideASegmentRoundTrips(x: CGFloat) {
        let widths = ChapteredSeekBarLogic.widths(of: spans, width: 210, gap: 5)

        let time = ChapteredSeekBarLogic.time(forX: x, widths: widths, gap: 5, in: spans)

        #expect(abs(ChapteredSeekBarLogic.x(forTime: time, widths: widths, gap: 5, in: spans) - x) < 0.001)
    }

    // MARK: - Fill

    @Test func eachSegmentFillsWithTheTimePlayedInIt() {
        let fills: [Double] = spans.map { ChapteredSeekBarLogic.fill(of: $0, at: 40) }

        #expect(fills == [1, 0.5, 0])
    }

    // MARK: - Chapter actions

    @Test func nextChapterIsTheStartOfTheFollowingOne() {
        #expect(ChapteredSeekBarLogic.nextChapterStart(after: 25, in: spans) == 60)
        #expect(ChapteredSeekBarLogic.nextChapterStart(after: 70, in: spans) == nil)
    }

    @Test func previousChapterIsTheStartOfTheOneBefore() {
        #expect(ChapteredSeekBarLogic.previousChapterStart(before: 70, in: spans) == 20)
        #expect(ChapteredSeekBarLogic.previousChapterStart(before: 10, in: spans) == 0)
    }

    @Test func clampedKeepsATimeInsideTheVideo() {
        #expect(ChapteredSeekBarLogic.clamped(-4, duration: 100) == 0)
        #expect(ChapteredSeekBarLogic.clamped(140, duration: 100) == 100)
        #expect(ChapteredSeekBarLogic.clamped(.nan, duration: 100) == 0)
    }
}
