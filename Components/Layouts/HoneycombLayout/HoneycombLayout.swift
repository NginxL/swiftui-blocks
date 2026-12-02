// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A layout that packs its views as hexagons in rows that interlock, like a honeycomb.
///
/// Every row holds as many cells as fit the width, and the rows in between hold one fewer,
/// shifted by half a cell, so the whole comb stays centered. Each view is offered a pointy-top
/// hexagon's frame: `cellSize` wide and `cellSize` × 2/√3 tall. Clip it with
/// ``HoneycombLayoutHexagon`` and, inside a scroll view, add ``honeycombLayoutFocus(minimumScale:)``
/// to grow the cells near the middle.
///
/// Right-to-left mirrors the rows, so the first cell sits at the top trailing corner. VoiceOver
/// reads the cells in row order, each with its own label.
struct HoneycombLayout: Layout {
    /// The width of each hexagon, from one flat side to the other, in points.
    var cellSize: CGFloat = 88
    /// The gap between neighbouring hexagons, in points.
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = fittingWidth(proposal.width, count: subviews.count)
        return CGSize(
            width: width,
            height: HoneycombLayoutLogic.height(count: subviews.count, width: width, cellSize: cellSize, spacing: spacing)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cell = ProposedViewSize(width: cellSize, height: HoneycombLayoutLogic.cellHeight(width: cellSize))
        let centers = HoneycombLayoutLogic.centers(count: subviews.count, width: bounds.width, cellSize: cellSize, spacing: spacing)

        for (subview, center) in zip(subviews, centers) {
            subview.place(at: CGPoint(x: bounds.minX + center.x, y: bounds.minY + center.y), anchor: .center, proposal: cell)
        }
    }

    private func fittingWidth(_ proposed: CGFloat?, count: Int) -> CGFloat {
        if let proposed, proposed.isFinite { return proposed }
        return max(CGFloat(count) * (cellSize + spacing) - spacing, 0)
    }
}

/// A pointy-top hexagon with rounded corners, the shape of a cell of ``HoneycombLayout``.
///
/// It fills the rectangle it is given: in a frame that ``HoneycombLayout`` offers, it is a
/// regular hexagon.
nonisolated struct HoneycombLayoutHexagon: Shape {
    /// The radius of the rounded corners, in points, up to a quarter of the shorter side.
    var cornerRadius: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        guard !rect.isEmpty else { return Path() }
        let quarter = rect.height / 4
        let corners = [
            CGPoint(x: rect.midX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY + quarter),
            CGPoint(x: rect.maxX, y: rect.maxY - quarter),
            CGPoint(x: rect.midX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.maxY - quarter),
            CGPoint(x: rect.minX, y: rect.minY + quarter),
        ]
        let radius = min(max(cornerRadius, 0), min(rect.width, rect.height) / 4)

        var path = Path()
        path.move(to: CGPoint(x: (corners[5].x + corners[0].x) / 2, y: (corners[5].y + corners[0].y) / 2))
        for index in corners.indices {
            path.addArc(tangent1End: corners[index], tangent2End: corners[(index + 1) % corners.count], radius: radius)
        }
        path.closeSubpath()
        return path
    }
}

extension View {
    /// Scales the view by its distance to the middle of the scroll view it is in, like the bubbles of a launcher.
    ///
    /// The view keeps its full size in the middle and shrinks toward `minimumScale` as it nears
    /// any edge of the scroll view. Apply it to each cell of a ``HoneycombLayout``. It only scales
    /// down, so the cells never overlap. With Reduce Motion on, and outside a scroll view, the
    /// view keeps its full size.
    ///
    /// - Parameter minimumScale: The scale at the edges of the scroll view and beyond, from 0 to 1.
    func honeycombLayoutFocus(minimumScale: CGFloat = 0.5) -> some View {
        modifier(HoneycombLayoutFocus(minimumScale: minimumScale))
    }
}

