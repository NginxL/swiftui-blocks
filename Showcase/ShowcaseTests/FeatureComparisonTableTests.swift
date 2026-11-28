// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import Testing
@testable import Showcase

struct FeatureComparisonTableTests {
    @Test func booleanLiteralsBecomeACheckmarkOrADash() {
        let values: [FeatureComparisonTableValue] = [true, false, .text("1 TB")]

        #expect(FeatureComparisonTableLogic.value(at: 0, in: values) == .included)
        #expect(FeatureComparisonTableLogic.value(at: 1, in: values) == .excluded)
        #expect(FeatureComparisonTableLogic.value(at: 2, in: values) == .text("1 TB"))
    }

    @Test func aPlanWithoutAValueShowsADash() {
        let values: [FeatureComparisonTableValue] = [true]

        #expect(FeatureComparisonTableLogic.value(at: 2, in: values) == .excluded)
        #expect(FeatureComparisonTableLogic.value(at: -1, in: values) == .excluded)
    }

    @Test func spokenRowNamesTheFeatureThenEachPlan() {
        let sentence = FeatureComparisonTableLogic.spokenRow(
            feature: "Storage",
            plans: ["Free", "Plus", "Pro"],
            values: [false, true, .text("1 TB")]
        )

        #expect(sentence == "Storage: Free, Not included; Plus, Included; Pro, 1 TB")
    }

    @Test func spokenRowReadsAMissingValueAsNotIncluded() {
        let sentence = FeatureComparisonTableLogic.spokenRow(feature: "Themes", plans: ["Free", "Pro"], values: [true])

        #expect(sentence == "Themes: Free, Included; Pro, Not included")
    }

    @Test func planColumnsKeepTheirWidthWhenThereIsRoom() {
        let width = FeatureComparisonTableLogic.planColumnWidth(available: 370, planCount: 3, preferred: 80)

        #expect(width == CGFloat(80))
    }

    @Test func planColumnsLeaveRoomForTheFeatureNames() {
        let width = FeatureComparisonTableLogic.planColumnWidth(available: 370, planCount: 3, preferred: 180)

        #expect(width < CGFloat(180))
        #expect(370 - width * 3 >= CGFloat(370 * 0.3) - 0.001)
    }

    @Test func planColumnsShareTheWholeWidthWhenNamesSitAboveThem() {
        let width = FeatureComparisonTableLogic.planColumnWidth(available: 360, planCount: 3, preferred: 180, namesAbove: true)

        #expect(width == CGFloat(120))
    }

    @Test func planColumnsAreEmptyWithoutPlansOrRoom() {
        #expect(FeatureComparisonTableLogic.planColumnWidth(available: 370, planCount: 0, preferred: 80) == CGFloat(0))
        #expect(FeatureComparisonTableLogic.planColumnWidth(available: 0, planCount: 3, preferred: 80) == CGFloat(0))
        #expect(FeatureComparisonTableLogic.planColumnWidth(available: 360, planCount: 0, preferred: 80, namesAbove: true) == CGFloat(0))
    }
}
