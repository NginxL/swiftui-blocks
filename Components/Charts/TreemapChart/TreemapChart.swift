// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// One rectangle of a ``TreemapChart``.
struct TreemapChartItem: Identifiable, Equatable {
    /// What tells the item apart, and what ``TreemapChart/selection`` holds. Unique in a chart.
    let id: String
    /// The name shown on the tile and in the caption, and read by VoiceOver.
    let title: LocalizedStringResource
    /// The amount the area of the tile is proportional to. Zero, negative and non-finite values
    /// are left out of the chart.
    let value: Double
    /// The fill of the tile. The text over it is white or black, whichever reads better.
    let color: Color
}

/// A treemap: tiles whose areas are proportional to their values, kept close to squares.
///
/// The tiles fill the space the chart is given, largest first from the top leading corner, and
/// show their title and value when they fit, then only the title, then nothing. Tapping a tile
/// selects it, outlines it and shows its value and share of the total in the caption above;
/// tapping it again clears the selection. The tiles appear one after another and glide to their
/// new rectangles when the items change. With Reduce Motion they fade in, and a change of items
/// cross-fades. In a right-to-left layout the tiles start from the top right.
struct TreemapChart: View {
    /// The tiles to draw, in any order.
    let items: [TreemapChartItem]
    /// The id of the selected item, or `nil`. An id that is not in ``items`` selects nothing.
    @Binding var selection: String?
    /// The caption shown over the chart while nothing is selected, next to the total.
    var totalTitle: LocalizedStringResource = "Total"
    /// Turns a value into the text shown on its tile and in the caption, such as a size in
    /// bytes or an amount of money.
    var format: (Double) -> String = { $0.formatted() }

    @State private var hasAppeared = false
    @ScaledMetric private var dotSize: CGFloat = 10
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let gap: CGFloat = 3

    private var shownItems: [TreemapChartItem] {
        TreemapChartLogic.order(of: items.map(\.value)).map { items[$0] }
    }

    private var selectedItem: TreemapChartItem? {
        shownItems.first { $0.id == selection }
    }

