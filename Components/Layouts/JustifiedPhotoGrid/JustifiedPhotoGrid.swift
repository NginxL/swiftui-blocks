// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A layout that fills each row with items of one height, like the grid of a photo library.
///
/// Every item keeps the aspect ratio it declares with ``justifiedPhotoGridAspectRatio(_:)``, and
/// every row is scaled so that it spans the width exactly. A row is never taller than twice
/// `rowHeight`, and only an item wider than the whole row at `rowHeight`, like a panorama, makes it
/// much shorter than half of it: such an item gets a row to itself unless the row before it is
/// less than half full. The last row keeps `rowHeight` and starts at the leading edge instead of
/// stretching.
///
/// Each item is offered exactly the frame it gets, so give it content that fills any size, such as
/// an image with `scaledToFill()` and `clipped()`. Put the grid in a vertical `ScrollView`. It
/// flows again whenever its width changes, on rotation or resize. Right-to-left mirrors the rows,
/// and VoiceOver reads the items in the order they were given, which is the order of the rows.
struct JustifiedPhotoGrid: Layout {
    /// The height a row aims for, in points, at least 1. Full rows grow or shrink from it to span the width.
    var rowHeight: CGFloat = 120
    /// The gap between items and between rows, in points. A negative value counts as zero.
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let frames = frames(for: subviews, width: width)
        return CGSize(
            width: width.isFinite ? max(0, width) : frames.map(\.maxX).max() ?? 0,
            height: frames.map(\.maxY).max() ?? 0
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(for: subviews, width: bounds.width)) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func frames(for subviews: Subviews, width: CGFloat) -> [CGRect] {
        JustifiedPhotoGridLogic.frames(
            aspectRatios: subviews.map { $0[JustifiedPhotoGridAspectRatioKey.self] },
            width: width,
            targetHeight: rowHeight,
            spacing: spacing
        )
    }
}

nonisolated private struct JustifiedPhotoGridAspectRatioKey: LayoutValueKey {
    static let defaultValue: CGFloat = 1
}

extension View {
    /// Declares the aspect ratio this item keeps inside a ``JustifiedPhotoGrid``.
    ///
    /// - Parameter aspectRatio: The width of the item over its height, such as 1.5 for a landscape
    ///   photo taken at 3:2. An item without one, or with zero, a negative or an infinite value, is square.
    func justifiedPhotoGridAspectRatio(_ aspectRatio: CGFloat) -> some View {
        layoutValue(key: JustifiedPhotoGridAspectRatioKey.self, value: aspectRatio)
    }
}

nonisolated enum JustifiedPhotoGridLogic {
    struct Row: Equatable {
        var items: Range<Int>
        var height: CGFloat
        var isJustified: Bool
    }

    /// The tallest a full row may stretch, as a multiple of the target height.
    private static let maximumStretch: CGFloat = 2

    /// Breaks the items into rows, in order.
    ///
    /// A row closes as soon as its items, scaled to span `width`, are no taller than the target.
    /// When the item that fills it lands the row further from the target than the row without it,
    /// that item starts the next row instead. A width that is not finite gives one row at the target.
    static func rows(aspectRatios: [CGFloat], width: CGFloat, targetHeight: CGFloat, spacing: CGFloat) -> [Row] {
        let ratios = aspectRatios.map(validRatio)
        let target = targetHeight.isFinite ? max(1, targetHeight) : 1
        let gap = validGap(spacing)
        guard width.isFinite else {
            return ratios.isEmpty ? [] : [Row(items: ratios.indices, height: target, isJustified: false)]
        }

        func justifiedHeight(_ ratioSum: CGFloat, count: Int) -> CGFloat {
            max(0, width - gap * CGFloat(count - 1)) / ratioSum
        }
        func misfit(_ height: CGFloat) -> CGFloat {
            height > 0 ? max(height / target, target / height) : .infinity
        }

        var rows: [Row] = []
        var start = 0
        var ratioSum: CGFloat = 0
        for (index, ratio) in ratios.enumerated() {
            if index > start {
                let without = justifiedHeight(ratioSum, count: index - start)
                let with = justifiedHeight(ratioSum + ratio, count: index - start + 1)
                let isVeryWide = ratio * target >= width
                if with <= target, without <= target * maximumStretch, isVeryWide || misfit(without) <= misfit(with) {
                    rows.append(Row(items: start..<index, height: without, isJustified: true))
                    start = index
                    ratioSum = 0
                }
            }
            ratioSum += ratio
            let height = justifiedHeight(ratioSum, count: index - start + 1)
            if height <= target {
                rows.append(Row(items: start..<(index + 1), height: height, isJustified: true))
                start = index + 1
                ratioSum = 0
            }
        }
        if start < ratios.count {
            rows.append(Row(items: start..<ratios.count, height: target, isJustified: false))
        }
        return rows
    }

    /// The frame of each item, from the top leading corner. A full row ends exactly at `width`.
    static func frames(aspectRatios: [CGFloat], width: CGFloat, targetHeight: CGFloat, spacing: CGFloat) -> [CGRect] {
        let gap = validGap(spacing)
        var frames: [CGRect] = []
        var y: CGFloat = 0
        for row in rows(aspectRatios: aspectRatios, width: width, targetHeight: targetHeight, spacing: spacing) {
            var x: CGFloat = 0
            for index in row.items {
                let isLastOfFullRow = row.isJustified && index == row.items.upperBound - 1
                let itemWidth = isLastOfFullRow ? max(0, width - x) : validRatio(aspectRatios[index]) * row.height
                frames.append(CGRect(x: x, y: y, width: itemWidth, height: row.height))
                x += itemWidth + gap
            }
            y += row.height + gap
        }
        return frames
    }

    private static func validRatio(_ ratio: CGFloat) -> CGFloat {
        ratio.isFinite && ratio > 0 ? ratio : 1
    }

    private static func validGap(_ spacing: CGFloat) -> CGFloat {
        spacing.isFinite ? max(0, spacing) : 0
    }
}

