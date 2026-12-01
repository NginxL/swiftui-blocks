// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A message-style photo collage that lays its tiles out in a mosaic chosen by their count.
///
/// One tile fills the collage, two split it side by side, three are a large tile beside two
/// stacked ones, and four make a grid. Five or more are a large tile beside a grid of the rest.
/// Past ``maximumTiles``, the last tile shown is covered with a plus-N label for the tiles left
/// out. The collage fills the size its container offers; offered no height, as in a scroll
/// view, it is square. The mosaic mirrors right to left, so the large tile stays on the
/// leading side. VoiceOver reads each tile with its position among all the tiles, and the last
/// one with the count of those hidden.
struct PhotoCollageGrid<Content: View>: View {
    /// The gap between tiles, in points.
    var spacing: CGFloat = 3
    /// The most tiles shown, at least 1. The rest are counted on the last tile shown.
    var maximumTiles = 5
    /// The corner radius of the collage, in points.
    var cornerRadius: CGFloat = 18
    /// Called with the index of the tapped tile. The tile with the plus-N label reports its own index.
    var onTap: (Int) -> Void = { _ in }
    /// The tiles, each child one tile, like an `Image` set to fill or a gradient. Give each an accessibility label.
    @ViewBuilder var content: Content

    var body: some View {
        Group(subviews: content) { subviews in
            let visible = PhotoCollageGridLogic.visibleCount(total: subviews.count, maximum: maximumTiles)
            let hidden = PhotoCollageGridLogic.hiddenCount(total: subviews.count, maximum: maximumTiles)

            PhotoCollageGridLayout(spacing: spacing) {
                ForEach(0..<visible, id: \.self) { index in
                    tile(subviews[index], index: index, total: subviews.count, hidden: index == visible - 1 ? hidden : 0)
                }
            }
            .clipShape(.rect(cornerRadius: cornerRadius))
            .accessibilityElement(children: .contain)
        }
    }

