// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct CountdownResendButtonTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private let english = Locale(identifier: "en_US")

    @Test func isReadyBeforeTheFirstSend() {
        let schedule = CountdownResendButtonSchedule()

        #expect(schedule.unlockDate == nil)
        #expect(schedule.secondsLeft(at: start) == 0)
    }

    @Test func countsDownTheWholeSecondsLeftRoundedUp() {
        var schedule = CountdownResendButtonSchedule(waits: [.seconds(30)])

        schedule.send(at: start)

        #expect(schedule.secondsLeft(at: start) == 30)
        #expect(schedule.secondsLeft(at: start + 0.4) == 30)
        #expect(schedule.secondsLeft(at: start + 1) == 29)
        #expect(schedule.secondsLeft(at: start + 29.01) == 1)
        #expect(schedule.secondsLeft(at: start + 30) == 0)
        #expect(schedule.secondsLeft(at: start + 300) == 0)
    }

    @Test func storesTheUnlockDateSoANewNowStaysRight() {
        var schedule = CountdownResendButtonSchedule(waits: [.seconds(30)])

        schedule.send(at: start)

        #expect(schedule.unlockDate == start + 30)
        #expect(schedule.secondsLeft(at: start + 12) == 18)
    }

    @Test func waitsGrowWithEachSendAndTheLastOneRepeats() throws {
        var schedule = CountdownResendButtonSchedule(waits: [.seconds(30), .seconds(60), .seconds(120)])
        var now = start
        var waits: [Int] = []

        for _ in 0..<4 {
            schedule.send(at: now)
            waits.append(schedule.secondsLeft(at: now))
            now = try #require(schedule.unlockDate)
        }

        #expect(waits == [30, 60, 120, 120])
        #expect(schedule.sends == 4)
    }

    @Test func ignoresASendWhileLocked() {
        var schedule = CountdownResendButtonSchedule(waits: [.seconds(30), .seconds(60)])
        schedule.send(at: start)

        schedule.send(at: start + 10)

        #expect(schedule.sends == 1)
        #expect(schedule.unlockDate == start + 30)
    }

    @Test func startsLockedWhenTheFirstCodeWasAlreadySent() {
        let schedule = CountdownResendButtonSchedule(waits: [.seconds(30), .seconds(60)], sentAt: start)

        #expect(schedule.sends == 1)
        #expect(schedule.secondsLeft(at: start + 5) == 25)
    }

    @Test func noWaitsMeansNoLock() {
        var schedule = CountdownResendButtonSchedule(waits: [])

        schedule.send(at: start)

        #expect(schedule.secondsLeft(at: start) == 0)
        #expect(schedule.sends == 1)
    }

    @Test(arguments: [(30, "0:30"), (5, "0:05"), (65, "1:05"), (120, "2:00")])
    func formatsTheCountdownAsMinutesAndSeconds(seconds: Int, text: String) {
        #expect(CountdownResendButtonLogic.countdownText(seconds: seconds, locale: english) == text)
    }

    @Test(arguments: [(30, "30 seconds"), (1, "1 second"), (65, "1 minute, 5 seconds"), (120, "2 minutes")])
    func spellsOutTheTimeLeftForVoiceOver(seconds: Int, text: String) {
        #expect(CountdownResendButtonLogic.spokenText(seconds: seconds, locale: english) == text)
    }
}
