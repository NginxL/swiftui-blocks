// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A value a row of a ``SortableDataTable`` sorts by.
nonisolated enum SortableDataTableValue: Equatable, Sendable {
    /// A number, which sorts before any text.
    case number(Double)
    /// A text, which sorts the way Finder does: ignoring case, with numbers inside read as numbers.
    case text(String)
}

/// The column a ``SortableDataTable`` is sorted by, and in which direction.
nonisolated struct SortableDataTableSort: Equatable, Sendable {
    /// The position of the column, counted from the first.
    var column: Int
    /// Whether the smallest value comes first.
    var ascending: Bool
}

/// The rules of a ``SortableDataTable`` that do not need a view.
nonisolated enum SortableDataTableLogic {
    /// The points over which the shadow of the pinned column fades in.
    static let shadowFade: CGFloat = 16
    /// The largest part of the screen the pinned column takes, however large the text.
    static let pinnedShare: CGFloat = 0.45

    /// The rows sorted by a value, keeping equal values in their order and missing values last.
    static func sorted<Row>(_ rows: [Row], ascending: Bool, by value: (Row) -> SortableDataTableValue?) -> [Row] {
        let keyed = rows.enumerated().map { (offset: $0.offset, row: $0.element, value: value($0.element)) }
        return keyed.sorted { a, b in
            switch (a.value, b.value) {
            case let (x?, y?):
                let order = compare(x, y)
                if order == .orderedSame { return a.offset < b.offset }
                return order == (ascending ? .orderedAscending : .orderedDescending)
            case (nil, nil):
                return a.offset < b.offset
            case (nil, _):
                return false
            case (_, nil):
                return true
            }
        }
        .map(\.row)
    }

    /// How two values compare when ascending: numbers before text.
    static func compare(_ a: SortableDataTableValue, _ b: SortableDataTableValue) -> ComparisonResult {
        switch (a, b) {
        case let (.number(x), .number(y)):
            x < y ? .orderedAscending : x > y ? .orderedDescending : .orderedSame
        case let (.text(x), .text(y)):
            x.localizedStandardCompare(y)
        case (.number, .text):
            .orderedAscending
        case (.text, .number):
            .orderedDescending
        }
    }

    /// The sort after a tap on a header: a new column sorts ascending, the active one flips.
    static func toggled(_ sort: SortableDataTableSort?, column: Int) -> SortableDataTableSort {
        guard let sort, sort.column == column else { return SortableDataTableSort(column: column, ascending: true) }
        return SortableDataTableSort(column: column, ascending: !sort.ascending)
    }

    /// How far a view sits past the leading edge of a scroll view, negative once it scrolls under it.
    ///
    /// A scroll view measures from its left edge in both layout directions, so right-to-left
    /// measures from the right one instead.
    static func leadingMinX(of frame: CGRect, viewport: CGFloat, rightToLeft: Bool) -> CGFloat {
        rightToLeft ? viewport - frame.maxX : frame.minX
    }

    /// How far the pinned column moves to stay put, from its leading edge in the scroll view.
    static func pinOffset(minX: CGFloat) -> CGFloat {
        max(0, -minX)
    }

    /// The opacity of the shadow at the edge of the pinned column, from its leading edge in the scroll view.
    static func shadowOpacity(minX: CGFloat) -> Double {
        min(max(-minX / shadowFade, 0), 1)
    }

    /// The width of a column, grown with the text and, for the pinned one, kept to a share of the screen.
    static func width(_ width: CGFloat, scale: CGFloat, pinned: Bool, viewport: CGFloat) -> CGFloat {
        let scaled = width * scale
        guard pinned, viewport > 0 else { return scaled }
        return min(scaled, viewport * pinnedShare)
    }
}

/// A column of a ``SortableDataTable``: its title, its width and how to read a row.
struct SortableDataTableColumn<Row> {
    /// The title of its header, which sorts by the column when tapped.
    let title: LocalizedStringResource
    /// The width in points at the default text size. It grows with Dynamic Type.
    var width: CGFloat
    /// Where the values sit in their cells: trailing for numbers.
    var alignment: TextAlignment
    /// The value a row sorts by, or `nil` when it has none. Rows without one go last.
    let value: (Row) -> SortableDataTableValue?
    /// The text a row shows, or `nil` to show a dash that VoiceOver skips.
    let display: (Row) -> String?

    /// Creates a column that reads and shows a row in its own way.
    ///
    /// - Parameters:
    ///   - title: The title of its header.
    ///   - width: The width in points at the default text size.
    ///   - alignment: Where the values sit in their cells.
    ///   - value: The value a row sorts by, or `nil` when it has none.
    ///   - display: The text a row shows, or `nil` to show a dash.
    init(
        _ title: LocalizedStringResource,
        width: CGFloat,
        alignment: TextAlignment = .leading,
        value: @escaping (Row) -> SortableDataTableValue?,
        display: @escaping (Row) -> String?
    ) {
        self.title = title
        self.width = width
        self.alignment = alignment
        self.value = value
        self.display = display
    }

