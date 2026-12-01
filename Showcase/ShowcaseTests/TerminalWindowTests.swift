// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct TerminalWindowTests {
    private typealias Logic = TerminalWindowLogic

    private let script: [TerminalWindowStep] = [
        .command("ls"),
        .output("a.txt"),
        .wait(1),
        .success("done"),
    ]

    // MARK: - Typing

    @Test func aCommandTypesOneCharacterPerTick() {
        #expect(Logic.typedCount(of: "deploy", after: 0, charactersPerSecond: 10) == 0)
        #expect(Logic.typedCount(of: "deploy", after: 0.29, charactersPerSecond: 10) == 2)
        #expect(Logic.typedCount(of: "deploy", after: 0.3, charactersPerSecond: 10) == 3)
    }

    @Test func aCommandNeverTypesPastItsEnd() {
        #expect(Logic.typedCount(of: "ls", after: 60, charactersPerSecond: 10) == 2)
        #expect(Logic.typedCount(of: "ls", after: .greatestFiniteMagnitude, charactersPerSecond: 10) == 2)
    }

    @Test func negativeTimeTypesNothing() {
        #expect(Logic.typedCount(of: "ls", after: -2, charactersPerSecond: 10) == 0)
    }

    @Test(arguments: [0.0, -4.0])
    func aSpeedThatCannotTypeShowsTheWholeCommand(speed: Double) {
        #expect(Logic.typedCount(of: "ls -la", after: 0, charactersPerSecond: speed) == 6)
    }

    @Test func theTypedPrefixKeepsWholeCharacters() throws {
        let line = try #require(Logic.lines(at: 0.4, in: [.command("go 👩‍💻!")], charactersPerSecond: 10).first)

        #expect(line.typed == "go 👩‍💻")
    }

    // MARK: - Timeline

    @Test func theFirstCommandStartsWithAnEmptyPromptAndTheCursor() throws {
        let lines = Logic.lines(at: 0, in: script, charactersPerSecond: 10)

        let line = try #require(lines.first)
        #expect(lines.count == 1)
        #expect(line.typed.isEmpty)
        #expect(line.hasCursor)
        #expect(!line.isComplete)
    }

    @Test func theCursorWaitsAtTheEndOfACommandBeforeItsOutput() throws {
        let typed = 0.2

        let lines = Logic.lines(at: typed + Logic.enterDelay / 2, in: script, charactersPerSecond: 10)

        let line = try #require(lines.last)
        #expect(lines.count == 1)
        #expect(line.isComplete)
        #expect(line.hasCursor)
    }

    @Test func outputAppearsAtOnceWhenTheCommandEnds() {
        let end = 0.2 + Logic.enterDelay

        let lines = Logic.lines(at: end, in: script, charactersPerSecond: 10)

        #expect(lines.map(\.text) == ["ls", "a.txt"])
        #expect(lines.map(\.hasCursor) == [false, false])
    }

    @Test func aWaitHoldsTheNextLineBack() {
        let end = 0.2 + Logic.enterDelay

        let before = Logic.lines(at: end + 0.99, in: script, charactersPerSecond: 10)
        let after = Logic.lines(at: end + 1, in: script, charactersPerSecond: 10)

        #expect(before.map(\.text) == ["ls", "a.txt"])
        #expect(after.map(\.kind) == [.command, .output, .success, .command])
    }

    @Test func aFinishedScriptEndsOnAFreshPrompt() throws {
        let lines = Logic.lines(at: 30, in: script, charactersPerSecond: 10)

        let prompt = try #require(lines.last)
        #expect(lines.count == 4)
        #expect(prompt.kind == .command)
        #expect(prompt.text.isEmpty)
        #expect(prompt.hasCursor)
    }

    @Test func anEmptyScriptShowsOnlyThePrompt() {
        let lines = Logic.lines(at: 0, in: [], charactersPerSecond: 10)

        #expect(lines.map(\.text) == [""])
    }

    @Test func nothingShowsBeforeTheScriptStarts() {
        #expect(Logic.lines(at: -1, in: script, charactersPerSecond: 10).isEmpty)
    }

    @Test func theDurationAddsTypingTheEnterDelayAndWaits() {
        #expect(Logic.duration(of: script, charactersPerSecond: 10) == 0.2 + Logic.enterDelay + 1)
        #expect(Logic.duration(of: script, charactersPerSecond: 0) == Logic.enterDelay + 1)
        #expect(Logic.duration(of: [.wait(-3)], charactersPerSecond: 10) == 0)
    }

    // MARK: - Announcements

    @Test func linesThatCompleteAreAnnouncedOnce() {
        #expect(Logic.announcedRange(completedBefore: 1, completedNow: 3) == 1..<3)
    }

    @Test func aLineCompleteOnTheFirstFrameIsAnnounced() {
        let lines = Logic.lines(at: 0, in: script, charactersPerSecond: 0)
        let completed = lines.filter { $0.isComplete && !$0.text.isEmpty }.count

        #expect(completed == 1)
        #expect(Logic.announcedRange(completedBefore: completed, completedNow: completed) == 0..<1)
    }

    @Test func aReplayAnnouncesFromTheFirstLineAgain() {
        #expect(Logic.announcedRange(completedBefore: 4, completedNow: 1) == 0..<1)
        #expect(Logic.announcedRange(completedBefore: 4, completedNow: 0).isEmpty)
    }

    // MARK: - Looping

    @Test func withoutLoopingTheScriptStaysAtItsEnd() {
        #expect(Logic.scriptTime(elapsed: 50, duration: 4, loops: false, hold: 2) == 50)
    }

    @Test func aLoopHoldsTheEndThenStartsAgain() {
        #expect(Logic.scriptTime(elapsed: 5, duration: 4, loops: true, hold: 2) == 5)
        #expect(Logic.scriptTime(elapsed: 6, duration: 4, loops: true, hold: 2) == 0)
        #expect(Logic.scriptTime(elapsed: 7.5, duration: 4, loops: true, hold: 2) == 1.5)
    }

    @Test func aLoopWithNothingToPlayStaysAtTheStart() {
        #expect(Logic.scriptTime(elapsed: 9, duration: 0, loops: true, hold: 0) == 0)
    }

    @Test func negativeElapsedTimeIsTheStart() {
        #expect(Logic.scriptTime(elapsed: -3, duration: 4, loops: true, hold: 2) == 0)
        #expect(Logic.scriptTime(elapsed: -3, duration: 4, loops: false, hold: 2) == 0)
    }

    @Test func anEnormousElapsedTimeStillLandsInsideTheLoop() {
        let time = Logic.scriptTime(elapsed: .greatestFiniteMagnitude, duration: 4, loops: true, hold: 2)

        #expect(time >= 0 && time < 6)
    }
}
