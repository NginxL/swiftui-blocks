// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct VoiceMessageRecorderTests {
    // MARK: - State machine

    @Test func pressingStartsARecordingAndReleasingSendsIt() throws {
        var session = VoiceMessageRecorderSession()

        session.press()
        session.record(level: 0.4, at: .milliseconds(1_500))
        session.record(level: 0.8, at: .seconds(3))
        let released = session.release()

        let recording = try #require(released)
        #expect(session.phase == .sent)
        #expect(recording.duration == .seconds(3))
        #expect(recording.levels == [0.4, 0.8])
    }

    @Test func releasingBeforeTheMinimumDurationCancelsInsteadOfSending() {
        var session = VoiceMessageRecorderSession()

        session.press()
        session.record(level: 0.5, at: .milliseconds(400))
        let released = session.release()

        #expect(released == nil)
        #expect(session.phase == .cancelled)
        #expect(session.wasTooShort)
    }

    @Test func slidingToCancelEndsTheRecordingAndTheReleaseIsIgnored() {
        var session = VoiceMessageRecorderSession()
        session.press()
        session.record(level: 0.5, at: .seconds(2))

        session.slide(.cancel)
        let phaseAfterSlide = session.phase
        let released = session.release()

        #expect(phaseAfterSlide == .cancelled)
        #expect(released == nil)
        #expect(session.phase == .cancelled)
        #expect(!session.wasTooShort)
    }

    @Test func aQuickSlideToCancelIsACancelNotATooShortPress() {
        var session = VoiceMessageRecorderSession()
        session.press()
        session.record(level: 0.5, at: .milliseconds(300))

        session.slide(.cancel)

        #expect(session.phase == .cancelled)
        #expect(!session.wasTooShort)
    }

    @Test func slidingUpLocksAndTheReleaseNoLongerSends() {
        var session = VoiceMessageRecorderSession()
        session.press()
        session.record(level: 0.5, at: .seconds(2))

        session.slide(.lock)
        let released = session.release()

        #expect(released == nil)
        #expect(session.phase == .locked)
        #expect(session.isCapturing)
    }

    @Test func aLockedRecordingSendsWithItsLevels() throws {
        var session = VoiceMessageRecorderSession()
        session.startLocked()
        session.record(level: 0.3, at: .seconds(1))
        session.record(level: 0.6, at: .seconds(2))

        let sent = session.send()

        let recording = try #require(sent)
        #expect(session.phase == .sent)
        #expect(recording == VoiceMessageRecorderRecording(duration: .seconds(2), levels: [0.3, 0.6]))
    }

    @Test func stoppingFreezesTheTimerButKeepsTheRecordingToSend() throws {
        var session = VoiceMessageRecorderSession()
        session.startLocked()
        session.record(level: 0.3, at: .seconds(2))

        session.stop()
        session.record(level: 0.9, at: .seconds(5))
        let isCapturing = session.isCapturing
        let sent = session.send()

        #expect(!isCapturing)
        #expect(try #require(sent).duration == .seconds(2))
    }

    @Test func deletingALockedRecordingCancelsIt() {
        var session = VoiceMessageRecorderSession()
        session.startLocked()
        session.record(level: 0.3, at: .seconds(2))

        session.delete()
        let sent = session.send()

        #expect(session.phase == .cancelled)
        #expect(sent == nil)
    }

    @Test func resetTakesACancelledSessionBackToIdle() {
        var session = VoiceMessageRecorderSession()
        session.press()
        session.record(level: 0.5, at: .seconds(2))
        session.slide(.cancel)

        session.reset()

        #expect(session.phase == .idle)
        #expect(session.levels.isEmpty)
        #expect(session.duration == .zero)
    }

    @Test func aPressDuringTheTooShortHintStartsANewRecording() {
        var session = VoiceMessageRecorderSession()
        session.press()
        session.record(level: 0.5, at: .milliseconds(400))
        _ = session.release()

        session.press()

        #expect(session.phase == .recording)
        #expect(!session.wasTooShort)
        #expect(session.levels.isEmpty)
        #expect(session.duration == .zero)
    }

    @Test func aPressDuringTheBinStartsANewRecording() {
        var session = VoiceMessageRecorderSession()
        session.startLocked()
        session.record(level: 0.5, at: .seconds(2))
        session.delete()

        session.press()

        #expect(session.phase == .recording)
        #expect(session.levels.isEmpty)
        #expect(session.duration == .zero)
    }

    @Test func resetDoesNotInterruptARecording() {
        var session = VoiceMessageRecorderSession()
        session.press()

        session.reset()

        #expect(session.phase == .recording)
    }

    @Test func levelsAreClampedToZeroThroughOne() {
        var session = VoiceMessageRecorderSession()
        session.press()

        session.record(level: 1.7, at: .seconds(1))
        session.record(level: -0.2, at: .seconds(2))
        session.record(level: .nan, at: .seconds(3))

        #expect(session.levels == [1, 0, 0])
    }

    @Test func nothingIsRecordedWhileIdle() {
        var session = VoiceMessageRecorderSession()

        session.record(level: 0.5, at: .seconds(1))
        session.slide(.lock)

        #expect(session.phase == .idle)
        #expect(session.levels.isEmpty)
    }

    // MARK: - Slides

    @Test func aShortSlideDoesNothing() {
        #expect(VoiceMessageRecorderLogic.slide(leading: 60, up: 40, cancelDistance: 120, lockDistance: 80) == .none)
    }

    @Test func slidingPastEitherThresholdChoosesItsAction() {
        #expect(VoiceMessageRecorderLogic.slide(leading: 120, up: 0, cancelDistance: 120, lockDistance: 80) == .cancel)
        #expect(VoiceMessageRecorderLogic.slide(leading: 0, up: 80, cancelDistance: 120, lockDistance: 80) == .lock)
    }

    @Test func slidingTowardTheTrailingSideOrDownNeverActs() {
        #expect(VoiceMessageRecorderLogic.slide(leading: -300, up: -300, cancelDistance: 120, lockDistance: 80) == .none)
    }

    @Test func aDiagonalSlideIsWonByTheThresholdItPassedFurther() {
        #expect(VoiceMessageRecorderLogic.slide(leading: 130, up: 100, cancelDistance: 120, lockDistance: 80) == .lock)
        #expect(VoiceMessageRecorderLogic.slide(leading: 200, up: 90, cancelDistance: 120, lockDistance: 80) == .cancel)
        #expect(VoiceMessageRecorderLogic.slide(leading: 120, up: 80, cancelDistance: 120, lockDistance: 80) == .cancel)
    }

    @Test func theDragFollowsOnlyTheAxisWithMoreProgress() {
        let sideways = VoiceMessageRecorderLogic.offset(leading: 60, up: 20, cancelDistance: 120, lockDistance: 80)
        let upward = VoiceMessageRecorderLogic.offset(leading: 30, up: 40, cancelDistance: 120, lockDistance: 80)
        let backward = VoiceMessageRecorderLogic.offset(leading: -50, up: -10, cancelDistance: 120, lockDistance: 80)

        #expect(sideways == VoiceMessageRecorderOffset(leading: 60, up: 0))
        #expect(upward == VoiceMessageRecorderOffset(leading: 0, up: 40))
        #expect(backward == VoiceMessageRecorderOffset(leading: 0, up: 0))
    }

    @Test(arguments: [(-10, 0), (0, 0), (40, 0.5), (80, 1), (300, 1)] as [(CGFloat, CGFloat)])
    func progressGoesFromZeroToOne(distance: CGFloat, expected: CGFloat) {
        #expect(VoiceMessageRecorderLogic.progress(distance, over: 80) == expected)
    }

    @Test func aThresholdOfZeroNeverActs() {
        #expect(VoiceMessageRecorderLogic.slide(leading: 200, up: 200, cancelDistance: 0, lockDistance: 0) == .none)
        #expect(VoiceMessageRecorderLogic.progress(50, over: 0) == 0)
    }

    // MARK: - Time label

    @Test(arguments: [
        (Duration.zero, "0:00"),
        (.milliseconds(7_900), "0:07"),
        (.seconds(65), "1:05"),
        (.seconds(600), "10:00"),
    ])
    func theTimeLabelCountsWholeMinutesAndSeconds(duration: Duration, expected: String) {
        #expect(VoiceMessageRecorderLogic.timeLabel(for: duration, locale: Locale(identifier: "en_US")) == expected)
    }

    @Test func aNegativeDurationReadsAsZero() {
        #expect(VoiceMessageRecorderLogic.timeLabel(for: .seconds(-3), locale: Locale(identifier: "en_US")) == "0:00")
    }

    // MARK: - Levels

    @Test func theSimulatedLevelStaysInRangeAndVaries() {
        let levels = (0..<200).map { VoiceMessageRecorderLogic.simulatedLevel(at: .milliseconds($0 * 100)) }

        #expect(levels.allSatisfy { (0...1).contains($0) })
        #expect(Set(levels.map { ($0 * 10).rounded() }).count > 4)
    }

    @Test func barsAverageTheLevelsIntoTheCountAsked() {
        let bars = VoiceMessageRecorderLogic.bars(from: [0, 1, 0.2, 0.4, 1, 1], count: 3)

        #expect(bars.count == 3)
        #expect(abs(bars[0] - 0.5) < 0.0001)
        #expect(abs(bars[1] - 0.3) < 0.0001)
        #expect(abs(bars[2] - 1) < 0.0001)
    }

    @Test func fewerLevelsThanBarsStretchToFill() {
        #expect(VoiceMessageRecorderLogic.bars(from: [0.2, 0.8], count: 4) == [0.2, 0.2, 0.8, 0.8])
        #expect(VoiceMessageRecorderLogic.bars(from: [], count: 4).isEmpty)
        #expect(VoiceMessageRecorderLogic.bars(from: [0.5], count: 0).isEmpty)
    }
}