    private func tile(_ subview: Subview, index: Int, total: Int, hidden: Int) -> some View {
        Button {
            onTap(index)
        } label: {
            subview
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityValue(hidden > 0 ? Text("\(index + 1) of \(total), \(hidden) more") : Text("\(index + 1) of \(total)"))
        .accessibilitySortPriority(Double(total - index))
        .overlay {
            if hidden > 0 {
                ZStack {
                    Color.black.opacity(0.5)
                    Text("+\(hidden)")
                        .font(.title.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(4)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }
}

/// The mosaic of ``PhotoCollageGrid``, worked out left to right from the top leading corner.
nonisolated enum PhotoCollageGridLogic {
    /// The number of tiles shown out of `total`, with `maximum` read as at least 1.
    static func visibleCount(total: Int, maximum: Int) -> Int {
        max(0, min(total, max(1, maximum)))
    }

    /// The number of tiles left out and counted on the last tile shown.
    static func hiddenCount(total: Int, maximum: Int) -> Int {
        max(0, total) - visibleCount(total: total, maximum: maximum)
    }

    /// The frame of each of `count` tiles in a collage of `size`, with `spacing` between them.
    static func frames(count: Int, in size: CGSize, spacing: CGFloat) -> [CGRect] {
        let bounds = CGRect(origin: .zero, size: size)
        switch count {
        case ..<1:
            return []
        case 1:
            return [bounds]
        case 2:
            return columns(2, in: bounds, spacing: spacing)
        case 4:
            return grid(4, in: bounds, spacing: spacing)
        default:
            let halves = columns(2, in: bounds, spacing: spacing)
            return [halves[0]] + grid(count - 1, in: halves[1], spacing: spacing)
        }
    }

    private static func grid(_ count: Int, in rect: CGRect, spacing: CGFloat) -> [CGRect] {
        let columnCount = Int((Double(count) / Double(count).squareRoot().rounded(.up)).rounded(.up))
        let rowCount = Int((Double(count) / Double(columnCount)).rounded(.up))
        return rows(rowCount, in: rect, spacing: spacing).enumerated().flatMap { row, rowRect in
            columns(min(columnCount, count - row * columnCount), in: rowRect, spacing: spacing)
        }
    }

    private static func columns(_ count: Int, in rect: CGRect, spacing: CGFloat) -> [CGRect] {
        let width = max(0, (rect.width - spacing * CGFloat(count - 1)) / CGFloat(count))
        return (0..<count).map { column in
            CGRect(x: rect.minX + CGFloat(column) * (width + spacing), y: rect.minY, width: width, height: rect.height)
        }
    }

    private static func rows(_ count: Int, in rect: CGRect, spacing: CGFloat) -> [CGRect] {
        let height = max(0, (rect.height - spacing * CGFloat(count - 1)) / CGFloat(count))
        return (0..<count).map { row in
            CGRect(x: rect.minX, y: rect.minY + CGFloat(row) * (height + spacing), width: rect.width, height: height)
        }
    }
}

nonisolated private struct PhotoCollageGridLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? proposal.height ?? 240
        return CGSize(width: width, height: proposal.height ?? width)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = PhotoCollageGridLogic.frames(count: subviews.count, in: bounds.size, spacing: spacing)
        for (subview, frame) in zip(subviews, frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }
}

// MARK: - Demo

private struct PhotoCollageGridDemoPhoto: Identifiable {
    let id: Int
    let name: LocalizedStringResource
    let symbol: String
    let colors: [Color]

    static let all = [
        PhotoCollageGridDemoPhoto(id: 0, name: "Beach", symbol: "beach.umbrella.fill", colors: [.orange, .pink]),
        PhotoCollageGridDemoPhoto(id: 1, name: "Mountains", symbol: "mountain.2.fill", colors: [.teal, .blue]),
        PhotoCollageGridDemoPhoto(id: 2, name: "Forest", symbol: "tree.fill", colors: [.green, .mint]),
        PhotoCollageGridDemoPhoto(id: 3, name: "Sunset", symbol: "sun.horizon.fill", colors: [.pink, .purple]),
        PhotoCollageGridDemoPhoto(id: 4, name: "Lake", symbol: "water.waves", colors: [.cyan, .indigo]),
        PhotoCollageGridDemoPhoto(id: 5, name: "Campfire", symbol: "flame.fill", colors: [.red, .orange]),
        PhotoCollageGridDemoPhoto(id: 6, name: "Night sky", symbol: "moon.stars.fill", colors: [.indigo, .purple]),
        PhotoCollageGridDemoPhoto(id: 7, name: "Picnic", symbol: "basket.fill", colors: [.yellow, .orange]),
        PhotoCollageGridDemoPhoto(id: 8, name: "Bike ride", symbol: "bicycle", colors: [.mint, .teal]),
    ]
}

private struct PhotoCollageGridDemoTile: View {
    let photo: PhotoCollageGridDemoPhoto

    var body: some View {
        LinearGradient(colors: photo.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                Image(systemName: photo.symbol)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .accessibilityElement()
            .accessibilityLabel(Text(photo.name))
    }
}

struct PhotoCollageGridDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var albumCount = 7
    @State private var step = -1
    @State private var opened: LocalizedStringResource?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(spacing: 12) {
                    message(count: 1, first: 3, width: 180, height: 120, isMine: false)
                    message(count: albumCount, first: 0, width: 240, height: 170, isMine: true)
                        .animation(reduceMotion ? nil : .snappy(duration: 0.35), value: albumCount)
                    message(count: 3, first: 4, width: 190, height: 130, isMine: false)
                    message(count: 4, first: 6, width: 140, height: 140, isMine: true)
                }
                .padding(16)
            }

            stepper
        }
        .background(Color(.systemBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            try? await Task.sleep(for: .seconds(1))
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.1))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if !(1...9).contains(albumCount + step) { step = -step }
                albumCount += step
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "person.3.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(.indigo.gradient, in: .circle)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Weekend Trip")
                    .font(.headline)
                Group {
                    if let opened {
                        Text("Opened \(Text(opened))")
                    } else {
                        Text("Tap a photo to open it")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func message(count: Int, first: Int, width: CGFloat, height: CGFloat, isMine: Bool) -> some View {
        let all = PhotoCollageGridDemoPhoto.all
        let photos = (0..<count).map { all[(first + $0) % all.count] }

        return PhotoCollageGrid(onTap: { opened = photos[$0].name }) {
            ForEach(photos) { photo in
                PhotoCollageGridDemoTile(photo: photo)
            }
        }
        .frame(width: width, height: height)
        .padding(4)
        .background(isMine ? AnyShapeStyle(.blue.gradient) : AnyShapeStyle(.fill.tertiary), in: .rect(cornerRadius: 22))
        .frame(maxWidth: .infinity, alignment: isMine ? .trailing : .leading)
    }

    private var stepper: some View {
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())

        return layout {
            Text("Photos in the album: \(albumCount)")
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .leading)
            Stepper(value: $albumCount.animation(reduceMotion ? nil : .snappy(duration: 0.35)), in: 1...9) {
                Text("Photos in the album")
            }
            .labelsHidden()
            .accessibilityValue(Text("\(albumCount)"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.bar)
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
    PhotoCollageGridDemo()
}
