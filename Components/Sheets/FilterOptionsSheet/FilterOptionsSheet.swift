// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// An item a ``FilterOptionsSheetFilter`` can keep or drop, like a product in a shop.
nonisolated protocol FilterOptionsSheetItem {
    /// The ``FilterOptionsSheetCategory/id`` of the category the item belongs to.
    var category: String { get }
    /// The price the sort orders by, in any currency.
    var price: Double { get }
    /// The average rating, from 0 to 5.
    var rating: Double { get }
    /// Whether the item can be bought now.
    var isInStock: Bool { get }
    /// Whether the item ships for free.
    var hasFreeShipping: Bool { get }
}

/// The order a ``FilterOptionsSheetFilter`` puts the items in.
nonisolated enum FilterOptionsSheetSort: CaseIterable, Hashable {
    case featured, priceLowToHigh, priceHighToLow, topRated

    var title: LocalizedStringResource {
        switch self {
        case .featured: "Featured"
        case .priceLowToHigh: "Price: Low to High"
        case .priceHighToLow: "Price: High to Low"
        case .topRated: "Top Rated"
        }
    }
}

/// A category the sheet shows as a chip.
struct FilterOptionsSheetCategory: Identifiable {
    /// The value an item's ``FilterOptionsSheetItem/category`` matches.
    let id: String
    /// The text of the chip.
    let title: LocalizedStringResource
}

/// Everything the sheet chooses, as one value: a new instance holds the defaults.
nonisolated struct FilterOptionsSheetFilter: Equatable {
    /// The order of the results.
    var sort = FilterOptionsSheetSort.featured
    /// The ids of the categories to keep. Empty keeps every category.
    var categories: Set<String> = []
    /// The lowest rating to keep, from 0, any rating, to 5.
    var minimumRating = 0
    /// Whether to keep only the items in stock.
    var inStockOnly = false
    /// Whether to keep only the items that ship for free.
    var freeShippingOnly = false

    /// The number of filters turned on, for a badge: one per category, rating and switch.
    /// The sort order narrows nothing, so it does not count.
    var activeCount: Int {
        categories.count + [minimumRating > 0, inStockOnly, freeShippingOnly].filter { $0 }.count
    }

    /// Whether every choice is the default one, the sort order included.
    var isDefault: Bool { self == Self() }

    /// The items the filter keeps, in its sort order. Items that tie keep their order.
    func apply<Item: FilterOptionsSheetItem>(to items: [Item]) -> [Item] {
        let kept = items.filter { item in
            (categories.isEmpty || categories.contains(item.category))
                && item.rating >= Double(minimumRating)
                && (!inStockOnly || item.isInStock)
                && (!freeShippingOnly || item.hasFreeShipping)
        }
        switch sort {
        case .featured: return kept
        case .priceLowToHigh: return kept.sorted { $0.price < $1.price }
        case .priceHighToLow: return kept.sorted { $0.price > $1.price }
        case .topRated: return kept.sorted { $0.rating > $1.rating }
        }
    }
}

/// The filter being edited in the sheet, next to the one the list uses.
nonisolated struct FilterOptionsSheetDraft: Equatable {
    let applied: FilterOptionsSheetFilter
    var current: FilterOptionsSheetFilter

    init(applied: FilterOptionsSheetFilter) {
        self.applied = applied
        current = applied
    }

    var isEdited: Bool { current != applied }
    var canReset: Bool { !current.isDefault }

    mutating func reset() {
        current = FilterOptionsSheetFilter()
    }
}