    /// A column of text, leading and sorted the way Finder sorts names.
    ///
    /// - Parameters:
    ///   - title: The title of its header.
    ///   - width: The width in points at the default text size.
    ///   - text: The text of a row, or `nil` when it has none.
    static func text(_ title: LocalizedStringResource, width: CGFloat = 140, _ text: @escaping (Row) -> String?) -> Self {
        Self(title, width: width, value: { text($0).map(SortableDataTableValue.text) }, display: text)
    }

    /// A column of numbers, trailing and shown with `format`.
    ///
    /// - Parameters:
    ///   - title: The title of its header.
    ///   - width: The width in points at the default text size.
    ///   - format: How a number is shown, like `.currency(code: "USD")`.
    ///   - number: The number of a row, or `nil` when it has none.
    static func number<Format: FormatStyle>(
        _ title: LocalizedStringResource,
        width: CGFloat = 90,
        format: Format,
        _ number: @escaping (Row) -> Double?
    ) -> Self where Format.FormatInput == Double, Format.FormatOutput == String {
        Self(
            title,
            width: width,
            alignment: .trailing,
            value: { number($0).map(SortableDataTableValue.number) },
            display: { number($0).map { $0.formatted(format) } }
        )
    }
}

/// A table for a phone whose headers sort the rows, with the first column pinned while the others scroll sideways.
///
/// Tap a header to sort by its column ascending, and again for descending; an arrow marks the
/// active one. Rows are striped and slide to their new places, or change order without moving
/// with Reduce Motion. The header stays at the top as the rows scroll, and the first column stays
/// at the leading edge, with a soft shadow, as the others scroll under it; right-to-left pins it
/// on the right. Widths grow with Dynamic Type. VoiceOver reads each row as one sentence of
/// titles and values, and each header as a button with its sort.
struct SortableDataTable<Row: Identifiable>: View {
    /// The rows, in the order they show until a header is tapped.
    let rows: [Row]
    /// The columns, from leading to trailing. The first stays pinned.
    let columns: [SortableDataTableColumn<Row>]

