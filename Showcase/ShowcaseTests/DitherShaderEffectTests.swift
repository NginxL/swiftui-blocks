// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct DitherShaderEffectTests {
    @Test func theAmountIsClampedBetweenZeroAndOne() {
        #expect(DitherShaderEffectLogic.amount(0.4) == 0.4)
        #expect(DitherShaderEffectLogic.amount(3) == 1)
        #expect(DitherShaderEffectLogic.amount(-1) == 0)
        #expect(DitherShaderEffectLogic.amount(.nan) == 0)
    }

    @Test func pixelsAreAtLeastOnePointAndAtMostTheLimit() {
        #expect(DitherShaderEffectLogic.pixelSize(6) == 6)
        #expect(DitherShaderEffectLogic.pixelSize(0.2) == 1)
        #expect(DitherShaderEffectLogic.pixelSize(500) == DitherShaderEffectLogic.maximumPixelSize)
        #expect(DitherShaderEffectLogic.pixelSize(.infinity) == 1)
    }

    @Test func levelsStayBetweenTwoAndTheLimit() {
        #expect(DitherShaderEffectLogic.levels(4) == 4)
        #expect(DitherShaderEffectLogic.levels(1) == 2)
        #expect(DitherShaderEffectLogic.levels(-3) == 2)
        #expect(DitherShaderEffectLogic.levels(99) == DitherShaderEffectLogic.maximumLevels)
    }

    @Test func theMatrixSpreadsSixteenDifferentThresholdsEvenly() {
        let thresholds = (0..<4).flatMap { row in (0..<4).map { column in DitherShaderEffectLogic.threshold(column: column, row: row, shift: 0) } }
        let sorted: [Double] = thresholds.sorted()
        let even: [Double] = (0..<16).map { (Double($0) + 0.5) / 16 }

        #expect(sorted == even)
    }

    @Test func theMatrixRepeatsEveryFourDots() {
        #expect(DitherShaderEffectLogic.threshold(column: 5, row: 9, shift: 0) == DitherShaderEffectLogic.threshold(column: 1, row: 1, shift: 0))
        #expect(DitherShaderEffectLogic.threshold(column: -1, row: -2, shift: 0) == DitherShaderEffectLogic.threshold(column: 3, row: 2, shift: 0))
    }

    @Test func aShiftSlidesTheMatrixAlongTheRowsAndThenDown() {
        #expect(DitherShaderEffectLogic.threshold(column: 0, row: 0, shift: 1) == DitherShaderEffectLogic.threshold(column: 1, row: 0, shift: 0))
        #expect(DitherShaderEffectLogic.threshold(column: 0, row: 0, shift: 6) == DitherShaderEffectLogic.threshold(column: 2, row: 1, shift: 0))
        #expect(DitherShaderEffectLogic.offset(shift: 16) == (0, 0))
        #expect(DitherShaderEffectLogic.offset(shift: -1) == (3, 3))
    }

    @Test func aQuarterGreyLightsAQuarterOfTheDotsAtEveryShift() {
        for shift in [0, 3, 7, 15] {
            let lit = (0..<4).flatMap { row in (0..<4).map { column in
                DitherShaderEffectLogic.level(of: 0.25, levels: 2, threshold: DitherShaderEffectLogic.threshold(column: column, row: row, shift: shift))
            } }.filter { $0 == 1 }

            #expect(lit.count == 4)
        }
    }

    @Test func blackAndWhiteSurviveEveryThreshold() {
        for step in 0..<16 {
            let threshold = (Double(step) + 0.5) / 16

            #expect(DitherShaderEffectLogic.level(of: 0, levels: 4, threshold: threshold) == 0)
            #expect(DitherShaderEffectLogic.level(of: 1, levels: 4, threshold: threshold) == 1)
        }
    }

    @Test func aColorBetweenTwoLevelsTakesOneOfThem() {
        let low = DitherShaderEffectLogic.level(of: 0.5, levels: 4, threshold: 0.1)
        let high = DitherShaderEffectLogic.level(of: 0.5, levels: 4, threshold: 0.9)
        let oneThird: Double = 1.0 / 3
        let twoThirds: Double = 2.0 / 3

        #expect(low == oneThird)
        #expect(high == twoThirds)
    }

    @Test func theShimmerTakesOneOfSixteenPlacesAndWraps() {
        let period = DitherShaderEffectLogic.shimmerPeriod

        #expect(DitherShaderEffectLogic.shift(time: period * 0.3, reduceMotion: false) == 4)
        #expect(DitherShaderEffectLogic.shift(time: period * 0.99, reduceMotion: false) == 15)
        #expect(DitherShaderEffectLogic.shift(time: period * 3.25, reduceMotion: false) == 4)
        #expect(DitherShaderEffectLogic.shift(time: -period * 0.25, reduceMotion: false) == 12)
    }

    @Test func theShimmerStandsStillUnderReduceMotion() {
        #expect(DitherShaderEffectLogic.shift(time: DitherShaderEffectLogic.shimmerPeriod * 0.5, reduceMotion: true) == 0)
        #expect(DitherShaderEffectLogic.shift(time: .nan, reduceMotion: false) == 0)
    }

    @Test func theShaderCompilesAsALayerEffect() async throws {
        let shader = DitherShaderEffectLogic.shader(
            amount: 1,
            palette: .oneBit(dark: .black, light: .white),
            pixelSize: 4,
            shift: 0,
            bounds: CGSize(width: 300, height: 200)
        )

        try await shader.compile(as: .layerEffect)
    }

    @MainActor @Test func bigDotsDoNotDrawPastTheTrailingAndBottomEdges() throws {
        let view = Color.white
            .frame(width: 100, height: 100)
            .ditherShaderEffect(1, palette: .oneBit(dark: .black, light: .red), pixelSize: 64)
            .frame(width: 200, height: 200, alignment: .topLeading)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        let context = try #require(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))

        context.draw(image, in: CGRect(x: -110, y: -(Double(image.height) - 110 - 1), width: Double(image.width), height: Double(image.height)))
        let pixels = try #require(context.data?.assumingMemoryBound(to: UInt8.self))

        #expect(pixels[3] == 0)
    }

    @Test func theShaderCompilesWithLevelsPerChannel() async throws {
        let shader = DitherShaderEffectLogic.shader(amount: 0.5, palette: .levels(4), pixelSize: 1, shift: 9, bounds: CGSize(width: 120, height: 80))

        try await shader.compile(as: .layerEffect)
    }
}