private struct HoneycombLayoutFocus: ViewModifier {
    let minimumScale: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let minimumScale = reduceMotion ? 1 : minimumScale
        content.visualEffect { content, proxy in
            content.scaleEffect(HoneycombLayoutLogic.scale(in: proxy, minimumScale: minimumScale))
        }
    }
}

nonisolated enum HoneycombLayoutLogic {
    /// The height of a pointy-top hexagon over its width, 2/√3.
    static let heightRatio = 2 / 3.squareRoot()

    static func cellHeight(width: CGFloat) -> CGFloat {
        width * heightRatio
    }

    /// The cells of a long row: as many as fit the width, and at least one.
    static func columns(width: CGFloat, cellSize: CGFloat, spacing: CGFloat) -> Int {
        let pitch = cellSize + spacing
        guard width.isFinite, pitch > 0 else { return 1 }
        return max(Int(((width + spacing) / pitch).rounded(.down)), 1)
    }

    /// The center of each cell, from the top leading corner of a comb `width` wide.
    ///
    /// Long rows alternate with rows one cell shorter, shifted by half a cell, and the rows sit
    /// so that every pair of neighbours is one cell and one spacing apart. A single column stacks.
    static func centers(count: Int, width: CGFloat, cellSize: CGFloat, spacing: CGFloat) -> [CGPoint] {
        guard count > 0 else { return [] }
        let cellHeight = cellHeight(width: cellSize)
        let columns = columns(width: width, cellSize: cellSize, spacing: spacing)
        guard columns > 1 else {
            return (0..<count).map { CGPoint(x: width / 2, y: cellHeight / 2 + CGFloat($0) * (cellHeight + spacing)) }
        }

        let pitch = cellSize + spacing
        let rowPitch = pitch * 3.squareRoot() / 2
        let firstX = (width - CGFloat(columns) * pitch + spacing) / 2 + cellSize / 2
        var centers: [CGPoint] = []
        var row = 0
        while centers.count < count {
            let isShifted = row % 2 == 1
            let cellsInRow = min(isShifted ? columns - 1 : columns, count - centers.count)
            let startX = firstX + (isShifted ? pitch / 2 : 0)
            let y = cellHeight / 2 + CGFloat(row) * rowPitch
            for column in 0..<cellsInRow {
                centers.append(CGPoint(x: startX + CGFloat(column) * pitch, y: y))
            }
            row += 1
        }
        return centers
    }

    /// The height of the comb, from the top of the first row to the bottom of the last.
    static func height(count: Int, width: CGFloat, cellSize: CGFloat, spacing: CGFloat) -> CGFloat {
        guard let last = centers(count: count, width: width, cellSize: cellSize, spacing: spacing).last else { return 0 }
        return last.y + cellHeight(width: cellSize) / 2
    }

    /// How far a cell is from the middle of its container: 0 in the middle, 1 at the middle of any edge.
    static func distance(of offset: CGSize, in container: CGSize) -> CGFloat {
        guard container.width > 0, container.height > 0 else { return 0 }
        return hypot(offset.width / (container.width / 2), offset.height / (container.height / 2))
    }

    /// The scale of a cell at a ``distance(of:in:)``: 1 in the middle, easing to `minimumScale` at the edges.
    static func scale(distance: CGFloat, minimumScale: CGFloat) -> CGFloat {
        let minimum = min(max(minimumScale, 0), 1)
        guard distance.isFinite else { return 1 }
        let progress = min(abs(distance), 1)
        return 1 - (1 - minimum) * progress * progress
    }

    static func scale(in proxy: GeometryProxy, minimumScale: CGFloat) -> CGFloat {
        guard minimumScale < 1, let scrollBounds = proxy.bounds(of: .scrollView) else { return 1 }
        let offset = CGSize(width: scrollBounds.midX - proxy.size.width / 2, height: scrollBounds.midY - proxy.size.height / 2)
        return scale(distance: distance(of: offset, in: scrollBounds.size), minimumScale: minimumScale)
    }
}