    @State private var sort: SortableDataTableSort?
    @State private var viewportWidth: CGFloat = 0
    @ScaledMetric(relativeTo: .body) private var widthScale = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.colorScheme) private var colorScheme

    private let cellPadding: CGFloat = 12
    private let shadowWidth: CGFloat = 10

    private var sortedRows: [Row] {
        guard let sort, columns.indices.contains(sort.column) else { return rows }
        return SortableDataTableLogic.sorted(rows, ascending: sort.ascending, by: columns[sort.column].value)
    }

    var body: some View {
        ScrollView(.horizontal) {
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                    Section {
                        ForEach(Array(sortedRows.enumerated()), id: \.element.id) { index, row in
                            rowView(row, fill: index.isMultiple(of: 2) ? AnyShapeStyle(.clear) : AnyShapeStyle(.fill.quaternary))
                        }
                    } header: {
                        header
                    }
                }
            }
            .scrollIndicators(.hidden, axes: .vertical)
        }
        .background(.background)
        .clipped()
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
    }

    private var header: some View {
        HStack(spacing: 0) {
            ForEach(columns.indices, id: \.self) { index in
                if index == 0 {
                    pinned(headerCell(index), fill: AnyShapeStyle(.fill.tertiary))
                } else {
                    headerCell(index)
                }
            }
        }
        .frame(minWidth: viewportWidth, alignment: .leading)
        .background(Rectangle().fill(.background).overlay(Rectangle().fill(.fill.tertiary)))
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private func headerCell(_ index: Int) -> some View {
        let column = columns[index]
        let active = sort?.column == index ? sort : nil
        let arrow = Image(systemName: active?.ascending == false ? "arrow.down" : "arrow.up")
            .font(.caption.bold())
            .foregroundStyle(.tint)
            .opacity(active == nil ? 0 : 1)
            .accessibilityHidden(true)

        return Button {
            withAnimation(reduceMotion ? nil : .snappy) {
                sort = SortableDataTableLogic.toggled(sort, column: index)
            }
        } label: {
            HStack(spacing: 4) {
                if column.alignment == .trailing { arrow }
                Text(column.title)
                if column.alignment != .trailing { arrow }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(active == nil ? .secondary : .primary)
            .multilineTextAlignment(column.alignment)
            .padding(.horizontal, cellPadding)
            .padding(.vertical, 8)
            .frame(width: width(index), alignment: frameAlignment(column.alignment))
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isHeader)
        .accessibilityValue(active.map { $0.ascending ? Text("Sorted ascending") : Text("Sorted descending") } ?? Text(""))
        .accessibilityHint(Text("Sorts the rows by this column"))
    }

    private func rowView(_ row: Row, fill: AnyShapeStyle) -> some View {
        HStack(spacing: 0) {
            ForEach(columns.indices, id: \.self) { index in
                if index == 0 {
                    pinned(cell(row, index), fill: fill)
                } else {
                    cell(row, index)
                }
            }
        }
        .frame(minWidth: viewportWidth, alignment: .leading)
        .background(fill)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: sentence(row)))
    }

    private func cell(_ row: Row, _ index: Int) -> some View {
        let column = columns[index]
        let text = column.display(row)

        return Text(verbatim: text ?? "—")
            .font(index == 0 ? .body.weight(.medium) : .body)
            .foregroundStyle(text == nil ? .tertiary : .primary)
            .monospacedDigit()
            .multilineTextAlignment(column.alignment)
            .padding(.horizontal, cellPadding)
            .padding(.vertical, cellPadding)
            .frame(width: width(index), alignment: frameAlignment(column.alignment))
    }

    private func pinned(_ content: some View, fill: AnyShapeStyle) -> some View {
        let shadowWidth = shadowWidth
        let viewport = viewportWidth
        let rightToLeft = layoutDirection == .rightToLeft
        let shadow = Color.black.opacity(colorScheme == .dark ? 0.6 : 0.16)

        return content
            .frame(maxHeight: .infinity)
            .background(Rectangle().fill(.background).overlay(Rectangle().fill(fill)))
            .visualEffect { content, proxy in
                let minX = SortableDataTableLogic.leadingMinX(of: proxy.frame(in: .scrollView(axis: .horizontal)), viewport: viewport, rightToLeft: rightToLeft)
                return content.offset(x: SortableDataTableLogic.pinOffset(minX: minX))
            }
            .overlay {
                LinearGradient(colors: [shadow, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: shadowWidth)
                    .offset(x: shadowWidth)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .visualEffect { content, proxy in
                        let minX = SortableDataTableLogic.leadingMinX(of: proxy.frame(in: .scrollView(axis: .horizontal)), viewport: viewport, rightToLeft: rightToLeft)
                        return content
                            .offset(x: SortableDataTableLogic.pinOffset(minX: minX))
                            .opacity(SortableDataTableLogic.shadowOpacity(minX: minX))
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .zIndex(1)
    }

    private func width(_ index: Int) -> CGFloat {
        SortableDataTableLogic.width(columns[index].width, scale: widthScale, pinned: index == 0, viewport: viewportWidth)
    }

    private func frameAlignment(_ alignment: TextAlignment) -> Alignment {
        switch alignment {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }

    private func sentence(_ row: Row) -> String {
        columns
            .compactMap { column in column.display(row).map { "\(String(localized: column.title)): \($0)" } }
            .joined(separator: ", ")
    }
}

// MARK: - Demo

private struct SortableDataTableDemoProduct: Identifiable {
    let id: Int
    let name: String
    let category: String
    let price: Double
    let stock: Int?
    let rating: Double?
}

struct SortableDataTableDemo: View {
    private let products = [
        SortableDataTableDemoProduct(id: 1, name: "Halo Desk Lamp", category: "Lighting", price: 64, stock: 18, rating: 4.6),
        SortableDataTableDemoProduct(id: 2, name: "Birch Stool", category: "Furniture", price: 89, stock: 6, rating: 4.2),
        SortableDataTableDemoProduct(id: 3, name: "Pebble Mug", category: "Kitchen", price: 14, stock: 120, rating: 4.8),
        SortableDataTableDemoProduct(id: 4, name: "Linen Throw", category: "Textiles", price: 48, stock: 32, rating: 4.4),
        SortableDataTableDemoProduct(id: 5, name: "Arc Floor Lamp", category: "Lighting", price: 189, stock: nil, rating: 4.1),
        SortableDataTableDemoProduct(id: 6, name: "Oak Side Table", category: "Furniture", price: 149, stock: 9, rating: 4.7),
        SortableDataTableDemoProduct(id: 7, name: "Stone Coasters", category: "Kitchen", price: 22, stock: 64, rating: 3.9),
        SortableDataTableDemoProduct(id: 8, name: "Wool Cushion", category: "Textiles", price: 36, stock: 41, rating: nil),
        SortableDataTableDemoProduct(id: 9, name: "Glass Carafe", category: "Kitchen", price: 29, stock: 27, rating: 4.5),
        SortableDataTableDemoProduct(id: 10, name: "Clay Vase", category: "Decor", price: 42, stock: 15, rating: 4.3),
        SortableDataTableDemoProduct(id: 11, name: "Rattan Shelf", category: "Furniture", price: 219, stock: 3, rating: 4.9),
        SortableDataTableDemoProduct(id: 12, name: "Moss Frame", category: "Decor", price: 18, stock: 88, rating: 4.0),
    ]

    private let columns: [SortableDataTableColumn<SortableDataTableDemoProduct>] = [
        .text("Product", width: 160) { $0.name },
        .text("Category", width: 116) { $0.category },
        .number("Price", width: 88, format: .currency(code: "USD").precision(.fractionLength(0))) { $0.price },
        .number("Stock", width: 84, format: .number) { $0.stock.map(Double.init) },
        .number("Rating", width: 96, format: .number.precision(.fractionLength(1))) { $0.rating },
    ]

    var body: some View {
        NavigationStack {
            SortableDataTable(rows: products, columns: columns)
                .navigationTitle("Inventory")
                .navigationBarTitleDisplayMode(.inline)
                .safeAreaInset(edge: .bottom) {
                    Text("Tap a column to sort. Swipe sideways for more.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(.bar)
                }
        }
    }
}

#Preview {
    SortableDataTableDemo()
}
