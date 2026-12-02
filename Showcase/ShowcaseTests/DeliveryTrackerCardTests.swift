// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Foundation
import Testing
@testable import Showcase

struct DeliveryTrackerCardTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    // MARK: - Fill

    @Test func fillReachesEachNodeAndThePartOfTheWayToTheNext() {
        #expect(DeliveryTrackerCardLogic.fillFraction(for: .init(stage: 0), stageCount: 4) == 0)
        #expect(DeliveryTrackerCardLogic.fillFraction(for: .init(stage: 1), stageCount: 5) == 0.25)
        #expect(DeliveryTrackerCardLogic.fillFraction(for: .init(stage: 1, progress: 0.5), stageCount: 3) == 0.75)
    }

    @Test func fillIgnoresProgressOnTheLastStage() {
        #expect(DeliveryTrackerCardLogic.fillFraction(for: .init(stage: 3, progress: 0.6), stageCount: 4) == 1)
    }

    @Test func fillClampsAStageOrAProgressOutOfRange() {
        #expect(DeliveryTrackerCardLogic.fillFraction(for: .init(stage: -2), stageCount: 4) == 0)
        #expect(DeliveryTrackerCardLogic.fillFraction(for: .init(stage: 9), stageCount: 4) == 1)
        #expect(DeliveryTrackerCardLogic.fillFraction(for: .init(stage: 1, progress: 3), stageCount: 5) == 0.5)
        #expect(DeliveryTrackerCardLogic.fillFraction(for: .init(stage: 1, progress: -1), stageCount: 5) == 0.25)
    }

    @Test func fillOfASingleStageIsFullWithoutDividingByZero() {
        #expect(DeliveryTrackerCardLogic.fillFraction(for: .init(stage: 0, progress: 0.4), stageCount: 1) == 1)
    }

    @Test func eachSegmentFillsOnlyBetweenItsOwnTwoNodes() {
        let status = DeliveryTrackerCardStatus(stage: 1, progress: 0.25)

        let fills = (0..<3).map { DeliveryTrackerCardLogic.segmentFill(at: $0, for: status, stageCount: 4) }

        #expect(fills == [1, 0.25, 0])
    }

    // MARK: - Nodes

    @Test func nodesBeforeTheStageAreDoneAndAfterItUpcoming() {
        let status = DeliveryTrackerCardStatus(stage: 2, progress: 0.3)

        let states = (0..<4).map { DeliveryTrackerCardLogic.nodeState(at: $0, for: status, stageCount: 4) }

        #expect(states == [.done, .done, .current, .upcoming])
    }

    @Test func theLastNodeIsDoneOnceTheOrderReachesIt() {
        let status = DeliveryTrackerCardStatus(stage: 3)

        #expect(DeliveryTrackerCardLogic.nodeState(at: 3, for: status, stageCount: 4) == .done)
        #expect(DeliveryTrackerCardLogic.isDelivered(status, stageCount: 4))
        #expect(!DeliveryTrackerCardLogic.isDelivered(.init(stage: 2, progress: 0.99), stageCount: 4))
    }

    // MARK: - Arrival

    @Test func arrivalRoundsTheTimeLeftUpToWholeMinutes() {
        let status = DeliveryTrackerCardStatus(stage: 2)

        #expect(DeliveryTrackerCardLogic.arrival(at: now.addingTimeInterval(11 * 60 + 5), now: now, for: status, stageCount: 4) == .inMinutes(12))
        #expect(DeliveryTrackerCardLogic.arrival(at: now.addingTimeInterval(12 * 60), now: now, for: status, stageCount: 4) == .inMinutes(12))
        #expect(DeliveryTrackerCardLogic.arrival(at: now.addingTimeInterval(20), now: now, for: status, stageCount: 4) == .inMinutes(1))
    }

    @Test func arrivalSaysNowOnceTheEstimateIsReachedOrPassed() {
        let status = DeliveryTrackerCardStatus(stage: 2)

        #expect(DeliveryTrackerCardLogic.arrival(at: now, now: now, for: status, stageCount: 4) == .arrivingNow)
        #expect(DeliveryTrackerCardLogic.arrival(at: now.addingTimeInterval(-300), now: now, for: status, stageCount: 4) == .arrivingNow)
    }

    @Test func arrivalSaysDeliveredOnTheLastStageWhateverTheEstimate() {
        let status = DeliveryTrackerCardStatus(stage: 3)

        #expect(DeliveryTrackerCardLogic.arrival(at: now.addingTimeInterval(600), now: now, for: status, stageCount: 4) == .delivered)
        #expect(DeliveryTrackerCardLogic.arrival(at: nil, now: now, for: status, stageCount: 4) == .delivered)
    }

    @Test func arrivalIsHiddenWithoutAnEstimateBeforeDelivery() {
        #expect(DeliveryTrackerCardLogic.arrival(at: nil, now: now, for: .init(stage: 1), stageCount: 4) == nil)
    }
}
