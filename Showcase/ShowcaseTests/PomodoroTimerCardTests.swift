// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct PomodoroTimerCardTests {
    private let start = Date(timeIntervalSinceReferenceDate: 1_000)
    private let english = Locale(identifier: "en_US")

    private func makeTimer() -> PomodoroTimerCardTimer {
        PomodoroTimerCardTimer(focus: 25, shortBreak: 5, longBreak: 15, sessionsPerRound: 4)
    }

    // MARK: - Sequence

    @Test func phasesRunFocusAndBreaksForTwoRounds() {
        var timer = makeTimer()
        var phases: [PomodoroTimerCardPhase] = [timer.phase]
        var sessions: [Int] = [timer.session]

        for _ in 0..<15 {
            timer.skip(at: start)
            phases.append(timer.phase)
            sessions.append(timer.session)
        }

        let round: [PomodoroTimerCardPhase] = [.focus, .shortBreak, .focus, .shortBreak, .focus, .shortBreak, .focus, .longBreak]
        #expect(phases == round + round)
        #expect(sessions == [1, 1, 2, 2, 3, 3, 4, 4, 1, 1, 2, 2, 3, 3, 4, 4])
    }

    @Test func runningPhasesFollowEachOtherFromTheirEndDates() {
        var timer = makeTimer()
        timer.start(at: start)

        let ended = timer.advance(to: start.addingTimeInterval(25 + 5 + 10))

        #expect(ended == 2)
        #expect(timer.phase == .focus)
        #expect(timer.session == 2)
        #expect(timer.remaining(at: start.addingTimeInterval(40)) == 15)
    }

    @Test func aTimerAwayForARoundLandsOnTheRightPhase() {
        var timer = makeTimer()
        timer.start(at: start)
        let round: TimeInterval = 4 * 25 + 3 * 5 + 15

        let ended = timer.advance(to: start.addingTimeInterval(round + 27))

        #expect(ended == 9)
        #expect(timer.phase == .shortBreak)
        #expect(timer.session == 1)
        #expect(timer.remaining(at: start.addingTimeInterval(round + 27)) == 3)
    }

    @Test func advanceDoesNothingBeforeTheEnd() {
        var timer = makeTimer()
        timer.start(at: start)

        let ended = timer.advance(to: start.addingTimeInterval(24.9))

        #expect(ended == 0)
        #expect(timer.phase == .focus)
    }

    @Test func advanceDoesNothingWhilePaused() {
        var timer = makeTimer()

        let ended = timer.advance(to: start.addingTimeInterval(1_000))

        #expect(ended == 0)
        #expect(timer.remaining(at: start.addingTimeInterval(1_000)) == 25)
    }

    // MARK: - Time left

    @Test func timeLeftCountsDownFromTheEndDate() {
        var timer = makeTimer()
        timer.start(at: start)

        #expect(timer.remaining(at: start.addingTimeInterval(10)) == 15)
        #expect(timer.progress(at: start.addingTimeInterval(10)) == 0.6)
    }

    @Test func timeLeftPassesToTheNextPhaseAtTheEnd() {
        var timer = makeTimer()
        timer.start(at: start)

        #expect(timer.remaining(at: start.addingTimeInterval(25)) == 5)
        #expect(timer.phase == .focus)
    }

    @Test func aNewTimerIsPausedWithAWholeFocusSession() {
        let timer = makeTimer()

        #expect(!timer.isRunning)
        #expect(timer.phase == .focus)
        #expect(timer.remaining(at: start) == 25)
        #expect(timer.progress(at: start) == 1)
    }

    // MARK: - Pause and resume

    @Test func pauseKeepsTheTimeLeftAndResumeCarriesOn() {
        var timer = makeTimer()
        timer.start(at: start)

        timer.pause(at: start.addingTimeInterval(10))

        #expect(!timer.isRunning)
        #expect(timer.remaining(at: start.addingTimeInterval(500)) == 15)

        timer.start(at: start.addingTimeInterval(500))

        #expect(timer.isRunning)
        #expect(timer.remaining(at: start.addingTimeInterval(504)) == 11)
    }

    @Test func pauseAfterTheEndPausesTheNextPhase() {
        var timer = makeTimer()
        timer.start(at: start)

        timer.pause(at: start.addingTimeInterval(27))

        #expect(timer.phase == .shortBreak)
        #expect(timer.remaining(at: start.addingTimeInterval(90)) == 3)
    }

    @Test func startTwiceKeepsTheFirstEndDate() {
        var timer = makeTimer()
        timer.start(at: start)

        timer.start(at: start.addingTimeInterval(10))

        #expect(timer.remaining(at: start.addingTimeInterval(10)) == 15)
    }

    // MARK: - Skip

    @Test func skipWhileRunningStartsTheNextPhaseWhole() {
        var timer = makeTimer()
        timer.start(at: start)

        timer.skip(at: start.addingTimeInterval(8))

        #expect(timer.isRunning)
        #expect(timer.phase == .shortBreak)
        #expect(timer.remaining(at: start.addingTimeInterval(9)) == 4)
    }

    @Test func skipWhilePausedStaysPaused() {
        var timer = makeTimer()

        timer.skip(at: start)

        #expect(!timer.isRunning)
        #expect(timer.phase == .shortBreak)
        #expect(timer.remaining(at: start.addingTimeInterval(60)) == 5)
    }

    @Test func skipFromTheLastFocusGoesToTheLongBreak() {
        var timer = makeTimer()
        for _ in 0..<6 { timer.skip(at: start) }

        timer.skip(at: start)

        #expect(timer.phase == .longBreak)
        #expect(timer.remaining(at: start) == 15)
    }

    // MARK: - Dots

    @Test func dotsMarkTheCurrentFocusSession() {
        var timer = makeTimer()
        timer.skip(at: start)
        timer.skip(at: start)

        #expect(timer.dots == [.done, .current, .upcoming, .upcoming])
    }

    @Test func dotsDuringAShortBreakCountTheSessionsDone() {
        var timer = makeTimer()
        timer.skip(at: start)

        #expect(timer.dots == [.done, .upcoming, .upcoming, .upcoming])
    }

    @Test func dotsAreAllDoneDuringTheLongBreakAndClearAfterIt() {
        var timer = makeTimer()
        for _ in 0..<7 { timer.skip(at: start) }

        #expect(timer.dots == [.done, .done, .done, .done])

        timer.skip(at: start)

        #expect(timer.dots == [.current, .upcoming, .upcoming, .upcoming])
    }

    // MARK: - Edges

    @Test func durationsAndRoundsAreClamped() {
        var timer = PomodoroTimerCardTimer(focus: 0, shortBreak: -5, longBreak: 0, sessionsPerRound: 0)
        timer.start(at: start)

        let ended = timer.advance(to: start.addingTimeInterval(10))

        #expect(ended == 10)
        #expect(timer.sessionsPerRound == 1)
        #expect(timer.dots.count == 1)
    }

    @Test func aSavedTimerComesBackTheSame() throws {
        var timer = makeTimer()
        timer.start(at: start)
        timer.skip(at: start.addingTimeInterval(3))

        let data = try JSONEncoder().encode(timer)
        let decoded = try JSONDecoder().decode(PomodoroTimerCardTimer.self, from: data)

        #expect(decoded == timer)
    }

    @Test func aDecodedTimerClampsDurationsAndRounds() throws {
        var timer = makeTimer()
        timer.start(at: start)
        let data = try JSONEncoder().encode(timer)
        var fields = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        fields["focusDuration"] = 0
        fields["shortBreakDuration"] = -5
        fields["longBreakDuration"] = 0
        fields["sessionsPerRound"] = -2
        fields["endDate"] = start.timeIntervalSinceReferenceDate
        let edited = try JSONSerialization.data(withJSONObject: fields)

        var decoded = try JSONDecoder().decode(PomodoroTimerCardTimer.self, from: edited)

        #expect(decoded.focusDuration == 1)
        #expect(decoded.shortBreakDuration == 1)
        #expect(decoded.longBreakDuration == 1)
        #expect(decoded.sessionsPerRound == 1)
        #expect(decoded.dots.count == 1)
        #expect(decoded.advance(to: start.addingTimeInterval(10)) == 11)
    }

    @Test(arguments: [(25.0, 25), (24.2, 25), (24.0, 24), (0.01, 1), (0.0, 0)])
    func wholeSecondsRoundUp(remaining: TimeInterval, expected: Int) {
        #expect(PomodoroTimerCardTimer.wholeSeconds(remaining) == expected)
    }

    @Test(arguments: [(1_500, "25:00"), (65, "1:05"), (9, "0:09"), (0, "0:00")])
    func digitsShowMinutesAndSeconds(seconds: Int, expected: String) {
        #expect(PomodoroTimerCardTimer.text(seconds: seconds, locale: english) == expected)
    }

    @Test func spokenTimeUsesWords() {
        #expect(PomodoroTimerCardTimer.spokenText(seconds: 65, locale: english) == "1 minute, 5 seconds")
    }
}