    private var contentKey: String {
        reduceMotion ? items.map { "\($0.id)=\($0.value)" }.joined(separator: "|") : ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            caption

            ZStack {
                TreemapChartLayout {
                    ForEach(Array(shownItems.enumerated()), id: \.element.id) { rank, item in
                        tile(item, rank: rank)
                    }
                }
                .id(contentKey)
                .transition(.opacity)
            }
            .padding(-gap / 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear { hasAppeared = true }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.35) : .smooth(duration: 0.6), value: items)
        .animation(.snappy(duration: 0.25), value: selection)
    }

    private var caption: some View {
        let item = selectedItem
        let values = items.map(\.value)

        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                if let item {
                    Circle()
                        .fill(item.color)
                        .frame(width: dotSize, height: dotSize)
                        .accessibilityHidden(true)
                }
                Text(item?.title ?? totalTitle)
                    .font(.headline)
            }

            Group {
                if let item {
                    Text("\(format(item.value)) · \(percent(item.value, of: values))")
                } else {
                    Text(format(TreemapChartLogic.total(of: values)))
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .contentTransition(reduceMotion ? .opacity : .numericText())
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private func tile(_ item: TreemapChartItem, rank: Int) -> some View {
        let isSelected = item.id == selection
        let foreground = TreemapChartContrastingForeground(background: item.color)
        let appear: Animation = reduceMotion
            ? .easeOut(duration: 0.4)
            : .spring(duration: 0.5, bounce: 0.3).delay(Double(rank) * 0.05)

        return Button {
            selection = isSelected ? nil : item.id
        } label: {
            ViewThatFits {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                    Text(format(item.value))
                        .font(.caption)
                }
                Text(item.title)
                    .font(.caption.weight(.semibold))
                Color.clear
                    .frame(width: 0, height: 0)
            }
            .lineLimit(1)
            .foregroundStyle(foreground)
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(item.color, in: .rect(cornerRadius: 6))
            .overlay {
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(foreground, lineWidth: 2.5)
                    .padding(4)
                    .opacity(isSelected ? 1 : 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(gap / 2)
        .opacity(hasAppeared ? 1 : 0)
        .scaleEffect(hasAppeared || reduceMotion ? 1 : 0.6)
        .animation(appear, value: hasAppeared)
        .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
        .layoutValue(key: TreemapChartValue.self, value: item.value)
        .accessibilityLabel(Text(item.title))
        .accessibilityValue(Text("\(format(item.value)), \(percent(item.value, of: items.map(\.value)))"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func percent(_ value: Double, of values: [Double]) -> String {
        TreemapChartLogic.share(of: value, in: values).formatted(.percent.precision(.fractionLength(0)))
    }
}

/// The place of one value in a treemap.
nonisolated struct TreemapChartTile: Equatable {
    /// The position of the value in the array that was laid out.
    let index: Int
    /// The rectangle of the value, inside the bounds that were laid out.
    let frame: CGRect
}

nonisolated enum TreemapChartLogic {
    static func isShown(_ value: Double) -> Bool {
        value.isFinite && value > 0
    }

    static func total(of values: [Double]) -> Double {
        values.filter(isShown).reduce(0, +)
    }

    static func share(of value: Double, in values: [Double]) -> Double {
        let total = total(of: values)
        return total > 0 && isShown(value) ? value / total : 0
    }

    /// The indices of the values that are shown, largest first, ties in their original order.
    static func order(of values: [Double]) -> [Int] {
        values.indices
            .filter { isShown(values[$0]) }
            .sorted { values[$0] == values[$1] ? $0 < $1 : values[$0] > values[$1] }
    }

    /// Lays the values out with the squarified algorithm: tiles are added to a row along the
    /// short side of the space left while that keeps the row's worst aspect ratio from growing.
    static func tiles(for values: [Double], in bounds: CGRect) -> [TreemapChartTile] {
        let order = order(of: values)
        let total = CGFloat(total(of: values))
        guard total > 0, bounds.width > 0, bounds.height > 0 else { return [] }

        let scale = bounds.width * bounds.height / total
        var remaining = bounds
        var row: [(index: Int, area: CGFloat)] = []
        var tiles: [TreemapChartTile] = []
        for index in order {
            let area = CGFloat(values[index]) * scale
            let side = min(remaining.width, remaining.height)
            if row.isEmpty || worstRatio(of: row.map(\.area) + [area], side: side) <= worstRatio(of: row.map(\.area), side: side) {
                row.append((index, area))
            } else {
                tiles += place(row, in: &remaining, isLast: false)
                row = [(index, area)]
            }
        }
        return tiles + place(row, in: &remaining, isLast: true)
    }

    private static func worstRatio(of areas: [CGFloat], side: CGFloat) -> CGFloat {
        let sum = areas.reduce(0, +)
        guard let largest = areas.max(), let smallest = areas.min(), sum > 0, side > 0 else { return .infinity }
        return max(side * side * largest / (sum * sum), sum * sum / (side * side * smallest))
    }

    private static func place(_ row: [(index: Int, area: CGFloat)], in rect: inout CGRect, isLast: Bool) -> [TreemapChartTile] {
        let sum = row.reduce(0) { $0 + $1.area }
        let isColumn = rect.width >= rect.height
        let length = isColumn ? rect.height : rect.width
        let thickness = isLast ? (isColumn ? rect.width : rect.height) : sum / length

        var tiles: [TreemapChartTile] = []
        var position = isColumn ? rect.minY : rect.minX
        for (offset, item) in row.enumerated() {
            let end = isColumn ? rect.maxY : rect.maxX
            let extent = offset == row.count - 1 ? end - position : item.area / thickness
            let frame = isColumn
                ? CGRect(x: rect.minX, y: position, width: thickness, height: extent)
                : CGRect(x: position, y: rect.minY, width: extent, height: thickness)
            tiles.append(TreemapChartTile(index: item.index, frame: frame))
            position += extent
        }

        if isColumn {
            rect = CGRect(x: rect.minX + thickness, y: rect.minY, width: max(rect.width - thickness, 0), height: rect.height)
        } else {
            rect = CGRect(x: rect.minX, y: rect.minY + thickness, width: rect.width, height: max(rect.height - thickness, 0))
        }
        return tiles
    }
}

nonisolated private struct TreemapChartValue: LayoutValueKey {
    static let defaultValue = 0.0
}

nonisolated private struct TreemapChartLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 320))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let tiles = TreemapChartLogic.tiles(for: subviews.map { $0[TreemapChartValue.self] }, in: bounds)
        for tile in tiles {
            subviews[tile.index].place(at: tile.frame.origin, proposal: ProposedViewSize(tile.frame.size))
        }
    }
}

/// White or black, whichever reads better over the color of a tile.
nonisolated struct TreemapChartContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

private enum TreemapChartDemoDevice: String, CaseIterable, Identifiable {
    case phone, tablet, laptop

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .phone: "Phone"
        case .tablet: "Tablet"
        case .laptop: "Laptop"
        }
    }

    var items: [TreemapChartItem] {
        switch self {
        case .phone:
            [
                TreemapChartItem(id: "photos", title: "Photos", value: 38.4, color: .orange),
                TreemapChartItem(id: "apps", title: "Apps", value: 22.6, color: .blue),
                TreemapChartItem(id: "messages", title: "Messages", value: 12.1, color: .green),
                TreemapChartItem(id: "system", title: "System", value: 9.8, color: .gray),
                TreemapChartItem(id: "music", title: "Music", value: 7.4, color: .pink),
                TreemapChartItem(id: "videos", title: "Videos", value: 5.2, color: .purple),
                TreemapChartItem(id: "documents", title: "Documents", value: 3.6, color: .teal),
            ]
        case .tablet:
            [
                TreemapChartItem(id: "videos", title: "Videos", value: 41.2, color: .purple),
                TreemapChartItem(id: "games", title: "Games", value: 24.5, color: .red),
                TreemapChartItem(id: "apps", title: "Apps", value: 18.9, color: .blue),
                TreemapChartItem(id: "photos", title: "Photos", value: 12.3, color: .orange),
                TreemapChartItem(id: "documents", title: "Documents", value: 9.4, color: .teal),
                TreemapChartItem(id: "system", title: "System", value: 8.7, color: .gray),
            ]
        case .laptop:
            [
                TreemapChartItem(id: "documents", title: "Documents", value: 96, color: .teal),
                TreemapChartItem(id: "photos", title: "Photos", value: 74, color: .orange),
                TreemapChartItem(id: "apps", title: "Apps", value: 52, color: .blue),
                TreemapChartItem(id: "videos", title: "Videos", value: 38, color: .purple),
                TreemapChartItem(id: "system", title: "System", value: 22, color: .gray),
                TreemapChartItem(id: "music", title: "Music", value: 16, color: .pink),
                TreemapChartItem(id: "mail", title: "Mail", value: 11, color: .indigo),
            ]
        }
    }
}

struct TreemapChartDemo: View {
    @State private var device = TreemapChartDemoDevice.phone
    @State private var selection: String?
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Storage")
                .font(.largeTitle.bold())

            Picker("Device", selection: $device) {
                ForEach(TreemapChartDemoDevice.allCases) { device in
                    Text(device.title).tag(device)
                }
            }
            .pickerStyle(.segmented)

            TreemapChart(items: device.items, selection: $selection, totalTitle: "Used") { gigabytes in
                Measurement(value: gigabytes, unit: UnitInformationStorage.gigabytes)
                    .formatted(.byteCount(style: .file))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if step.isMultiple(of: 2) {
                    selection = device.items.first?.id
                } else {
                    let devices = TreemapChartDemoDevice.allCases
                    device = devices[((devices.firstIndex(of: device) ?? 0) + 1) % devices.count]
                }
                step += 1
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
    TreemapChartDemo()
}