// MARK: - Demo

private struct HoneycombLayoutDemoApp: Identifiable {
    let id: Int
    let name: String
    let symbol: String
    let color: Color
}

struct HoneycombLayoutDemo: View {
    private static let apps: [HoneycombLayoutDemoApp] = {
        let entries = [
            ("Music", "music.note"), ("Photos", "photo.fill"), ("Maps", "map.fill"), ("Mail", "envelope.fill"),
            ("Notes", "note.text"), ("Weather", "cloud.sun.fill"), ("Health", "heart.fill"), ("Clock", "clock.fill"),
            ("Camera", "camera.fill"), ("Calendar", "calendar"), ("Messages", "message.fill"), ("Phone", "phone.fill"),
            ("Settings", "gearshape.fill"), ("Books", "book.fill"), ("Games", "gamecontroller.fill"), ("Shop", "cart.fill"),
            ("Wallet", "creditcard.fill"), ("Fitness", "flame.fill"), ("Garden", "leaf.fill"), ("Travel", "airplane"),
            ("Drive", "car.fill"), ("Ride", "bicycle"), ("Steps", "figure.walk"), ("Sleep", "moon.stars.fill"),
            ("Water", "drop.fill"), ("Energy", "bolt.fill"), ("Home", "house.fill"), ("Ideas", "lightbulb.fill"),
            ("Paint", "paintbrush.fill"), ("Voice", "mic.fill"), ("Podcasts", "headphones"), ("TV", "tv.fill"),
            ("Movies", "film.fill"), ("News", "newspaper.fill"), ("Browser", "globe"), ("Passwords", "lock.fill"),
            ("Favorites", "star.fill"), ("Gifts", "gift.fill"), ("Pets", "pawprint.fill"),
        ]
        let colors: [Color] = [.pink, .orange, .green, .blue, .purple, .teal, .red, .indigo, .mint, .cyan]
        return entries.enumerated().map { index, entry in
            HoneycombLayoutDemoApp(id: index, name: entry.0, symbol: entry.1, color: colors[index % colors.count])
        }
    }()

    @State private var position = ScrollPosition(y: 0)
    @State private var maxOffset: CGFloat = 0
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true

    @ScaledMetric(relativeTo: .title) private var scaledCell = 88.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let cellSize = min(scaledCell, 150)

        ScrollView {
            HoneycombLayout(cellSize: cellSize, spacing: 8) {
                ForEach(Self.apps) { app in
                    Button {
                        withAnimation(reduceMotion ? nil : .smooth) { position.scrollTo(id: app.id, anchor: .center) }
                    } label: {
                        Image(systemName: app.symbol)
                            .font(.system(size: cellSize * 0.36, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(app.color.gradient)
                            .clipShape(HoneycombLayoutHexagon(cornerRadius: cellSize * 0.16))
                            .contentShape(HoneycombLayoutHexagon())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(app.name)
                    .honeycombLayoutFocus()
                }
            }
            .padding(.horizontal, 12)
        }
        .contentMargins(.vertical, 120, for: .scrollContent)
        .scrollIndicators(.hidden)
        .scrollPosition($position)
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            max(geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom - geometry.visibleRect.height, 0)
        } action: { _, newValue in
            maxOffset = newValue
        }
        .background {
            LinearGradient(colors: [.indigo.opacity(0.16), .teal.opacity(0.12)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            await autoScroll()
        }
    }

    private func autoScroll() async {
        var offset = 0.0
        var direction = 1.0
        while isAutoPlaying {
            try? await Task.sleep(for: .milliseconds(16))
            guard !Task.isCancelled, isAutoPlaying else { return }
            offset += direction * 0.9
            if offset >= maxOffset || offset <= 0 {
                offset = min(max(offset, 0), maxOffset)
                direction = -direction
            }
            position.scrollTo(y: offset)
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
    HoneycombLayoutDemo()
}
