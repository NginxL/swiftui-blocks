// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct PollVotingCardTests {
    @Test func percentagesAddUpTo100WithLargestRemainders() {
        let percentages = PollVotingCardLogic.percentages([1, 1, 1])

        #expect(percentages == [34, 33, 33])
        #expect(percentages.reduce(0, +) == 100)
    }

    @Test func roundingGivesTheExtraPointsToTheLargestRemainders() {
        #expect(PollVotingCardLogic.percentages([6, 7, 3, 2]) == [33, 39, 17, 11])
        #expect(PollVotingCardLogic.percentages([2, 1, 1, 3]) == [29, 14, 14, 43])
    }

    @Test func percentagesOfNoVotesAreAllZero() {
        #expect(PollVotingCardLogic.percentages([0, 0, 0]) == [0, 0, 0])
        #expect(PollVotingCardLogic.percentages([]) == [])
    }

    @Test func aSingleVoteIsAHundredPercent() {
        #expect(PollVotingCardLogic.percentages([0, 1, 0]) == [0, 100, 0])
    }

    @Test func countsAddTheChosenOption() {
        #expect(PollVotingCardLogic.counts([6, 6, 3, 2], optionCount: 4, choice: nil) == [6, 6, 3, 2])
        #expect(PollVotingCardLogic.counts([6, 6, 3, 2], optionCount: 4, choice: 1) == [6, 7, 3, 2])
    }

    @Test func changingTheVoteMovesItsCount() {
        let first = PollVotingCardLogic.counts([6, 6, 3, 2], optionCount: 4, choice: 1)
        let changed = PollVotingCardLogic.counts([6, 6, 3, 2], optionCount: 4, choice: 0)

        #expect(first == [6, 7, 3, 2])
        #expect(changed == [7, 6, 3, 2])
        #expect(first.reduce(0, +) == changed.reduce(0, +))
    }

    @Test func countsFitTheOptionsAndIgnoreNegativesAndOutOfRangeChoices() {
        #expect(PollVotingCardLogic.counts([4, -2], optionCount: 3, choice: nil) == [4, 0, 0])
        #expect(PollVotingCardLogic.counts([1, 2, 3], optionCount: 2, choice: 5) == [1, 2])
    }

    @Test func leadersAreEveryOptionWithTheMostVotes() {
        #expect(PollVotingCardLogic.leaders([6, 7, 3]) == [1])
        #expect(PollVotingCardLogic.leaders([7, 7, 3]) == [0, 1])
    }

    @Test func noVotesHaveNoLeader() {
        #expect(PollVotingCardLogic.leaders([0, 0]).isEmpty)
    }

    @Test func tappingAnotherOptionChangesTheVoteAndTappingYoursTakesItBack() {
        #expect(PollVotingCardLogic.choice(afterTapping: 2, current: nil) == 2)
        #expect(PollVotingCardLogic.choice(afterTapping: 0, current: 2) == 0)
        #expect(PollVotingCardLogic.choice(afterTapping: 0, current: 0) == nil)
    }
}
