// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct ScrollTiltHeroTests {
    private func pose(scrolled: Double, distance: Double = 300, reduceMotion: Bool = false) -> ScrollTiltHeroPose {
        ScrollTiltHeroLogic.pose(scrolled: scrolled, distance: distance, startTilt: 24, startScale: 0.8, reduceMotion: reduceMotion)
    }

    @Test func startsTiltedBackAndSmaller() {
        let start = pose(scrolled: 0)

        #expect(start.tilt == 24)
        #expect(start.scale == 0.8)
        #expect(start.headlineOffset == 0)
        #expect(start.headlineOpacity == 1)
    }

    @Test func endsFlatAtFullSizeAfterTheDistance() {
        let end = pose(scrolled: 300)

        #expect(end.tilt == 0)
        #expect(end.scale == 1)
        #expect(end.headlineOffset < 0)
        #expect(end.headlineOpacity < 1)
    }

    @Test func isHalfwayInTheMiddleOfTheDistance() {
        let middle = pose(scrolled: 150)

        #expect(middle.tilt == 12)
        #expect(abs(middle.scale - 0.9) < 0.000_1)
    }

    @Test func theBounceAtTheTopKeepsTheStartingPose() {
        #expect(pose(scrolled: -120) == pose(scrolled: 0))
    }

    @Test func scrollingPastTheDistanceKeepsTheFinalPose() {
        #expect(pose(scrolled: 2_000) == pose(scrolled: 300))
    }

    @Test func aDistanceOfZeroIsAlreadyFlat() {
        #expect(ScrollTiltHeroLogic.progress(scrolled: 0, distance: 0) == 1)
        #expect(pose(scrolled: 0, distance: 0).tilt == 0)
    }

    @Test func eachValueMovesOneWayAsThePageScrolls() {
        let poses = stride(from: -50.0, through: 400, by: 10).map { pose(scrolled: $0) }

        for (earlier, later) in zip(poses, poses.dropFirst()) {
            #expect(later.tilt <= earlier.tilt)
            #expect(later.scale >= earlier.scale)
            #expect(later.headlineOffset <= earlier.headlineOffset)
            #expect(later.headlineOpacity <= earlier.headlineOpacity)
            #expect(later.shadowOpacity <= earlier.shadowOpacity)
            #expect(later.shadowOffset <= earlier.shadowOffset)
        }
    }

    @Test func aStartingScaleOutsideZeroToOneIsClamped() {
        let start = ScrollTiltHeroLogic.pose(scrolled: 0, distance: 300, startTilt: 24, startScale: 1.4)

        #expect(start.scale == 1)
    }

    @Test(arguments: [-80.0, 0, 120, 600])
    func reduceMotionIsFlatAndStillAtAnyScroll(scrolled: Double) {
        let still = pose(scrolled: scrolled, reduceMotion: true)

        #expect(still.tilt == 0)
        #expect(still.scale == 1)
        #expect(still.headlineOffset == 0)
        #expect(still.headlineOpacity == 1)
    }
}