// MARK: - Demo

private struct JustifiedPhotoGridDemoPicture: Identifiable {
    let id: Int
    let title: String
    let symbol: String
    let colors: [Color]
    let aspectRatio: CGFloat

    var shape: String {
        switch aspectRatio {
        case 2.5...: "panorama"
        case 1.05...: "landscape"
        case ..<0.95: "portrait"
        default: "square"
        }
    }
}

struct JustifiedPhotoGridDemo: View {
    private static let subjects: [(title: String, symbol: String, colors: [Color])] = [
        ("Mountains", "mountain.2.fill", [.indigo, .cyan]),
        ("Forest", "tree.fill", [.green, .mint]),
        ("Sunset", "sun.horizon.fill", [.orange, .pink]),
        ("Lake", "water.waves", [.blue, .teal]),
        ("Night sky", "moon.stars.fill", [.indigo, .purple]),
        ("Flowers", "camera.macro", [.pink, .purple]),
        ("Clouds", "cloud.sun.fill", [.cyan, .indigo]),
        ("City", "building.2.fill", [.gray, .indigo]),
        ("Birds", "bird.fill", [.yellow, .orange]),
        ("Beach", "beach.umbrella.fill", [.cyan, .yellow]),
    ]

    private static let aspectRatios: [CGFloat] = [
        1.5, 0.75, 1.33, 1, 0.66, 1.78, 0.8, 3.6, 1.25, 0.75,
        1.5, 1, 0.56, 1.33, 1.6, 0.8, 1.5, 2, 0.75, 1,
        1.33, 0.66, 1.5, 1.78, 0.9, 1.25, 2.2, 0.75, 1.5, 1,
    ]

    private static let pictures = aspectRatios.enumerated().map { index, ratio in
        let subject = subjects[(index * 3) % subjects.count]
        return JustifiedPhotoGridDemoPicture(
            id: index,
            title: subject.title,
            symbol: subject.symbol,
            colors: index.isMultiple(of: 2) ? subject.colors : subject.colors.reversed(),
            aspectRatio: ratio
        )
    }

    private static let autoPlayHeights: [CGFloat] = [170, 90, 140]

    @State private var rowHeight: CGFloat = 120
    @State private var step = 0
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rowHeightBinding: Binding<CGFloat> {
        Binding(get: { rowHeight }, set: { newValue in
            isAutoPlaying = false
            rowHeight = newValue
        })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Recents")
                        .font(.largeTitle.bold())
                    Text("Weekend walks, from the hills to the coast")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)

                JustifiedPhotoGrid(rowHeight: rowHeight, spacing: 4) {
                    ForEach(Self.pictures) { picture in
                        pictureView(picture)
                            .justifiedPhotoGridAspectRatio(picture.aspectRatio)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 12) {
                Image(systemName: "square.grid.3x3.fill")
                    .accessibilityHidden(true)
                Slider(value: rowHeightBinding, in: 70...200) {
                    Text("Row height")
                }
                .accessibilityValue(Text("\(Int(rowHeight)) points"))
                Image(systemName: "square.grid.2x2.fill")
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.regularMaterial, in: .capsule)
            .padding(.horizontal, 24)
            .padding(.bottom, 8)
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task(id: isAutoPlaying && !reduceMotion) {
            guard isAutoPlaying, !reduceMotion else { return }
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, isAutoPlaying else { return }
                let target = Self.autoPlayHeights[step]
                // Moves like a drag on the slider, so every frame shows settled rows instead of tiles mid-flight.
                while rowHeight != target {
                    try? await Task.sleep(for: .seconds(0.03))
                    guard !Task.isCancelled, isAutoPlaying else { return }
                    rowHeight += min(max(target - rowHeight, -3), 3)
                }
                step = (step + 1) % Self.autoPlayHeights.count
            }
        }
    }

    private func pictureView(_ picture: JustifiedPhotoGridDemoPicture) -> some View {
        LinearGradient(colors: picture.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                Image(systemName: picture.symbol)
                    .font(.system(size: 26))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .clipShape(.rect(cornerRadius: 6, style: .continuous))
            .accessibilityElement()
            .accessibilityLabel(Text("\(picture.title), \(picture.shape)"))
            .accessibilityAddTraits(.isImage)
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
    JustifiedPhotoGridDemo()
}
