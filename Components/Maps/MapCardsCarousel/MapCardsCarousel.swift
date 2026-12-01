// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import MapKit
import SwiftUI

nonisolated struct MapCardsCarouselPlace: Identifiable, Equatable, Sendable {
    var id: String
    var name: LocalizedStringResource
    /// One or two short lines under the name.
    var detail: LocalizedStringResource
    var systemImage: String = "mappin"
    /// From 0 to 5.
    var rating: Double
    var latitude: Double
    var longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

nonisolated enum MapCardsCarouselLogic {
    /// The index of the card in the middle of the carousel. `offset` is how far the carousel has
    /// scrolled from its first card, and `stride` is the width of a card plus the gap after it.
    /// Pulling past either end stays on the first or the last card.
    static func index(forOffset offset: CGFloat, stride: CGFloat, count: Int) -> Int {
        guard count > 0, offset.isFinite, stride.isFinite, stride > 0 else { return 0 }
        return min(max(Int((offset / stride).rounded()), 0), count - 1)
    }

    /// The region that shows every coordinate with some room around them. Nil when there are none.
    /// `smallest` keeps a single place from zooming all the way in.
    static func region(fitting coordinates: [CLLocationCoordinate2D], room: Double = 1.6, smallest: Double = 0.01) -> MKCoordinateRegion? {
        let valid = coordinates.filter { $0.latitude.isFinite && $0.longitude.isFinite }
        let latitudes = valid.map(\.latitude)
        let longitudes = valid.map(\.longitude)
        guard let south = latitudes.min(), let north = latitudes.max(),
              let west = longitudes.min(), let east = longitudes.max() else { return nil }

        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (south + north) / 2, longitude: (west + east) / 2),
            span: MKCoordinateSpan(
                latitudeDelta: min(max((north - south) * room, smallest), 180),
                longitudeDelta: min(max((east - west) * room, smallest), 360)
            )
        )
    }
}

/// A map with a carousel of cards at the bottom, one card per place, kept in sync both ways.
///
/// Swiping to a card selects its place, enlarges its marker and moves the camera to it. Tapping a
/// marker or a card that peeks at the side scrolls the carousel to that card, and tapping the
/// selected one brings the camera back to its place after the map was panned. The map opens on a
/// region that fits every place. Cards snap one at a time, and the carousel runs from the trailing
/// edge in a right-to-left layout. VoiceOver reads the cards in order, as a list of places. With
/// Reduce Motion on, the camera and the carousel jump instead of moving.
struct MapCardsCarousel: View {
    /// The places, in the order of their cards.
    let places: [MapCardsCarouselPlace]
    /// The id of the place whose card is in the middle, or nil before anything is chosen. Swiping
    /// and tapping write it, and setting it scrolls to its card and moves the camera.
    @Binding var selection: MapCardsCarouselPlace.ID?
    /// The fill of the markers and of the symbol on each card. Their symbols take white or black from it.
    var tint: Color = .blue
    /// How far the camera stands from the selected place, in meters.
    var cameraDistance: Double = 2_400
    /// How much of the cards on either side shows, in points.
    var peek: CGFloat = 24

    private let spacing: CGFloat = 12
    private let shadow = Color.black.opacity(0.2)

    @State private var camera = MapCameraPosition.automatic
    @State private var scroll = ScrollPosition(idType: MapCardsCarouselPlace.ID.self)
    @State private var phase = ScrollPhase.idle
    @State private var centeredIndex = 0
    @State private var width: CGFloat = 0
    @ScaledMetric(relativeTo: .body) private var markerSize = 32.0
    @ScaledMetric(relativeTo: .title2) private var tileSize = 56.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var cardWidth: CGFloat {
        max(min(width - (peek + spacing) * 2, 420), 0)
    }

