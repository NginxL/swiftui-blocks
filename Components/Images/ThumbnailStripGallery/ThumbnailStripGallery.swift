// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A paged gallery of pictures with a strip of thumbnails under it, kept in sync both ways.
///
/// Swiping the pictures slides a ring along the strip and scrolls it to keep the current
/// thumbnail centered; tapping a thumbnail pages to its picture. A counter on the picture reads
/// "3 of 8". In a right-to-left layout the order and the paging are mirrored. With Reduce Motion
/// on, the pictures and the ring jump instead of sliding. VoiceOver reads the pictures as one
/// adjustable element, and each thumbnail as a button with its position.
struct ThumbnailStripGallery<Item, Page: View, Thumbnail: View>: View {
    /// The pictures, in order.
    let items: [Item]
    /// The index of the picture shown.
    ///
    /// The gallery writes it after a swipe or a tap, and pages to an index set from outside,
    /// clamped to the items.
    @Binding var selection: Int
    /// What VoiceOver calls the pictures, like "Product photos".
    var label: LocalizedStringResource = "Pictures"
    /// The color of the ring around the current thumbnail.
    var ringColor: Color = .primary
    /// Builds a picture, as wide as the gallery and as tall as the room above the strip.
    @ViewBuilder var page: (Item) -> Page
    /// Builds a thumbnail, cropped to a rounded square.
    @ViewBuilder var thumbnail: (Item) -> Thumbnail

    @State private var pagerPosition = ScrollPosition(idType: Int.self)
    @State private var stripPosition = ScrollPosition(idType: Int.self)
    @State private var visibleIndex = 0
    @State private var isUserScrolling = false

    @ScaledMetric(relativeTo: .body) private var scaledThumbnailSize = 56.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let spacing = 10.0
    private let ringInset = 5.0
    private let cornerRadius = 10.0

    private var current: Int { ThumbnailStripGalleryLogic.clamped(selection, count: items.count) }
    private var thumbnailSize: CGFloat { min(scaledThumbnailSize, 84) }