nonisolated enum FilterOptionsSheetLogic {
    static let maximumRating = 5

    /// The rating after tapping a star: that star, or none when it was already the rating.
    static func rating(afterTapping star: Int, current: Int) -> Int {
        star == current ? 0 : star
    }

    /// What VoiceOver reads when the number of results changes, queued after what it is saying.
    static func announcement(for results: Int) -> AttributedString {
        var announcement = AttributedString(localized: "Show ^[\(results) result](inflect: true)")
        announcement.accessibilitySpeechAnnouncementPriority = .low
        return announcement
    }

    static func rating(adjusting rating: Int, by step: Int) -> Int {
        min(max(rating + step, 0), maximumRating)
    }

    /// The blank on each side of a star glyph centered in a target, which shrinks to 0 once the
    /// glyph fills it.
    static func starInset(glyphWidth: CGFloat, target: CGFloat) -> CGFloat {
        max(0, (target - glyphWidth) / 2)
    }

    /// Where each chip goes, row after row, starting a new row when the next one does not fit.
    static func frames(for sizes: [CGSize], width: CGFloat, spacing: CGFloat) -> [CGRect] {
        var frames: [CGRect] = []
        var origin = CGPoint.zero
        var rowHeight: CGFloat = 0
        for size in sizes {
            if origin.x > 0, origin.x + size.width > width {
                origin = CGPoint(x: 0, y: origin.y + rowHeight + spacing)
                rowHeight = 0
            }
            frames.append(CGRect(origin: origin, size: size))
            origin.x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return frames
    }
}

nonisolated struct FilterOptionsSheetFlowLayout: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let frames = FilterOptionsSheetLogic.frames(for: sizes(subviews, width: width), width: width, spacing: spacing)
        let bounds = frames.reduce(CGRect.null) { $0.union($1) }
        return frames.isEmpty ? .zero : CGSize(width: bounds.maxX, height: bounds.maxY)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = FilterOptionsSheetLogic.frames(for: sizes(subviews, width: bounds.width), width: bounds.width, spacing: spacing)
        for (subview, frame) in zip(subviews, frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func sizes(_ subviews: Subviews, width: CGFloat) -> [CGSize] {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
    }
}

/// A filter sheet for a shopping list: a sort order, category chips, a minimum rating and two
/// switches, with a Reset button and a pinned button that shows how many results there will be.
///
/// The sheet edits a draft. Its bottom button, like "Show 128 results", applies the draft to
/// ``filter`` and closes; closing it any other way throws the draft away. The number in the
/// button rolls as the choices change, VoiceOver reads it without interrupting, and the button
/// turns off at zero. Reset turns on when anything differs from the defaults. With Reduce
/// Motion the number changes without rolling.
///
/// Present it in a sheet, or with `filterOptionsSheet(isPresented:filter:categories:count:)`.
struct FilterOptionsSheet: View {
    /// The filter the list uses. The sheet writes it only when the bottom button is tapped.
    @Binding var filter: FilterOptionsSheetFilter
    /// The chips of the Categories section, in order.
    let categories: [FilterOptionsSheetCategory]
    /// The heading of the sheet.
    var title: LocalizedStringResource
    /// Counts the results a filter would leave. It runs on every change, so keep it fast.
    let count: (FilterOptionsSheetFilter) -> Int

    @State private var draft: FilterOptionsSheetDraft
    @State private var detent = PresentationDetent.large
    @ScaledMetric(relativeTo: .title3) private var starGlyphWidth = 24.0
    private let starTarget = 44.0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    /// Creates a sheet that edits a copy of `filter` until its bottom button is tapped.
    ///
    /// - Parameters:
    ///   - filter: The filter the list uses, written when the bottom button is tapped.
    ///   - categories: The chips of the Categories section, in order.
    ///   - title: The heading of the sheet.
    ///   - count: Counts the results a filter would leave.
    init(filter: Binding<FilterOptionsSheetFilter>, categories: [FilterOptionsSheetCategory], title: LocalizedStringResource = "Filters", count: @escaping (FilterOptionsSheetFilter) -> Int) {
        _filter = filter
        self.categories = categories
        self.title = title
        self.count = count
        _draft = State(initialValue: FilterOptionsSheetDraft(applied: filter.wrappedValue))
    }

    var body: some View {
        let results = count(draft.current)

        NavigationStack {
            Form {
                Section("Sort By") {
                    Picker(selection: $draft.current.sort) {
                        ForEach(FilterOptionsSheetSort.allCases, id: \.self) { sort in
                            Text(sort.title).tag(sort)
                        }
                    } label: {
                        Text("Sort By")
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }

                Section("Categories") {
                    FilterOptionsSheetFlowLayout {
                        ForEach(categories) { category in
                            chip(category)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Minimum Rating") {
                    rating
                }

                Section {
                    Toggle(isOn: $draft.current.inStockOnly) { Text("In Stock Only") }
                    Toggle(isOn: $draft.current.freeShippingOnly) { Text("Free Shipping") }
                }
            }
            .navigationTitle(Text(title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Reset") { draft.reset() }
                        .disabled(!draft.canReset)
                }
            }
            .safeAreaInset(edge: .bottom) {
                footer(results)
            }
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.selection, trigger: draft.current)
        .onChange(of: results) { _, new in
            guard voiceOverEnabled else { return }
            AccessibilityNotification.Announcement(FilterOptionsSheetLogic.announcement(for: new)).post()
        }
    }

    private func footer(_ results: Int) -> some View {
        Button {
            if draft.isEdited { filter = draft.current }
            dismiss()
        } label: {
            Text("Show ^[\(results) result](inflect: true)")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .contentTransition(.numericText(value: Double(results)))
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(results == 0)
        .animation(reduceMotion ? nil : .snappy, value: results)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private func chip(_ category: FilterOptionsSheetCategory) -> some View {
        let isSelected = draft.current.categories.contains(category.id)

        return Button {
            withAnimation(reduceMotion ? nil : .snappy) {
                if isSelected {
                    draft.current.categories.remove(category.id)
                } else {
                    draft.current.categories.insert(category.id)
                }
            }
        } label: {
            HStack(spacing: 6) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption.bold())
                        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                }
                Text(category.title)
                    .lineLimit(1)
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.primary))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(isSelected ? AnyShapeStyle(.tint.opacity(0.14)) : AnyShapeStyle(.clear), in: .capsule)
            .overlay {
                Capsule().strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.secondary.opacity(0.4)))
            }
            .padding(.vertical, 5)
            .contentShape(.rect)
            .padding(.vertical, -5)
        }
        .buttonStyle(.borderless)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var rating: some View {
        let value = draft.current.minimumRating
        let valueText = value == 0 ? Text("Any") : Text("\(value) & up")

        return ViewThatFits(in: .horizontal) {
            HStack {
                stars(value)
                Spacer(minLength: 12)
                valueText.foregroundStyle(.secondary)
            }
            VStack(alignment: .leading) {
                stars(value)
                valueText.foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Minimum Rating"))
        .accessibilityValue(valueText)
        .accessibilityAdjustableAction { direction in
            let step = direction == .increment ? 1 : -1
            draft.current.minimumRating = FilterOptionsSheetLogic.rating(adjusting: value, by: step)
        }
    }

    private func stars(_ value: Int) -> some View {
        HStack(spacing: 0) {
            ForEach(1...FilterOptionsSheetLogic.maximumRating, id: \.self) { star in
                Button {
                    draft.current.minimumRating = FilterOptionsSheetLogic.rating(afterTapping: star, current: value)
                } label: {
                    Image(systemName: star <= value ? "star.fill" : "star")
                        .font(.title3)
                        .foregroundStyle(star <= value ? Color.orange : Color.secondary)
                        .frame(minWidth: starTarget, minHeight: starTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.horizontal, -FilterOptionsSheetLogic.starInset(glyphWidth: starGlyphWidth, target: starTarget))
    }
}

extension View {
    /// Presents a ``FilterOptionsSheet`` that edits a copy of `filter` and writes it back only
    /// when its bottom button is tapped.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the sheet is showing.
    ///   - filter: The filter the list uses.
    ///   - categories: The chips of the Categories section, in order.
    ///   - title: The heading of the sheet.
    ///   - count: Counts the results a filter would leave, for the bottom button.
    func filterOptionsSheet(isPresented: Binding<Bool>, filter: Binding<FilterOptionsSheetFilter>, categories: [FilterOptionsSheetCategory], title: LocalizedStringResource = "Filters", count: @escaping (FilterOptionsSheetFilter) -> Int) -> some View {
        sheet(isPresented: isPresented) {
            FilterOptionsSheet(filter: filter, categories: categories, title: title, count: count)
        }
    }
}

// MARK: - Demo

struct FilterOptionsSheetDemoProduct: FilterOptionsSheetItem, Identifiable {
    let name: String
    let symbol: String
    let category: String
    let price: Double
    let rating: Double
    var isInStock = true
    var hasFreeShipping = false

    var id: String { name }
}

struct FilterOptionsSheetDemo: View {
    private let categories = [
        FilterOptionsSheetCategory(id: "shoes", title: "Shoes"),
        FilterOptionsSheetCategory(id: "bags", title: "Bags"),
        FilterOptionsSheetCategory(id: "tops", title: "Tops"),
        FilterOptionsSheetCategory(id: "watches", title: "Watches"),
        FilterOptionsSheetCategory(id: "audio", title: "Audio"),
        FilterOptionsSheetCategory(id: "eyewear", title: "Eyewear"),
    ]

    private let products = [
        FilterOptionsSheetDemoProduct(name: "Trail Runner", symbol: "shoe.fill", category: "shoes", price: 89, rating: 4.6, hasFreeShipping: true),
        FilterOptionsSheetDemoProduct(name: "Day Pack", symbol: "backpack.fill", category: "bags", price: 64, rating: 4.3),
        FilterOptionsSheetDemoProduct(name: "Cotton Tee", symbol: "tshirt.fill", category: "tops", price: 22, rating: 4.1, hasFreeShipping: true),
        FilterOptionsSheetDemoProduct(name: "Field Watch", symbol: "watch.analog", category: "watches", price: 149, rating: 4.8),
        FilterOptionsSheetDemoProduct(name: "Studio Headphones", symbol: "headphones", category: "audio", price: 119, rating: 4.4, isInStock: false),
        FilterOptionsSheetDemoProduct(name: "Round Sunglasses", symbol: "sunglasses.fill", category: "eyewear", price: 45, rating: 3.8, hasFreeShipping: true),
        FilterOptionsSheetDemoProduct(name: "Court Sneaker", symbol: "shoe.2.fill", category: "shoes", price: 72, rating: 3.9),
        FilterOptionsSheetDemoProduct(name: "Tote Bag", symbol: "bag.fill", category: "bags", price: 38, rating: 4.7, hasFreeShipping: true),
        FilterOptionsSheetDemoProduct(name: "Linen Shirt", symbol: "tshirt", category: "tops", price: 48, rating: 4.5, isInStock: false),
        FilterOptionsSheetDemoProduct(name: "Earbuds", symbol: "earbuds", category: "audio", price: 79, rating: 4.2, hasFreeShipping: true),
        FilterOptionsSheetDemoProduct(name: "Dive Watch", symbol: "watch.analog", category: "watches", price: 210, rating: 4.9, hasFreeShipping: true),
        FilterOptionsSheetDemoProduct(name: "Reading Glasses", symbol: "eyeglasses", category: "eyewear", price: 29, rating: 4.0),
    ]

    @State private var filter = FilterOptionsSheetFilter()
    @State private var showsFilters = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let results = filter.apply(to: products)

        NavigationStack {
            List {
                Section {
                    ForEach(results) { product in
                        row(product)
                    }
                } header: {
                    header(results.count)
                }
            }
            .animation(reduceMotion ? nil : .snappy, value: filter)
            .navigationTitle("Shop")
            .filterOptionsSheet(isPresented: $showsFilters, filter: $filter, categories: categories) { draft in
                draft.apply(to: products).count
            }
        }
    }

    private var stacks: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 14))
    }

    private func header(_ count: Int) -> some View {
        stacks {
            Text("\(count) of \(products.count) products")
                .contentTransition(.numericText(value: Double(count)))
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                showsFilters = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "line.3.horizontal.decrease")
                    Text("Filters")
                    if filter.activeCount > 0 {
                        Text("\(filter.activeCount)")
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(.red, in: .capsule)
                            .contentTransition(.numericText(value: Double(filter.activeCount)))
                            .accessibilityHidden(true)
                    }
                }
                .lineLimit(1)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .accessibilityValue(filter.activeCount > 0 ? Text("\(filter.activeCount) active") : Text(""))
        }
        .font(.subheadline)
        .textCase(nil)
    }

    private func row(_ product: FilterOptionsSheetDemoProduct) -> some View {
        stacks {
            Image(systemName: product.symbol)
                .font(.title3)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(color(of: product).gradient, in: .rect(cornerRadius: 12))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(product.name)
                    .font(.headline)
                HStack(spacing: 4) {
                    Image(systemName: "star.fill")
                        .foregroundStyle(.orange)
                        .accessibilityHidden(true)
                    Text(product.rating, format: .number.precision(.fractionLength(1)))
                    if !product.isInStock {
                        Text("· Out of stock")
                    } else if product.hasFreeShipping {
                        Text("· Free shipping")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(product.price, format: .currency(code: "USD").precision(.fractionLength(0)))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private func color(of product: FilterOptionsSheetDemoProduct) -> Color {
        switch product.category {
        case "shoes": .orange
        case "bags": .brown
        case "tops": .teal
        case "watches": .indigo
        case "audio": .pink
        default: .purple
        }
    }
}

#Preview {
    FilterOptionsSheetDemo()
}
