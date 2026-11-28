// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

struct WindingLevelPathTests {
    @Test func swayStartsAtTheCenter() {
        #expect(WindingLevelPathLogic.sway(at: 0) == 0)
    }

    @Test func swayStaysBetweenBothSides() {
        let sways = (0..<200).map { WindingLevelPathLogic.sway(at: $0) }

        #expect(sways.allSatisfy { (-1...1).contains($0) })
        #expect(sways.contains { $0 > 0.9 })
        #expect(sways.contains { $0 < -0.9 })
    }

    @Test func swayRepeatsEveryPeriod() {
        for index in 0..<40 {
            #expect(WindingLevelPathLogic.sway(at: index) == WindingLevelPathLogic.sway(at: index + WindingLevelPathLogic.period))
            #expect(WindingLevelPathLogic.sway(at: index, period: 5) == WindingLevelPathLogic.sway(at: index + 5, period: 5))
        }
    }

    @Test func levelsBeforeTheProgressAreFinishedAndTheNextIsCurrent() {
        #expect(WindingLevelPathLogic.state(of: 6, progress: 7) == .finished)
        #expect(WindingLevelPathLogic.state(of: 7, progress: 7) == .current)
        #expect(WindingLevelPathLogic.state(of: 8, progress: 7) == .locked)
    }

    @Test func noProgressMakesTheFirstLevelCurrent() {
        #expect(WindingLevelPathLogic.state(of: 0, progress: 0) == .current)
        #expect(WindingLevelPathLogic.state(of: 1, progress: 0) == .locked)
    }

    @Test func negativeProgressCountsAsNoProgress() {
        #expect(WindingLevelPathLogic.state(of: 0, progress: -3) == .current)
        #expect(WindingLevelPathLogic.state(of: 1, progress: -3) == .locked)
    }

    @Test func progressPastTheLastLevelLeavesNothingCurrent() {
        #expect(WindingLevelPathLogic.currentLevel(progress: 30, levelCount: 30) == nil)
        #expect(WindingLevelPathLogic.currentLevel(progress: 45, levelCount: 30) == nil)
        #expect(WindingLevelPathLogic.currentLevel(progress: 29, levelCount: 30) == 29)
        #expect(WindingLevelPathLogic.currentLevel(progress: -3, levelCount: 30) == 0)
    }

    @Test func aLevelBelongsToTheUnitThatCountsIt() {
        let sizes = [4, 0, 3]

        #expect(WindingLevelPathLogic.unit(of: 0, unitSizes: sizes) == 0)
        #expect(WindingLevelPathLogic.unit(of: 3, unitSizes: sizes) == 0)
        #expect(WindingLevelPathLogic.unit(of: 4, unitSizes: sizes) == 2)
        #expect(WindingLevelPathLogic.unit(of: 6, unitSizes: sizes) == 2)
        #expect(WindingLevelPathLogic.unit(of: 7, unitSizes: sizes) == nil)
        #expect(WindingLevelPathLogic.unit(of: -1, unitSizes: sizes) == nil)
    }

    @Test func unitsNumberTheirLevelsOneAfterAnother() {
        let sizes = [2, 0, 3]

        #expect(WindingLevelPathLogic.levels(inUnit: 0, unitSizes: sizes) == 0..<2)
        #expect(WindingLevelPathLogic.levels(inUnit: 1, unitSizes: sizes) == 2..<2)
        #expect(WindingLevelPathLogic.levels(inUnit: 2, unitSizes: sizes) == 2..<5)
    }

    @Test func theReturnButtonPointsWhereTheCurrentLevelWent() {
        #expect(WindingLevelPathLogic.edge(ofLevelAt: -40, viewportHeight: 800) == .top)
        #expect(WindingLevelPathLogic.edge(ofLevelAt: 860, viewportHeight: 800) == .bottom)
        #expect(WindingLevelPathLogic.edge(ofLevelAt: 400, viewportHeight: 800) == nil)
        #expect(WindingLevelPathLogic.edge(ofLevelAt: 0, viewportHeight: 800) == nil)
    }
}
