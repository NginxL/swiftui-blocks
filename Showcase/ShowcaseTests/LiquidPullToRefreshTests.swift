// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct LiquidPullToRefreshTests {
    private typealias Logic = LiquidPullToRefreshLogic

    // MARK: - Pull distance

    @Test func restingUnderAnInsetIsNotAPull() {
        #expect(Logic.pullDistance(contentOffsetY: -59, topInset: 59) == 0)
        #expect(Logic.pullDistance(contentOffsetY: -99, topInset: 59) == 40)
        #expect(Logic.pullDistance(contentOffsetY: 300, topInset: 59) == 0)
    }

    @Test(arguments: [(CGFloat(0), CGFloat(0)), (50, 0.5), (100, 1), (400, 1), (-10, 0)])
    func progressIsAClampedFraction(pull: CGFloat, expected: CGFloat) {
        #expect(Logic.progress(pull: pull, threshold: 100) == expected)
    }

    @Test(arguments: [CGFloat(0), -20])
    func anInvalidThresholdDoesNotDivideByZero(threshold: CGFloat) {
        #expect(Logic.progress(pull: 0, threshold: threshold) == 0)
        #expect(Logic.progress(pull: 10, threshold: threshold) == 1)
    }

    // MARK: - Shape

    @Test func theNeckThinsContinuouslyUpToTheThreshold() {
        let necks = stride(from: CGFloat(0), through: 100, by: 1).map {
            Logic.drop(pull: $0, threshold: 100, radius: 15).neckHalfWidth
        }

        for (narrower, wider) in zip(necks.dropFirst(), necks) {
            #expect(narrower < wider)
            #expect(wider - narrower < 0.5)
        }
    }

    @Test func theNeckStaysNarrowerThanTheHead() {
        for pull in stride(from: CGFloat(0), through: 200, by: 10) {
            let drop = Logic.drop(pull: pull, threshold: 100, radius: 15)

            #expect(drop.neckHalfWidth < drop.headRadius)
        }
    }

    @Test func pullingPastTheThresholdKeepsTheThinnestNeck() {
        let atThreshold = Logic.drop(pull: 100, threshold: 100, radius: 15)
        let beyond = Logic.drop(pull: 180, threshold: 100, radius: 15)

        #expect(beyond.neckHalfWidth == atThreshold.neckHalfWidth)
        #expect(beyond.headCenterY > atThreshold.headCenterY)
    }

    @Test func theHeadHangsInsideThePull() {
        let drop = Logic.drop(pull: 100, threshold: 100, radius: 15)

        #expect(drop.headCenterY + drop.headRadius < 100)
        #expect(drop.neckY > 0)
        #expect(drop.neckY < drop.headCenterY - drop.headRadius)
    }

    @Test func theRingRestsCenteredInTheHeldSpace() {
        let hold = Logic.holdHeight(radius: 15)
        let drop = Logic.drop(pull: hold, threshold: 100, radius: 15)

        #expect(drop.headCenterY == hold / 2)
    }

    @Test func aFinishedRingMeltsBackAboveTheEdge() {
        let pose = Logic.pose(for: .finishing)
        let pull = Logic.drawnPull(live: 0, holdHeight: 54, pose: pose)
        let drop = Logic.drop(pull: pull, threshold: 100, radius: 15)

        #expect(drop.headCenterY + drop.headRadius <= 0)
    }

    @Test func theDropComesOffOnlyOnceArmed() {
        #expect(Logic.pose(for: .pulling).separation == 0)
        #expect(Logic.pose(for: .armed).separation == 1)
        #expect(Logic.pose(for: .armed).ring == 0)
        #expect(Logic.pose(for: .refreshing).ring == 1)
    }

    // MARK: - State machine

    @Test func aPullBelowTheThresholdIsPulling() {
        #expect(Logic.next(.idle, on: .pulled(40, isTouching: true), threshold: 100) == .pulling)
        #expect(Logic.next(.pulling, on: .pulled(0, isTouching: true), threshold: 100) == .idle)
    }

    @Test func reachingTheThresholdArms() {
        #expect(Logic.next(.pulling, on: .pulled(100, isTouching: true), threshold: 100) == .armed)
        #expect(Logic.next(.armed, on: .pulled(60, isTouching: true), threshold: 100) == .armed)
        #expect(Logic.next(.armed, on: .pulled(0, isTouching: true), threshold: 100) == .idle)
    }

    @Test func releasingRefreshesOnlyWhenArmed() {
        #expect(Logic.next(.armed, on: .released, threshold: 100) == .refreshing)
        #expect(Logic.next(.pulling, on: .released, threshold: 100) == .idle)
        #expect(Logic.next(.idle, on: .released, threshold: 100) == .idle)
    }

    @Test func theBounceBackAfterAReleaseIsNotAPull() {
        #expect(Logic.next(.idle, on: .pulled(80, isTouching: false), threshold: 100) == .idle)
        #expect(Logic.next(.idle, on: .pulled(140, isTouching: false), threshold: 100) == .idle)
    }

    @Test(arguments: [
        LiquidPullToRefreshEvent.pulled(160, isTouching: true),
        .pulled(0, isTouching: false),
        .released,
        .requested,
        .settled,
    ])
    func aSecondPullWhileRefreshingDoesNothing(event: LiquidPullToRefreshEvent) {
        #expect(Logic.next(.refreshing, on: event, threshold: 100) == .refreshing)
    }

    @Test(arguments: [
        LiquidPullToRefreshEvent.pulled(160, isTouching: true),
        .released,
        .requested,
        .finished,
    ])
    func nothingRestartsWhileFinishing(event: LiquidPullToRefreshEvent) {
        #expect(Logic.next(.finishing, on: event, threshold: 100) == .finishing)
    }

    @Test func aRefreshFinishesThenSettles() {
        #expect(Logic.next(.refreshing, on: .finished, threshold: 100) == .finishing)
        #expect(Logic.next(.finishing, on: .settled, threshold: 100) == .idle)
    }

    @Test(arguments: [LiquidPullToRefreshPhase.idle, .pulling, .armed])
    func voiceOverCanRequestARefresh(phase: LiquidPullToRefreshPhase) {
        #expect(Logic.next(phase, on: .requested, threshold: 100) == .refreshing)
    }
}