    var body: some View {
        Map(position: $camera) {
            ForEach(places) { place in
                Annotation(coordinate: place.coordinate, anchor: .bottom) {
                    marker(place)
                } label: {
                    Text(place.name)
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .safeAreaInset(edge: .bottom) { carousel }
        .onAppear {
            guard let region = MapCardsCarouselLogic.region(fitting: places.map(\.coordinate)) else { return }
            camera = .region(region)
        }
        .onChange(of: selection) { _, id in
            show(id)
        }
    }

    private var carousel: some View {
        let stride = cardWidth + spacing
        let count = places.count

        return ScrollView(.horizontal) {
            HStack(spacing: spacing) {
                ForEach(places) { place in
                    card(place)
                        .frame(width: cardWidth)
                        .id(place.id)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .contentMargins(.horizontal, max((width - cardWidth) / 2, 0), for: .scrollContent)
        .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne))
        .scrollPosition($scroll, anchor: .center)
        .onScrollPhaseChange { _, newPhase in
            phase = newPhase
        }
        .onScrollGeometryChange(for: Int.self) { geometry in
            MapCardsCarouselLogic.index(forOffset: geometry.contentOffset.x + geometry.contentInsets.leading, stride: stride, count: count)
        } action: { _, index in
            // Only a swipe selects. A scroll the component starts passes the cards in between.
            guard phase == .interacting || phase == .decelerating, places.indices.contains(index) else { return }
            centeredIndex = index
            selection = places[index].id
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .task(id: width) {
            guard width > 0, let index = places.firstIndex(where: { $0.id == selection }) else { return }
            centeredIndex = index
            scroll.scrollTo(id: places[index].id, anchor: .center)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Places")
    }

    private func show(_ id: MapCardsCarouselPlace.ID?) {
        guard let index = places.firstIndex(where: { $0.id == id }) else { return }
        let place = places[index]

        if index != centeredIndex {
            centeredIndex = index
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.45)) {
                scroll.scrollTo(id: place.id, anchor: .center)
            }
        }
        withAnimation(reduceMotion ? nil : .smooth(duration: 1.2)) {
            camera = .camera(MapCamera(centerCoordinate: place.coordinate, distance: cameraDistance, heading: 0, pitch: 45))
        }
    }

    private func select(_ id: MapCardsCarouselPlace.ID) {
        if selection == id {
            show(id)
        } else {
            selection = id
        }
    }

    private func marker(_ place: MapCardsCarouselPlace) -> some View {
        let isSelected = place.id == selection

        return Button {
            select(place.id)
        } label: {
            Image(systemName: place.systemImage)
                .font(.footnote.weight(.bold))
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .foregroundStyle(MapCardsCarouselContrastingForeground(background: tint))
                .frame(width: min(markerSize, 40), height: min(markerSize, 40))
                .background(tint.gradient, in: .circle)
                .overlay { Circle().stroke(.white, lineWidth: 2) }
                .shadow(color: shadow, radius: 4, y: 2)
                .scaleEffect(isSelected ? 1.5 : 0.8, anchor: .bottom)
                .frame(minWidth: 44, minHeight: 44, alignment: .bottom)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.4), value: isSelected)
        .accessibilityLabel(Text(place.name))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func card(_ place: MapCardsCarouselPlace) -> some View {
        let isSelected = place.id == selection

        return Button {
            select(place.id)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: place.systemImage)
                        .font(.title2)
                        .foregroundStyle(MapCardsCarouselContrastingForeground(background: tint))
                        .frame(width: tileSize, height: tileSize)
                        .background(tint.gradient, in: .rect(cornerRadius: 14))
                        .accessibilityHidden(true)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(place.name)
                        .font(.headline)
                    Text(place.detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Label {
                        Text(place.rating, format: .number.precision(.fractionLength(1)))
                    } icon: {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.orange)
                    }
                    .font(.subheadline.weight(.semibold))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Rated \(place.rating, format: .number.precision(.fractionLength(1))) out of 5"))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 24))
            .shadow(color: shadow, radius: 10, y: 4)
            .contentShape(.rect(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct MapCardsCarouselContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct MapCardsCarouselDemo: View {
    private let places = [
        MapCardsCarouselPlace(id: "lantern", name: "Lantern Hill", detail: "The highest lookout, with the whole old town at your feet.", systemImage: "sun.horizon.fill", rating: 4.9, latitude: 38.7193, longitude: -9.1327),
        MapCardsCarouselPlace(id: "pines", name: "Pine Terrace", detail: "Shade under umbrella pines, facing the castle walls.", systemImage: "tree.fill", rating: 4.7, latitude: 38.7163, longitude: -9.1316),
        MapCardsCarouselPlace(id: "ramparts", name: "Old Ramparts", detail: "Walk along the walls at sunset for the widest view.", systemImage: "flag.fill", rating: 4.6, latitude: 38.7139, longitude: -9.1335),
        MapCardsCarouselPlace(id: "tiles", name: "Tiled Balcony", detail: "Blue tiles, a flowering arch and the river beyond.", systemImage: "square.grid.3x3.fill", rating: 4.8, latitude: 38.7118, longitude: -9.1302),
        MapCardsCarouselPlace(id: "garden", name: "Garden Belvedere", detail: "Quiet benches looking across the valley to the hills.", systemImage: "leaf.fill", rating: 4.5, latitude: 38.7155, longitude: -9.1446),
        MapCardsCarouselPlace(id: "harbor", name: "Harbor Steps", detail: "Steep steps down to the water, best at dusk.", systemImage: "ferry.fill", rating: 4.4, latitude: 38.7096, longitude: -9.1478),
    ]

    @State private var selection: String? = "lantern"
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        MapCardsCarousel(places: places, selection: $selection, tint: .teal)
            .safeAreaInset(edge: .top) {
                VStack(spacing: 2) {
                    Text("City viewpoints")
                        .font(.headline)
                    Text("Six lookouts across the old town")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: .rect(cornerRadius: 20))
                .padding(.top, 8)
            }
            .gesture(DemoTouchObserver { isAutoPlaying = false })
            .task {
                guard !reduceMotion else { return }
                while isAutoPlaying {
                    try? await Task.sleep(for: .seconds(1.9))
                    guard !Task.isCancelled, isAutoPlaying else { return }
                    let index = places.firstIndex { $0.id == selection } ?? 0
                    selection = places[(index + 1) % places.count].id
                }
            }
    }
}

/// Only for this demo: it sees every touch begin and lets it through to what was touched.
private struct DemoTouchObserver: UIGestureRecognizerRepresentable {
    let onTouch: () -> Void

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let recognizer = Recognizer()
        recognizer.onTouch = onTouch
        return recognizer
    }

    final class Recognizer: UIGestureRecognizer {
        var onTouch: () -> Void = {}

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            super.touchesBegan(touches, with: event)
            onTouch()
            state = .failed
        }
    }
}

#Preview {
    MapCardsCarouselDemo()
}
