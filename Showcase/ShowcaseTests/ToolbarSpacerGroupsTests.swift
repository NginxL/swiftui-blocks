// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct ToolbarSpacerGroupsTests {
    @available(iOS 26, *)
    @Test func groupsAreSplitByFixedSpacers() {
        let slots = ToolbarSpacerGroupsLogic.slots(groups: [["undo", "redo"], ["share"]], primary: nil, isGrouped: true)

        #expect(slots == [.action("undo"), .action("redo"), .fixedSpacer(after: "redo"), .action("share")])
    }

    @available(iOS 26, *)
    @Test func aSingleGroupGetsNoSpacer() {
        let slots = ToolbarSpacerGroupsLogic.slots(groups: [["bold", "italic"]], primary: nil, isGrouped: true)

        #expect(slots == [.action("bold"), .action("italic")])
    }

    @available(iOS 26, *)
    @Test func emptyGroupsNeverLeaveASpacerAtAnEdgeOrTwoInARow() {
        let slots = ToolbarSpacerGroupsLogic.slots(groups: [[], ["bold"], [], [], ["list"], []], primary: nil, isGrouped: true)

        #expect(slots == [.action("bold"), .fixedSpacer(after: "bold"), .action("list")])
    }

    @available(iOS 26, *)
    @Test func thePrimaryActionIsPushedToTheEndByAFlexibleSpacer() {
        let slots = ToolbarSpacerGroupsLogic.slots(groups: [["bold"], ["list"]], primary: "compose", isGrouped: true)

        #expect(slots == [
            .action("bold"), .fixedSpacer(after: "bold"), .action("list"), .flexibleSpacer, .action("compose"),
        ])
    }

    @available(iOS 26, *)
    @Test func withoutAPrimaryActionThereIsNoFlexibleSpacer() {
        let slots = ToolbarSpacerGroupsLogic.slots(groups: [["bold"], ["list"]], primary: nil, isGrouped: true)

        #expect(!slots.contains(.flexibleSpacer))
    }

    @available(iOS 26, *)
    @Test func aPrimaryActionAloneStillSitsAtTheEnd() {
        let slots = ToolbarSpacerGroupsLogic.slots(groups: [[], []], primary: "compose", isGrouped: true)

        #expect(slots == [.flexibleSpacer, .action("compose")])
    }

    @available(iOS 26, *)
    @Test func turningGroupingOffRemovesTheFixedSpacersButKeepsThePrimaryAtTheEnd() {
        let slots = ToolbarSpacerGroupsLogic.slots(groups: [["bold"], ["list"]], primary: "compose", isGrouped: false)

        #expect(slots == [.action("bold"), .action("list"), .flexibleSpacer, .action("compose")])
    }

    @available(iOS 26, *)
    @Test func slotIDsAreUniqueAndStayTheSameWhenGroupingToggles() {
        let groups = [["undo", "redo"], ["share"], ["done"]]

        let grouped = ToolbarSpacerGroupsLogic.slots(groups: groups, primary: "compose", isGrouped: true)
        let ungrouped = ToolbarSpacerGroupsLogic.slots(groups: groups, primary: "compose", isGrouped: false)

        #expect(Set(grouped.map(\.id)).count == grouped.count)
        #expect(ungrouped.allSatisfy { slot in grouped.contains { $0.id == slot.id } })
    }
}