    var body: some View {
        VStack(spacing: 12) {
            pager
            strip
        }
        .onAppear {
            visibleIndex = current
            pagerPosition.scrollTo(id: current)
            stripPosition.scrollTo(id: current, anchor: .center)
        }
        .onChange(of: current) { _, index in
            withAnimation(reduceMotion ? nil : .snappy) {
                stripPosition.scrollTo(id: index, anchor: .center)
            }
            guard !isUserScrolling else { return }
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.45)) {
                pagerPosition.scrollTo(id: index)
            }
        }
    }

    private var pager: some View {
        let count = items.count

        return ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(items.indices, id: \.self) { index in
                    page(items[index])
                        .containerRelativeFrame([.horizontal, .vertical])
                        .clipped()
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.paging)
        .scrollPosition($pagerPosition)
        .onScrollGeometryChange(for: Int.self) { geometry in
            ThumbnailStripGalleryLogic.index(
                offset: geometry.contentOffset.x,
                width: geometry.containerSize.width,
                count: count
            )
        } action: { _, index in
            visibleIndex = index
            if isUserScrolling { selection = index }
        }
        .onScrollPhaseChange { oldPhase, phase in
            isUserScrolling = phase == .tracking || phase == .interacting || phase == .decelerating
            if oldPhase != .idle, phase == .idle, selection != visibleIndex { selection = visibleIndex }
        }
        .overlay(alignment: .bottomTrailing) {
            if !items.isEmpty { counter }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text("\(current + 1) of \(count)"))
        .accessibilityAdjustableAction { direction in
            let target = direction == .increment ? current + 1 : current - 1
            selection = ThumbnailStripGalleryLogic.clamped(target, count: count)
        }
        .accessibilityHidden(items.isEmpty)
    }

    private var counter: some View {
        Text("\(current + 1) of \(items.count)")
            .font(.footnote.weight(.semibold).monospacedDigit())
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.regularMaterial, in: .capsule)
            .padding(12)
            .accessibilityHidden(true)
    }

    private var strip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: spacing) {
                ForEach(items.indices, id: \.self) { index in
                    thumbnailButton(index)
                }
            }
            .scrollTargetLayout()
            .padding(ringInset)
            .overlay(alignment: .leading) {
                if !items.isEmpty { ring }
            }
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition($stripPosition)
        .contentMargins(.horizontal, 16, for: .scrollContent)
    }

    private func thumbnailButton(_ index: Int) -> some View {
        Button {
            selection = index
        } label: {
            thumbnail(items[index])
                .frame(width: thumbnailSize, height: thumbnailSize)
                .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
                .opacity(index == current ? 1 : 0.6)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Picture \(index + 1) of \(items.count)"))
        .accessibilityAddTraits(index == current ? .isSelected : [])
    }

    private var ring: some View {
        RoundedRectangle(cornerRadius: cornerRadius + ringInset, style: .continuous)
            .strokeBorder(ringColor, lineWidth: 2.5)
            .frame(width: thumbnailSize + ringInset * 2, height: thumbnailSize + ringInset * 2)
            .offset(x: CGFloat(current) * (thumbnailSize + spacing))
            .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: current)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

nonisolated enum ThumbnailStripGalleryLogic {
    /// The page a pager shows at a scroll offset, rounded to the nearest page and clamped to the pages.
    static func index(offset: CGFloat, width: CGFloat, count: Int) -> Int {
        let page = (offset / width).rounded()
        guard count > 0, width > 0, page.isFinite else { return 0 }
        return clamped(Int(min(max(page, 0), CGFloat(count - 1))), count: count)
    }

    /// An index kept within `0..<count`, or 0 when there is nothing to show.
    static func clamped(_ index: Int, count: Int) -> Int {
        min(max(index, 0), max(count - 1, 0))
    }
}

// MARK: - Demo

struct ThumbnailStripGalleryDemo: View {
    private struct Shot {
        let symbol: String
        let colors: [Color]
        let tilt: Double
    }

    private let shots = [
        Shot(symbol: "headphones", colors: [.indigo, .purple], tilt: 0),
        Shot(symbol: "headphones", colors: [.orange, .pink], tilt: -18),
        Shot(symbol: "waveform", colors: [.teal, .blue], tilt: 0),
        Shot(symbol: "battery.100percent.bolt", colors: [.green, .teal], tilt: 0),
        Shot(symbol: "mic.fill", colors: [.red, .orange], tilt: 12),
        Shot(symbol: "music.note", colors: [.purple, .pink], tilt: -8),
        Shot(symbol: "ear", colors: [.mint, .cyan], tilt: 0),
        Shot(symbol: "hand.tap.fill", colors: [.gray, .black], tilt: 0),
    ]

    @State private var selection = 0
    @State private var isInBag = false
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ThumbnailStripGallery(items: shots, selection: $selection, label: "Product photos") { shot in
                    picture(shot, symbolSize: 150)
                } thumbnail: { shot in
                    picture(shot, symbolSize: 24)
                }
                .frame(height: 540)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Wireless Audio")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text("Halo Over-Ear Headphones")
                        .font(.title2.bold())
                    Text(249.formatted(.currency(code: "USD").precision(.fractionLength(0))))
                        .font(.title3)
                }
                .padding(.horizontal, 20)

                Button {
                    isInBag.toggle()
                } label: {
                    Label(isInBag ? "Added to Bag" : "Add to Bag", systemImage: isInBag ? "checkmark" : "bag")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.horizontal, 20)
            }
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.1))
                guard !Task.isCancelled, isAutoPlaying else { return }
                selection = (selection + 1) % shots.count
            }
        }
    }

    private func picture(_ shot: Shot, symbolSize: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: shot.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: shot.symbol)
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .shadow(color: .black.opacity(0.2), radius: symbolSize / 10, y: symbolSize / 20)
                .rotationEffect(.degrees(shot.tilt))
        }
        .accessibilityHidden(true)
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
    ThumbnailStripGalleryDemo()
}
