// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct ColorWheelPickerTests {
    private static let sixths: [(Double, ColorWheelPickerRGB)] = [
        (0, ColorWheelPickerRGB(red: 1, green: 0, blue: 0)),
        (1.0 / 6, ColorWheelPickerRGB(red: 1, green: 1, blue: 0)),
        (1.0 / 3, ColorWheelPickerRGB(red: 0, green: 1, blue: 0)),
        (0.5, ColorWheelPickerRGB(red: 0, green: 1, blue: 1)),
        (2.0 / 3, ColorWheelPickerRGB(red: 0, green: 0, blue: 1)),
        (5.0 / 6, ColorWheelPickerRGB(red: 1, green: 0, blue: 1)),
    ]

    private func isClose(_ a: Double, _ b: Double) -> Bool {
        abs(a - b) < 0.000_1
    }

    private func isClose(_ a: ColorWheelPickerRGB, _ b: ColorWheelPickerRGB) -> Bool {
        isClose(a.red, b.red) && isClose(a.green, b.green) && isClose(a.blue, b.blue)
    }

    private func isClose(_ a: ColorWheelPickerHSB, _ b: ColorWheelPickerHSB) -> Bool {
        isClose(a.hue, b.hue) && isClose(a.saturation, b.saturation) && isClose(a.brightness, b.brightness)
    }

    // MARK: - The wheel

    @Test func theRightEdgeOfTheWheelIsRedAtFullSaturation() {
        let result = ColorWheelPickerLogic.hueAndSaturation(at: CGPoint(x: 100, y: 0), radius: 100, keepingHue: 0.5)

        #expect(isClose(result.hue, 0))
        #expect(isClose(result.saturation, 1))
    }

    @Test func theHueGrowsClockwiseOnScreen() {
        let below = ColorWheelPickerLogic.hueAndSaturation(at: CGPoint(x: 0, y: 100), radius: 100, keepingHue: 0)
        let left = ColorWheelPickerLogic.hueAndSaturation(at: CGPoint(x: -50, y: 0), radius: 100, keepingHue: 0)
        let above = ColorWheelPickerLogic.hueAndSaturation(at: CGPoint(x: 0, y: -25), radius: 100, keepingHue: 0)

        #expect(isClose(below.hue, 0.25))
        #expect(isClose(left.hue, 0.5))
        #expect(isClose(left.saturation, 0.5))
        #expect(isClose(above.hue, 0.75))
        #expect(isClose(above.saturation, 0.25))
    }

    @Test func aPointPastTheRimStaysOnTheRim() {
        let right = ColorWheelPickerLogic.hueAndSaturation(at: CGPoint(x: 340, y: 0), radius: 100, keepingHue: 0)
        let above = ColorWheelPickerLogic.hueAndSaturation(at: CGPoint(x: 0, y: -250), radius: 100, keepingHue: 0)

        #expect(isClose(right.saturation, 1))
        #expect(isClose(above.hue, 0.75))
        #expect(isClose(above.saturation, 1))
    }

    @Test func theCenterKeepsTheHueItHad() {
        let center = ColorWheelPickerLogic.hueAndSaturation(at: .zero, radius: 100, keepingHue: 0.4)
        let noWheel = ColorWheelPickerLogic.hueAndSaturation(at: CGPoint(x: 10, y: 10), radius: 0, keepingHue: 0.4)

        #expect(center.hue == 0.4)
        #expect(center.saturation == 0)
        #expect(noWheel.hue == 0.4)
        #expect(noWheel.saturation == 0)
    }

    @Test(arguments: [(0.0, 1.0), (0.1, 0.3), (0.33, 0.8), (0.5, 0.5), (0.75, 1.0), (0.97, 0.05)])
    func aHueAndSaturationBecomeAPointAndBack(hue: Double, saturation: Double) {
        let point = ColorWheelPickerLogic.offset(hue: hue, saturation: saturation, radius: 120)

        let result = ColorWheelPickerLogic.hueAndSaturation(at: point, radius: 120, keepingHue: 0)

        #expect(isClose(result.hue, hue))
        #expect(isClose(result.saturation, saturation))
    }

    @Test func theThumbNeverLeavesTheWheel() {
        let point = ColorWheelPickerLogic.offset(hue: 0.25, saturation: 3, radius: 100)

        #expect(isClose(point.x, 0))
        #expect(isClose(point.y, 100))
    }

    @Test func theHueWrapsAroundTheWheel() {
        #expect(isClose(ColorWheelPickerLogic.wrapped(1.25), 0.25))
        #expect(isClose(ColorWheelPickerLogic.wrapped(-0.25), 0.75))
        #expect(ColorWheelPickerLogic.wrapped(1) == 0)
        #expect(ColorWheelPickerLogic.wrapped(.nan) == 0)
    }

    // MARK: - The brightness track

    @Test func theBrightnessFollowsTheTrackBetweenTheThumbStops() {
        #expect(ColorWheelPickerLogic.fraction(along: 15, length: 330, inset: 15) == 0)
        #expect(ColorWheelPickerLogic.fraction(along: 165, length: 330, inset: 15) == 0.5)
        #expect(ColorWheelPickerLogic.fraction(along: 315, length: 330, inset: 15) == 1)
        #expect(ColorWheelPickerLogic.fraction(along: -40, length: 330, inset: 15) == 0)
        #expect(ColorWheelPickerLogic.fraction(along: 900, length: 330, inset: 15) == 1)
        #expect(ColorWheelPickerLogic.fraction(along: 10, length: 20, inset: 15) == 0)
    }

    // MARK: - VoiceOver

    @Test func theHueStepsFiveDegreesAndWraps() {
        let red = ColorWheelPickerHSB(hue: 0, saturation: 1, brightness: 1)

        let back = ColorWheelPickerLogic.adjusted(red, .hue, steps: -1)
        let forward = ColorWheelPickerLogic.adjusted(back, .hue, steps: 2)

        #expect(isClose(back.hue * 360, 355))
        #expect(isClose(forward.hue * 360, 5))
    }

    @Test func saturationAndBrightnessStepFivePercentAndStopAtTheEnds() {
        let color = ColorWheelPickerHSB(hue: 0.5, saturation: 0.98, brightness: 0.03)

        let paler = ColorWheelPickerLogic.adjusted(color, .saturation, steps: -1)
        let fuller = ColorWheelPickerLogic.adjusted(color, .saturation, steps: 1)
        let darker = ColorWheelPickerLogic.adjusted(color, .brightness, steps: -1)

        #expect(isClose(paler.saturation, 0.93))
        #expect(fuller.saturation == 1)
        #expect(darker.brightness == 0)
        #expect(darker.hue == 0.5)
    }

    // MARK: - RGB and HSB

    @Test(arguments: sixths)
    func eachSixthOfTheWheelIsAPrimaryOrASecondary(hue: Double, rgb: ColorWheelPickerRGB) {
        #expect(isClose(ColorWheelPickerLogic.rgb(ColorWheelPickerHSB(hue: hue, saturation: 1, brightness: 1)), rgb))
    }

    @Test func saturationMixesWithWhiteAndBrightnessWithBlack() {
        let pale = ColorWheelPickerLogic.rgb(ColorWheelPickerHSB(hue: 0, saturation: 0.5, brightness: 1))
        let dark = ColorWheelPickerLogic.rgb(ColorWheelPickerHSB(hue: 0, saturation: 1, brightness: 0.5))

        #expect(isClose(pale, ColorWheelPickerRGB(red: 1, green: 0.5, blue: 0.5)))
        #expect(isClose(dark, ColorWheelPickerRGB(red: 0.5, green: 0, blue: 0)))
    }

    @Test func aColorGivesItsHueSaturationAndBrightness() {
        let previous = ColorWheelPickerHSB(hue: 0.9, saturation: 0.9, brightness: 0.9)

        let orange = ColorWheelPickerLogic.hsb(ColorWheelPickerRGB(red: 1, green: 0.5, blue: 0), keeping: previous)
        let navy = ColorWheelPickerLogic.hsb(ColorWheelPickerRGB(red: 0, green: 0, blue: 0.5), keeping: previous)

        #expect(isClose(orange, ColorWheelPickerHSB(hue: 1.0 / 12, saturation: 1, brightness: 1)))
        #expect(isClose(navy, ColorWheelPickerHSB(hue: 2.0 / 3, saturation: 1, brightness: 0.5)))
    }

    @Test func grayKeepsTheHueAndBlackKeepsTheSaturationToo() {
        let previous = ColorWheelPickerHSB(hue: 0.3, saturation: 0.7, brightness: 0.9)

        let gray = ColorWheelPickerLogic.hsb(ColorWheelPickerRGB(red: 0.4, green: 0.4, blue: 0.4), keeping: previous)
        let black = ColorWheelPickerLogic.hsb(ColorWheelPickerRGB(red: 0, green: 0, blue: 0), keeping: previous)

        #expect(isClose(gray, ColorWheelPickerHSB(hue: 0.3, saturation: 0, brightness: 0.4)))
        #expect(isClose(black, ColorWheelPickerHSB(hue: 0.3, saturation: 0.7, brightness: 0)))
    }

    @Test func aColorFromAWiderGamutIsKeptInsideSRGB() {
        let previous = ColorWheelPickerHSB(hue: 0, saturation: 0, brightness: 1)

        let result = ColorWheelPickerLogic.hsb(ColorWheelPickerRGB(red: 1.2, green: -0.1, blue: 0), keeping: previous)

        #expect(isClose(result, ColorWheelPickerHSB(hue: 0, saturation: 1, brightness: 1)))
    }

    @Test(arguments: [
        ColorWheelPickerHSB(hue: 0.58, saturation: 0.7, brightness: 0.95),
        ColorWheelPickerHSB(hue: 0.02, saturation: 0.15, brightness: 0.4),
        ColorWheelPickerHSB(hue: 0.33, saturation: 1, brightness: 0.6),
        ColorWheelPickerHSB(hue: 0.99, saturation: 0.5, brightness: 1),
        ColorWheelPickerHSB(hue: 0.71, saturation: 0.33, brightness: 0.2),
    ])
    func aColorSurvivesTheRoundTrip(hsb: ColorWheelPickerHSB) {
        let back = ColorWheelPickerLogic.hsb(ColorWheelPickerLogic.rgb(hsb), keeping: ColorWheelPickerHSB(hue: 0, saturation: 0, brightness: 0))

        #expect(isClose(back, hsb))
    }

    // MARK: - Hexadecimal

    @Test func theHexHasTwoCapitalDigitsPerChannel() {
        #expect(ColorWheelPickerLogic.hex(ColorWheelPickerRGB(red: 1, green: 0.5, blue: 0)) == "#FF8000")
        #expect(ColorWheelPickerLogic.hex(ColorWheelPickerRGB(red: 0, green: 0.04, blue: 0.2)) == "#000A33")
        #expect(ColorWheelPickerLogic.hex(ColorWheelPickerRGB(red: 1.3, green: -0.2, blue: 1)) == "#FF00FF")
    }

    @Test func aHexIsReadWithOrWithoutItsHashAndInShortForm() throws {
        let long = try #require(ColorWheelPickerLogic.rgb(hex: "#ff8000"))
        let bare = try #require(ColorWheelPickerLogic.rgb(hex: " FF8000\n"))
        let short = try #require(ColorWheelPickerLogic.rgb(hex: "#F80"))

        #expect(long.hex == "#FF8000")
        #expect(bare.hex == "#FF8000")
        #expect(short.hex == "#FF8800")
    }

    @Test(arguments: ["", "#", "#12", "#1234", "#GG0000", "#1234567", "+12345", "#12 345", "##123456"])
    func aTextThatIsNotAHexIsRejected(text: String) {
        #expect(ColorWheelPickerLogic.rgb(hex: text) == nil)
    }

    @Test(arguments: ["#000000", "#FFFFFF", "#4DA3FF", "#2D3142", "#F7D154", "#7F7F80"])
    func aHexSurvivesTheRoundTripThroughTheWheel(hex: String) throws {
        let rgb = try #require(ColorWheelPickerLogic.rgb(hex: hex))

        let hsb = ColorWheelPickerLogic.hsb(rgb, keeping: ColorWheelPickerHSB(hue: 0, saturation: 0, brightness: 0))

        #expect(hsb.rgb.hex == hex)
    }
}
