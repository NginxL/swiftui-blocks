// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct QRCodeCardTests {
    @Test func encodesNormalText() throws {
        let image = try #require(QRCodeCardLogic.image(for: "https://example.com/alex", correctionLevel: "M", quietZone: 0))

        #expect(image.width == image.height)
        #expect(image.width >= 21)
    }

    @Test func returnsNothingForEmptyText() {
        #expect(QRCodeCardLogic.image(for: "", correctionLevel: "M", quietZone: 4) == nil)
    }

    @Test func returnsNothingForTextBeyondTheCapacity() {
        let text = String(repeating: "x", count: 3000)

        #expect(QRCodeCardLogic.image(for: text, correctionLevel: "M", quietZone: 4) == nil)
    }

    @Test func aBadgeLowersTheCapacity() {
        let text = String(repeating: "x", count: 2000)

        #expect(QRCodeCardLogic.image(for: text, correctionLevel: QRCodeCardLogic.correctionLevel(hasBadge: false), quietZone: 4) != nil)
        #expect(QRCodeCardLogic.image(for: text, correctionLevel: QRCodeCardLogic.correctionLevel(hasBadge: true), quietZone: 4) == nil)
    }

    @Test func usesHighCorrectionOnlyWithABadge() {
        #expect(QRCodeCardLogic.correctionLevel(hasBadge: true) == "H")
        #expect(QRCodeCardLogic.correctionLevel(hasBadge: false) == "M")
    }

    @Test(arguments: [0, 1, 4])
    func addsTheQuietZoneInModulesOnEachSide(quietZone: Int) throws {
        let image = try #require(QRCodeCardLogic.image(for: "A", correctionLevel: "M", quietZone: quietZone))

        #expect(image.width == 21 + 2 * quietZone)
    }

    @Test func theDefaultCardKeepsItsQuietZoneUntouched() {
        #expect(QRCodeCardLogic.codeInset(side: 250, modules: 25, quietZone: 4, cornerRadius: 24) == CGFloat(0))
    }

    @Test(arguments: [(0, CGFloat(24)), (1, CGFloat(24)), (2, CGFloat(24)), (0, CGFloat(40)), (0, CGFloat(60)), (4, CGFloat(1000))])
    func theRoundedCornersNeverCutTheCode(quietZone: Int, cornerRadius: CGFloat) {
        let side: CGFloat = 250
        let modules = 25
        let inset = QRCodeCardLogic.codeInset(side: side, modules: modules, quietZone: quietZone, cornerRadius: cornerRadius)
        let edge = inset + CGFloat(quietZone) * (side - 2 * inset) / CGFloat(modules + 2 * quietZone) + 0.01
        let plate = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .path(in: CGRect(x: 0, y: 0, width: side, height: side))
        let border = stride(from: CGFloat(0), through: side / 2, by: 0.25).flatMap { offset in
            [CGPoint(x: edge + offset, y: edge), CGPoint(x: edge, y: edge + offset)]
        }

        #expect(inset >= 0)
        #expect(border.allSatisfy { plate.contains($0) })
    }
}
