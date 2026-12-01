// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct GeneratedAvatarTests {
    // MARK: - Initials

    @Test(arguments: [
        ("Ada Lovelace", ["A", "L"]),
        ("grace hopper", ["G", "H"]),
        ("Maria de la Cruz", ["M", "C"]),
        ("Madonna", ["M"]),
        ("  Jean-Luc   Picard  ", ["J", "P"]),
        ("(Bob) Smith", ["B", "S"]),
        ("@ana", ["A"]),
        ("user_8f3a", ["U"]),
        ("élodie durand", ["É", "D"]),
        ("ßara", ["ß"]),
        ("王小明", ["王"]),
        ("山田 太郎", ["山", "太"]),
        ("محمد علي", ["م", "ع"]),
        ("김민준", ["김"]),
        ("42", ["4"]),
    ])
    func initialsTakeTheFirstAndLastWords(name: String, expected: [String]) {
        #expect(GeneratedAvatarLogic.initials(of: name) == expected)
    }

    @Test(arguments: [
        ("🦊 Fox", ["🦊"]),
        ("👩🏽‍💻", ["👩🏽‍💻"]),
        ("🇯🇵 Travel", ["🇯🇵"]),
        ("Ana 🌸", ["A"]),
        ("Ana 🌸 Ruiz", ["A", "R"]),
    ])
    func aLeadingEmojiStandsAloneAndALaterOneIsSkipped(name: String, expected: [String]) {
        #expect(GeneratedAvatarLogic.initials(of: name) == expected)
    }

    @Test(arguments: ["", "   ", "\n\t", "&&& ---"])
    func aNameWithoutLettersHasNoInitials(name: String) {
        #expect(GeneratedAvatarLogic.initials(of: name).isEmpty)
    }

    // MARK: - Hash

    @Test
    func theHashIsFNV1aOverUTF8() {
        #expect(GeneratedAvatarLogic.hash("") == 0xcbf2_9ce4_8422_2325)
        #expect(GeneratedAvatarLogic.hash("a") == 0xaf63_dc4c_8601_ec8c)
        #expect(GeneratedAvatarLogic.hash("Ada Lovelace") == 0xd7c4_33cf_2cf1_4e5e)
        #expect(GeneratedAvatarLogic.hash("ada@example.com") == 0x2668_11ad_9b55_c572)
    }

    @Test
    func canonicallyEqualNamesGetTheSameAvatar() {
        let composed = "Luc\u{ED}a"
        let decomposed = "Luci\u{301}a"

        #expect(composed == decomposed)
        #expect(Array(composed.utf8) != Array(decomposed.utf8))
        #expect(GeneratedAvatarLogic.hash(composed) == GeneratedAvatarLogic.hash(decomposed))
        #expect(GeneratedAvatarLogic.paletteIndex(for: composed, count: 10) == GeneratedAvatarLogic.paletteIndex(for: decomposed, count: 10))
        #expect(GeneratedAvatarLogic.identiconCells(for: composed) == GeneratedAvatarLogic.identiconCells(for: decomposed))
    }

    @Test
    func thePaletteIndexIsPinned() {
        #expect(GeneratedAvatarLogic.paletteIndex(for: "Ada Lovelace", count: 10) == 6)
        #expect(GeneratedAvatarLogic.paletteIndex(for: "ada@example.com", count: 10) == 8)
        #expect(GeneratedAvatarLogic.paletteIndex(for: "ada@example.com", count: 7) == 4)
        #expect(GeneratedAvatarLogic.paletteIndex(for: "user-1042", count: 7) == 0)
    }

    @Test(arguments: [0, -3])
    func anEmptyPaletteGivesIndexZero(count: Int) {
        #expect(GeneratedAvatarLogic.paletteIndex(for: "Ada Lovelace", count: count) == 0)
    }

    @Test
    func theColorComesFromThePaletteByHash() {
        let palette: [Color] = [.red, .orange, .yellow, .green, .mint, .teal, .cyan, .blue, .indigo, .purple]

        #expect(GeneratedAvatarLogic.color(for: "Ada Lovelace", in: palette) == .cyan)
        #expect(GeneratedAvatarLogic.color(for: "ada@example.com", in: palette) == .indigo)
        #expect(GeneratedAvatarLogic.color(for: "Ada Lovelace", in: []) == .gray)
        #expect(GeneratedAvatarLogic.defaultPalette.count == 10)
    }

    // MARK: - Identicon

    @Test
    func theIdenticonPatternIsPinned() {
        let pattern = GeneratedAvatarLogic.identiconCells(for: "Ada Lovelace").map { $0 ? "#" : "." }.joined()

        #expect(pattern == "##.##" + ".###." + "....." + ".#.#." + "..#..")
    }

    @Test(arguments: ["Ada Lovelace", "ada@example.com", "user-1042", "", "🦊", "王小明"])
    func theIdenticonIsMirroredAroundItsVerticalAxis(seed: String) {
        let cells = GeneratedAvatarLogic.identiconCells(for: seed)

        #expect(cells.count == 25)
        for row in 0..<5 {
            for column in 0..<5 {
                #expect(cells[row * 5 + column] == cells[row * 5 + 4 - column])
            }
        }
    }

    @Test
    func differentSeedsGiveDifferentIdenticons() {
        let patterns = Set((0..<50).map { GeneratedAvatarLogic.identiconCells(for: "user-\($0)") })

        #expect(patterns.count > 45)
    }

    // MARK: - Foreground

    @Test(arguments: [Color.white, .yellow, Color(red: 0.98, green: 0.78, blue: 0.25)])
    func aLightBackgroundGetsBlack(color: Color) {
        #expect(GeneratedAvatarContrastingForeground(background: color).resolve(in: EnvironmentValues()) == .black)
    }

    @Test(arguments: [Color.black, .blue, .indigo, Color(red: 0.36, green: 0.38, blue: 0.85)])
    func aDarkBackgroundGetsWhite(color: Color) {
        #expect(GeneratedAvatarContrastingForeground(background: color).resolve(in: EnvironmentValues()) == .white)
    }

    @Test(arguments: GeneratedAvatarLogic.defaultPalette.indices)
    func theDefaultPaletteKeepsItsInitialsReadable(index: Int) {
        let environment = EnvironmentValues()
        let color = GeneratedAvatarLogic.defaultPalette[index]
        let foreground = GeneratedAvatarContrastingForeground(background: color).resolve(in: environment).resolve(in: environment)
        let ends = GeneratedAvatarLogic.gradientColors(for: color).map { $0.resolve(in: environment) }

        #expect(contrastRatio(foreground, color.resolve(in: environment)) >= 4.5)
        for end in ends {
            #expect(contrastRatio(foreground, end) >= 3)
        }
    }

    @Test
    func theDefaultPaletteHasLightColorsForBlackText() {
        let blacks = GeneratedAvatarLogic.defaultPalette.filter {
            GeneratedAvatarContrastingForeground(background: $0).resolve(in: EnvironmentValues()) == .black
        }

        #expect(blacks.count == 2)
    }

    private func contrastRatio(_ first: Color.Resolved, _ second: Color.Resolved) -> Double {
        let luminance = { (color: Color.Resolved) in
            Double(0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue)
        }
        let a = luminance(first)
        let b = luminance(second)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}
