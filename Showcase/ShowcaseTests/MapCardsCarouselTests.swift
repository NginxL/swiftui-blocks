// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreGraphics
import MapKit
import Testing
@testable import Showcase

struct MapCardsCarouselTests {
    @Test(arguments: [
        (CGFloat(0), 0),
        (CGFloat(149), 0),
        (CGFloat(151), 1),
        (CGFloat(300), 1),
        (CGFloat(899), 3),
    ])
    func theCardIsTheOneNearestTheMiddle(offset: CGFloat, index: Int) {
        #expect(MapCardsCarouselLogic.index(forOffset: offset, stride: 300, count: 6) == index)
    }

    @Test func pullingPastTheFirstCardStaysOnIt() {
        #expect(MapCardsCarouselLogic.index(forOffset: -240, stride: 300, count: 6) == 0)
    }

    @Test func pullingPastTheLastCardStaysOnIt() {
        #expect(MapCardsCarouselLogic.index(forOffset: 4_000, stride: 300, count: 6) == 5)
    }

    @Test func aLayoutThatMakesNoSenseGivesTheFirstCard() {
        #expect(MapCardsCarouselLogic.index(forOffset: 600, stride: 0, count: 6) == 0)
        #expect(MapCardsCarouselLogic.index(forOffset: 600, stride: -300, count: 6) == 0)
        #expect(MapCardsCarouselLogic.index(forOffset: .nan, stride: 300, count: 6) == 0)
        #expect(MapCardsCarouselLogic.index(forOffset: 600, stride: .infinity, count: 6) == 0)
        #expect(MapCardsCarouselLogic.index(forOffset: 600, stride: 300, count: 0) == 0)
    }

    @Test func theRegionShowsEveryPlaceWithRoom() throws {
        let coordinates = [
            CLLocationCoordinate2D(latitude: 38.70, longitude: -9.16),
            CLLocationCoordinate2D(latitude: 38.72, longitude: -9.12),
        ]

        let region = try #require(MapCardsCarouselLogic.region(fitting: coordinates))

        #expect(abs(region.center.latitude - 38.71) < 0.000_001)
        #expect(abs(region.center.longitude - -9.14) < 0.000_001)
        #expect(abs(region.span.latitudeDelta - 0.032) < 0.000_001)
        #expect(abs(region.span.longitudeDelta - 0.064) < 0.000_001)
    }

    @Test func aSinglePlaceDoesNotZoomAllTheWayIn() throws {
        let region = try #require(MapCardsCarouselLogic.region(fitting: [CLLocationCoordinate2D(latitude: 38.7, longitude: -9.1)]))

        #expect(region.span.latitudeDelta == 0.01)
        #expect(region.span.longitudeDelta == 0.01)
    }

    @Test func aPlaceOffTheGlobeIsLeftOut() throws {
        let coordinates = [
            CLLocationCoordinate2D(latitude: 38.7, longitude: -9.1),
            CLLocationCoordinate2D(latitude: .nan, longitude: 120),
        ]

        let region = try #require(MapCardsCarouselLogic.region(fitting: coordinates))

        #expect(region.center.latitude == 38.7)
        #expect(region.center.longitude == -9.1)
    }

    @Test func noPlacesGiveNoRegion() {
        #expect(MapCardsCarouselLogic.region(fitting: []) == nil)
    }
}
