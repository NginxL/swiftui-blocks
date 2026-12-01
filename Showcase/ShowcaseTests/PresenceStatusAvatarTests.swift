// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct PresenceStatusAvatarTests {
    @Test(arguments: [CGFloat(40), 64, 120])
    func dotGrowsInProportionToTheAvatar(size: CGFloat) {
        let diameter = PresenceStatusAvatarLogic.dotDiameter(size: size)

        #expect(abs(diameter - size * 0.28) < 0.001)
        #expect(PresenceStatusAvatarLogic.ringWidth(size: size) < diameter / 4)
    }

    @Test func aZeroOrNegativeSizeHasNoDot() {
        #expect(PresenceStatusAvatarLogic.dotDiameter(size: 0) == 0)
        #expect(PresenceStatusAvatarLogic.dotDiameter(size: -20) == 0)
        #expect(PresenceStatusAvatarLogic.dotCenter(size: -20, shape: .circle) == .zero)
    }

    @Test func onACircleTheDotSitsOnTheOutlineAtTheBottomTrailingDiagonal() {
        let size: CGFloat = 100

        let center = PresenceStatusAvatarLogic.dotCenter(size: size, shape: .circle)

        #expect(center.x == center.y)
        #expect(abs(hypot(center.x - size / 2, center.y - size / 2) - size / 2) < 0.001)
    }

    @Test func onARoundedSquareTheDotMovesIntoTheCornerToStayInsideTheAvatar() {
        let size: CGFloat = 100
        let radius = PresenceStatusAvatarLogic.dotDiameter(size: size) / 2

        let center = PresenceStatusAvatarLogic.dotCenter(size: size, shape: .roundedSquare)

        #expect(center.x == center.y)
        #expect(abs(center.x - (size - radius)) < 0.001)
    }

    @Test(arguments: [PresenceStatusAvatarShape.circle, .roundedSquare])
    func theDotNeverHangsOutsideTheAvatar(shape: PresenceStatusAvatarShape) {
        let size: CGFloat = 80
        let radius = PresenceStatusAvatarLogic.dotDiameter(size: size) / 2

        let center = PresenceStatusAvatarLogic.dotCenter(size: size, shape: shape)

        #expect(center.x + radius <= size)
        #expect(center.y + radius <= size)
    }

    @Test func aRoundedSquareHasSmallerCornersThanACircle() {
        let circle = PresenceStatusAvatarLogic.cornerRadius(size: 60, shape: .circle)
        let square = PresenceStatusAvatarLogic.cornerRadius(size: 60, shape: .roundedSquare)

        #expect(circle == 30)
        #expect(square > 0 && square < circle)
    }

    @Test func eachStatusHasItsOwnTitle() {
        let titles = PresenceStatusAvatarStatus.allCases.map { String(localized: $0.title) }

        #expect(titles == ["Online", "Away", "Busy", "Offline"])
    }

    @Test func onlyOnlinePulses() {
        let pulsing = PresenceStatusAvatarStatus.allCases.filter(\.pulses)

        #expect(pulsing == [.online])
    }
}
