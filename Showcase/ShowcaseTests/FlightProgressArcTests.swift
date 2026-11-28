// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct FlightProgressArcTests {
    private let english = Locale(identifier: "en_US")
    private let rect = CGRect(x: 10, y: 20, width: 200, height: 50)
    private let departure = Date(timeIntervalSinceReferenceDate: 10_000)

    private var arrival: Date {
        departure.addingTimeInterval(3 * 3600)
    }

    private func isClose(_ a: CGFloat, _ b: CGFloat) -> Bool {
        abs(a - b) < 1e-9
    }

    // MARK: - Arc

    @Test func theArcStartsAndEndsAtTheBottomCorners() {
        let start = FlightProgressArcLogic.point(at: 0, in: rect)
        let end = FlightProgressArcLogic.point(at: 1, in: rect)

        #expect(isClose(start.x, rect.minX))
        #expect(isClose(start.y, rect.maxY))
        #expect(isClose(end.x, rect.maxX))
        #expect(isClose(end.y, rect.maxY))
    }

    @Test func halfwayThePlaneIsAtTheTopFlyingLevel() {
        let middle = FlightProgressArcLogic.point(at: 0.5, in: rect)

        #expect(isClose(middle.x, rect.midX))
        #expect(isClose(middle.y, rect.minY))
        #expect(abs(FlightProgressArcLogic.angle(at: 0.5, in: rect).radians) < 1e-9)
    }

    @Test func thePlaneClimbsInTheFirstHalfAndDescendsInTheSecond() {
        let climb = FlightProgressArcLogic.angle(at: 0.2, in: rect).radians
        let descent = FlightProgressArcLogic.angle(at: 0.8, in: rect).radians

        #expect(climb < 0)
        #expect(abs(climb + descent) < 1e-9)
    }

    @Test func theAngleFollowsTheTangentOfTheArc() {
        let fraction = 0.3
        let before = FlightProgressArcLogic.point(at: fraction - 0.0001, in: rect)
        let after = FlightProgressArcLogic.point(at: fraction + 0.0001, in: rect)
        let slope = atan2(Double(after.y - before.y), Double(after.x - before.x))

        #expect(abs(FlightProgressArcLogic.angle(at: fraction, in: rect).radians - slope) < 1e-6)
    }

    @Test func pointsAlongTheArcAreEvenlySpaced() {
        let points = [0.0, 0.25, 0.5, 0.75, 1.0].map { FlightProgressArcLogic.point(at: $0, in: rect) }
        let steps = zip(points, points.dropFirst()).map { hypot($1.x - $0.x, $1.y - $0.y) }

        #expect(isClose(steps[0], steps[1]))
        #expect(isClose(steps[1], steps[2]))
        #expect(isClose(steps[2], steps[3]))
    }

    @Test(arguments: [(-0.5, 0.0), (1.7, 1.0), (Double.nan, 0.0)])
    func aFractionOutsideTheTripStopsAtItsEnds(fraction: Double, expected: Double) {
        let point = FlightProgressArcLogic.point(at: fraction, in: rect)
        let end = FlightProgressArcLogic.point(at: expected, in: rect)

        #expect(isClose(point.x, end.x))
        #expect(isClose(point.y, end.y))
    }

    @Test func anArcTallerThanHalfItsWidthStaysASemicircle() {
        let tall = CGRect(x: 0, y: 0, width: 100, height: 300)
        let middle = FlightProgressArcLogic.point(at: 0.5, in: tall)

        #expect(isClose(middle.y, 250))
        #expect(abs(FlightProgressArcLogic.angle(at: 0, in: tall).degrees + 90) < 1e-9)
    }

    @Test func aFlatRectGivesAStraightLevelLine() {
        let flat = CGRect(x: 0, y: 40, width: 100, height: 0)
        let point = FlightProgressArcLogic.point(at: 0.25, in: flat)

        #expect(isClose(point.x, 25))
        #expect(isClose(point.y, 40))
        #expect(FlightProgressArcLogic.angle(at: 0.25, in: flat).radians == 0)
    }

    @Test func anEmptyRectGivesNoNaN() {
        let point = FlightProgressArcLogic.point(at: 0.5, in: .zero)

        #expect(point.x.isFinite)
        #expect(point.y.isFinite)
        #expect(FlightProgressArcLogic.angle(at: 0.5, in: .zero).radians.isFinite)
    }

    @Test func anInsetLargerThanTheRectGivesFinitePoints() {
        let collapsed = CGRect.zero.insetBy(dx: 16, dy: 16)
        let point = FlightProgressArcLogic.point(at: 0.5, in: collapsed)

        #expect(point.x.isFinite)
        #expect(point.y.isFinite)
        #expect(FlightProgressArcLogic.angle(at: 0.5, in: collapsed).radians.isFinite)
    }

    // MARK: - Progress

    @Test func progressIsZeroBeforeDeparture() {
        let now = departure.addingTimeInterval(-600)

        #expect(FlightProgressArcLogic.progress(now: now, departure: departure, arrival: arrival) == 0)
    }

    @Test func progressIsTheShareOfTheFlightTimeGone() {
        let now = departure.addingTimeInterval(45 * 60)

        #expect(FlightProgressArcLogic.progress(now: now, departure: departure, arrival: arrival) == 0.25)
    }

    @Test func progressIsOneAfterArrival() {
        let now = arrival.addingTimeInterval(600)

        #expect(FlightProgressArcLogic.progress(now: now, departure: departure, arrival: arrival) == 1)
    }

    @Test func anArrivalAtOrBeforeDepartureIsDoneOnlyOnceItHasPassed() {
        #expect(FlightProgressArcLogic.progress(now: departure.addingTimeInterval(-1), departure: departure, arrival: departure) == 0)
        #expect(FlightProgressArcLogic.progress(now: departure, departure: departure, arrival: departure) == 1)
        #expect(FlightProgressArcLogic.progress(now: departure, departure: arrival, arrival: departure) == 1)
    }

    // MARK: - Time left

    @Test(arguments: [(0.0, 10_800.0), (0.25, 8_100.0), (1.0, 0.0), (1.5, 0.0), (-1.0, 10_800.0)])
    func timeLeftIsTheShareOfTheFlightStillToGo(progress: Double, expected: TimeInterval) {
        #expect(FlightProgressArcLogic.timeLeft(progress: progress, departure: departure, arrival: arrival) == expected)
    }

    @Test func noTimeIsLeftWhenArrivalIsBeforeDeparture() {
        #expect(FlightProgressArcLogic.timeLeft(progress: 0, departure: arrival, arrival: departure) == 0)
    }

    @Test(arguments: [(5_100.0, "1h 25m"), (3_600.0, "1h"), (3_599.0, "1h"), (3_540.0, "59m"), (30.0, "1m"), (61.0, "2m")])
    func theTimeLeftLabelRoundsUpToWholeMinutes(seconds: TimeInterval, expected: String) {
        #expect(FlightProgressArcLogic.timeLeftText(seconds, locale: english) == expected)
    }

    @Test(arguments: [0.0, -30.0, Double.nan])
    func theTimeLeftLabelIsGoneOnceNothingIsLeft(seconds: TimeInterval) {
        #expect(FlightProgressArcLogic.timeLeftText(seconds, locale: english) == nil)
    }

    @Test func theSpokenTimeLeftUsesWholeWords() {
        #expect(FlightProgressArcLogic.timeLeftText(5_100, width: .wide, locale: english) == "1 hour, 25 minutes")
    }
}
