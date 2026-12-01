// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct AlertDialogCardTests {
    @Test func cancelIsTheButtonWithTheCancelRole() {
        #expect(AlertDialogCardLogic.cancelIndex(in: [.destructive, .cancel]) == 1)
        #expect(AlertDialogCardLogic.cancelIndex(in: [.cancel, nil]) == 0)
    }

    @Test func thereIsNoCancelWithoutACancelRole() {
        #expect(AlertDialogCardLogic.cancelIndex(in: [nil]) == nil)
        #expect(AlertDialogCardLogic.cancelIndex(in: [nil, .destructive]) == nil)
        #expect(AlertDialogCardLogic.cancelIndex(in: []) == nil)
    }

    @Test func sideBySideTheCancelGoesFirst() {
        #expect(AlertDialogCardLogic.order(of: [.destructive, .cancel], stacked: false) == [1, 0])
        #expect(AlertDialogCardLogic.order(of: [.cancel, nil], stacked: false) == [0, 1])
    }

    @Test func stackedTheCancelGoesLast() {
        #expect(AlertDialogCardLogic.order(of: [.cancel, .destructive], stacked: true) == [1, 0])
        #expect(AlertDialogCardLogic.order(of: [nil, .cancel], stacked: true) == [0, 1])
    }

    @Test func withoutACancelTheOrderIsKept() {
        #expect(AlertDialogCardLogic.order(of: [nil, .destructive], stacked: false) == [0, 1])
        #expect(AlertDialogCardLogic.order(of: [nil, .destructive], stacked: true) == [0, 1])
        #expect(AlertDialogCardLogic.order(of: [nil], stacked: true) == [0])
    }
}
