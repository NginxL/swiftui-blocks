// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct UsernameAvailabilityFieldTests {
    // MARK: - Local rules

    @Test func acceptsLowercaseLettersDigitsPeriodsAndUnderscores() {
        #expect(UsernameAvailabilityFieldLogic.issue(for: "ana.lee_99", lengths: 3...20) == nil)
    }

    @Test(arguments: ["ana lee", "Ana", "añil", "ana!", "ana😀", "ana-lee"])
    func rejectsCharactersOutsideTheAllowedSet(name: String) {
        #expect(UsernameAvailabilityFieldLogic.issue(for: name, lengths: 3...20) == .invalidCharacters)
    }

    @Test func reportsCharactersBeforeLength() {
        #expect(UsernameAvailabilityFieldLogic.issue(for: "a!", lengths: 3...20) == .invalidCharacters)
    }

    @Test func checksBothLengthBounds() {
        #expect(UsernameAvailabilityFieldLogic.issue(for: "ab", lengths: 3...5) == .tooShort(3))
        #expect(UsernameAvailabilityFieldLogic.issue(for: "abc", lengths: 3...5) == nil)
        #expect(UsernameAvailabilityFieldLogic.issue(for: "abcde", lengths: 3...5) == nil)
        #expect(UsernameAvailabilityFieldLogic.issue(for: "abcdef", lengths: 3...5) == .tooLong(5))
    }

    // MARK: - Insertion point

    @Test func keepsTheInsertionPointAfterACapitalTypedInTheMiddle() {
        #expect(UsernameAvailabilityFieldLogic.insertionOffset(from: "samlee", to: "samxlee") == 4)
    }

    @Test func keepsTheInsertionPointAfterACapitalTypedAtTheEdges() {
        #expect(UsernameAvailabilityFieldLogic.insertionOffset(from: "samlee", to: "xsamlee") == 1)
        #expect(UsernameAvailabilityFieldLogic.insertionOffset(from: "samlee", to: "samleex") == 7)
        #expect(UsernameAvailabilityFieldLogic.insertionOffset(from: "", to: "sam") == 3)
    }

    @Test func keepsTheInsertionPointAfterAPasteThatReplacesText() {
        #expect(UsernameAvailabilityFieldLogic.insertionOffset(from: "samlee", to: "sriverlee") == 6)
    }

    @Test func lowercasesACapitalAndKeepsTheInsertionPointAfterIt() {
        let edit = UsernameAvailabilityFieldLogic.lowercasedEdit(from: "samlee", to: "samXlee")

        #expect(edit.text == "samxlee")
        #expect(edit.insertionOffset == 4)
    }

    @Test(arguments: [("anna", "anNna", "annna", 3), ("samlee", "samMlee", "sammlee", 4)])
    func placesTheInsertionPointAfterACapitalThatRepeatsTheLetterBeforeIt(
        old: String, new: String, text: String, offset: Int
    ) {
        let edit = UsernameAvailabilityFieldLogic.lowercasedEdit(from: old, to: new)

        #expect(edit.text == text)
        #expect(edit.insertionOffset == offset)
    }

    // MARK: - State machine

    @Test func typingResetsTheStatusToIdle() {
        var checker = UsernameAvailabilityFieldChecker()
        var status = UsernameAvailabilityFieldStatus.taken

        checker.edit(&status)

        #expect(status == .idle)
    }

    @Test func anEmptyNameStaysIdleWithoutARemoteCheck() {
        var checker = UsernameAvailabilityFieldChecker()
        var status = UsernameAvailabilityFieldStatus.available
        checker.edit(&status)

        let runsRemote = checker.start("", lengths: 3...20, token: checker.generation, status: &status)

        #expect(!runsRemote)
        #expect(status == .idle)
    }

    @Test func anInvalidNameSkipsTheRemoteCheck() {
        var checker = UsernameAvailabilityFieldChecker()
        var status = UsernameAvailabilityFieldStatus.idle
        checker.edit(&status)

        let runsRemote = checker.start("ab", lengths: 3...20, token: checker.generation, status: &status)

        #expect(!runsRemote)
        #expect(status == .invalid(.tooShort(3)))
    }

    @Test func aValidNameIsCheckedAndSettlesOnTheAnswer() {
        var checker = UsernameAvailabilityFieldChecker()
        var status = UsernameAvailabilityFieldStatus.idle
        checker.edit(&status)
        let token = checker.generation

        let runsRemote = checker.start("river", lengths: 3...20, token: token, status: &status)
        #expect(runsRemote)
        #expect(status == .checking)

        checker.finish(isAvailable: false, token: token, status: &status)

        #expect(status == .taken)
    }

    @Test func aStaleAnswerIsIgnored() {
        var checker = UsernameAvailabilityFieldChecker()
        var status = UsernameAvailabilityFieldStatus.idle
        checker.edit(&status)
        let oldToken = checker.generation
        _ = checker.start("alex", lengths: 3...20, token: oldToken, status: &status)
        checker.edit(&status)
        let newToken = checker.generation
        _ = checker.start("alexa", lengths: 3...20, token: newToken, status: &status)

        checker.finish(isAvailable: false, token: oldToken, status: &status)
        #expect(status == .checking)

        checker.finish(isAvailable: true, token: newToken, status: &status)
        #expect(status == .available)
    }

    @Test func aStaleStartDoesNothing() {
        var checker = UsernameAvailabilityFieldChecker()
        var status = UsernameAvailabilityFieldStatus.idle
        checker.edit(&status)
        let oldToken = checker.generation
        checker.edit(&status)

        let runsRemote = checker.start("alex", lengths: 3...20, token: oldToken, status: &status)

        #expect(!runsRemote)
        #expect(status == .idle)
    }

    @Test func onlySettledStatusesAreAnnounced() {
        #expect(!UsernameAvailabilityFieldStatus.idle.isSettled)
        #expect(!UsernameAvailabilityFieldStatus.checking.isSettled)
        #expect(UsernameAvailabilityFieldStatus.available.isSettled)
        #expect(UsernameAvailabilityFieldStatus.taken.isSettled)
        #expect(UsernameAvailabilityFieldStatus.invalid(.invalidCharacters).isSettled)
    }
}
