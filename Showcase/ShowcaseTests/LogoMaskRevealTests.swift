// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct LogoMaskRevealTests {
    @Test func squareLogoReachesTheCornersOfTheScreen() {
        let scale = LogoMaskRevealLogic.coverScale(logo: CGSize(width: 100, height: 100), in: CGSize(width: 300, height: 400))

        #expect(scale == 5)
    }

    @Test func wideLogoIsMeasuredByItsShorterSide() {
        let scale = LogoMaskRevealLogic.coverScale(logo: CGSize(width: 200, height: 50), in: CGSize(width: 300, height: 400))

        #expect(scale == 10)
    }

    @Test func emptyLogoKeepsItsSize() {
        #expect(LogoMaskRevealLogic.coverScale(logo: .zero, in: CGSize(width: 402, height: 874)) == 1)
    }

    @Test func logoLargerThanTheScreenNeverShrinksToCover() {
        #expect(LogoMaskRevealLogic.coverScale(logo: CGSize(width: 2000, height: 2000), in: CGSize(width: 402, height: 874)) == 1)
    }

    @Test(arguments: [CGSize(width: 402, height: 874), CGSize(width: 1032, height: 1376), CGSize(width: 874, height: 402)])
    func scaledLogoCircleContainsEveryCorner(screen: CGSize) {
        let logo = CGSize(width: 120, height: 120)
        let scale = LogoMaskRevealLogic.coverScale(logo: logo, in: screen)
        let radius = logo.width * scale / 2

        #expect(hypot(screen.width / 2, screen.height / 2) <= radius + 0.001)
    }

    @Test(arguments: [UnitPoint(x: 0.4, y: 0.64), UnitPoint(x: 0.57, y: 0.54), .topLeading, .bottomTrailing])
    func solidCircleAroundAnOffCenterAnchorReachesEveryCorner(anchor: UnitPoint) {
        let logo = CGSize(width: 120, height: 120)
        let screen = CGSize(width: 402, height: 874)
        let solidRadius: CGFloat = 0.12

        let scale = LogoMaskRevealLogic.coverScale(logo: logo, in: screen, anchor: anchor, solidRadius: solidRadius)

        let x = screen.width / 2 + (anchor.x - 0.5) * logo.width
        let y = screen.height / 2 + (anchor.y - 0.5) * logo.height
        let radius = logo.width * solidRadius * scale
        let corners = [CGPoint.zero, CGPoint(x: screen.width, y: 0), CGPoint(x: 0, y: screen.height), CGPoint(x: screen.width, y: screen.height)]
        for corner in corners {
            #expect(hypot(corner.x - x, corner.y - y) <= radius + 0.001)
        }
        #expect(corners.contains { hypot($0.x - x, $0.y - y) >= radius - 0.001 })
    }

    @Test func thinnerSolidAreaNeedsALargerScale() {
        let logo = CGSize(width: 120, height: 120)
        let screen = CGSize(width: 402, height: 874)

        let solid = LogoMaskRevealLogic.coverScale(logo: logo, in: screen)
        let thin = LogoMaskRevealLogic.coverScale(logo: logo, in: screen, solidRadius: 0.1)

        #expect(thin == solid * 5)
    }

    @Test func fullTimelinePulsesShrinksAndExpandsInOrder() {
        #expect(LogoMaskRevealLogic.timeline(reduceMotion: false) == [.covered, .swell, .shrink, .expand, .revealed])
    }

    @Test func reduceMotionOnlyFadesTheCover() {
        #expect(LogoMaskRevealLogic.timeline(reduceMotion: true) == [.covered, .revealed])
    }

    @Test func logoPulsesAboveItsSizeThenDipsBelowItBeforeGrowing() {
        let full: CGFloat = 40

        let scales = LogoMaskRevealLogic.timeline(reduceMotion: false).map { $0.logoScale(full: full) }

        #expect(scales[0] == 1)
        #expect(scales[1] > 1)
        #expect(scales[2] < 1)
        #expect(scales[3] == full)
        #expect(scales[4] == full)
    }

    @Test func logoTurnsIntoAWindowWhenItStartsToGrow() {
        let solid = LogoMaskRevealPhase.allCases.filter(\.showsSolidLogo)

        #expect(solid == [.covered, .swell, .shrink])
    }

    @Test func contentSettlesToItsRealSizeAsTheWindowOpens() {
        #expect(LogoMaskRevealPhase.shrink.contentScale > 1)
        #expect(LogoMaskRevealPhase.expand.contentScale == 1)
        #expect(LogoMaskRevealPhase.revealed.contentScale == 1)
    }

    @Test(arguments: LogoMaskRevealPhase.allCases)
    func everyPhaseTakesSomeTime(phase: LogoMaskRevealPhase) {
        #expect(phase.duration > 0)
    }
}
