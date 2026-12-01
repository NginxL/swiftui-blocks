// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// The color and size selectors of a product page, with a line that shows the stock.
///
/// A row of color dots puts a ring on the selected one and its name beside the title. A grid of
/// size chips follows, where a size the chosen color has none of is struck through, dimmed and
/// cannot be selected, and VoiceOver says it is out of stock. Choosing a color that does not have
/// the selected size clears it, also when the color changes from outside or the picker starts with
/// a size its color lacks, and the chips and the stock line never show that size. Under the chips a line
/// shows the selection and how many are left. Chips are at least 44 points high and wrap to more
/// rows with large text. Right to left mirrors both rows. With Reduce Motion the selection changes
/// without animating.
struct ProductVariantPicker: View {
    /// The colors the product comes in, in the order the dots show them. Suits a handful.
    let colors: [ProductVariantPickerColor]
    /// The sizes the product comes in, in the order the chips show them, like `["S", "M", "L"]`.
    let sizes: [String]
    /// The id of the selected color, or `nil` while none is chosen. The dots write it.
    @Binding var selectedColorID: ProductVariantPickerColor.ID?
    /// The selected size, or `nil` while none is chosen. The chips write it, and the picker
    /// clears it when the selected color has none of it.
    @Binding var selectedSize: String?
    /// The number of units at or under which the line says how many are left, like "Only 2 left".
    var lowStockThreshold: Int = 3

    @ScaledMetric(relativeTo: .subheadline) private var chipMinWidth: CGFloat = 56
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let touchSize: CGFloat = 44
    private let dotSize: CGFloat = 30
    private let ringGap: CGFloat = 4
    private let chipSpacing: CGFloat = 8
    private let chipCornerRadius: CGFloat = 12

    private var selectedColor: ProductVariantPickerColor? {
        colors.first { $0.id == selectedColorID }
    }

    private var shownSize: String? {
        ProductVariantPickerLogic.keptSize(selectedSize, for: selectedColor, in: colors)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            colorRow
            sizeGrid
            stockLine
        }
        .animation(reduceMotion ? nil : .snappy, value: selectedColorID)
        .animation(reduceMotion ? nil : .snappy, value: selectedSize)
        .sensoryFeedback(.selection, trigger: selectedColorID)
        .sensoryFeedback(.selection, trigger: selectedSize)
        .onChange(of: selectedColorID, initial: true) {
            selectedSize = shownSize
        }
    }

    private var colorRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text("Color")
                    .fontWeight(.semibold)

                if let selectedColor {
                    Text(selectedColor.name)
                        .foregroundStyle(.secondary)
                }
            }
            .font(.subheadline)
            .accessibilityElement(children: .combine)

            HStack(spacing: 0) {
                ForEach(colors) { color in
                    dot(color)
                }
            }
            .padding(.horizontal, ringGap - (touchSize - dotSize) / 2)
        }
    }

    private func dot(_ color: ProductVariantPickerColor) -> some View {
        let isSelected = color.id == selectedColorID

        return Button {
            selectedColorID = color.id
        } label: {
            Circle()
                .fill(color.swatch.gradient)
                .overlay {
                    Circle().strokeBorder(.quaternary)
                }
                .frame(width: dotSize, height: dotSize)
                .padding(ringGap)
                .overlay {
                    if isSelected {
                        Circle()
                            .strokeBorder(.primary, lineWidth: 2)
                            .transition(.scale(scale: 0.7).combined(with: .opacity))
                    }
                }
                .frame(width: touchSize, height: touchSize)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(color.name))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var sizeGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Size")
                .font(.subheadline.weight(.semibold))

            LazyVGrid(columns: [GridItem(.adaptive(minimum: chipMinWidth), spacing: chipSpacing)], spacing: chipSpacing) {
                ForEach(sizes, id: \.self) { size in
                    chip(size)
                }
            }
        }
    }

    private func chip(_ size: String) -> some View {
        let isAvailable = ProductVariantPickerLogic.isAvailable(size, for: selectedColor, in: colors)
        let isSelected = size == shownSize
        let shape = RoundedRectangle(cornerRadius: chipCornerRadius)

        return Button {
            selectedSize = size
        } label: {
            Text(size)
                .font(.subheadline.weight(.semibold))
                .strikethrough(!isAvailable)
                .foregroundStyle(isSelected ? AnyShapeStyle(.background) : AnyShapeStyle(.primary))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, minHeight: touchSize)
                .background(isSelected ? AnyShapeStyle(.primary) : AnyShapeStyle(.fill.tertiary), in: shape)
                .overlay {
                    shape.strokeBorder(.quaternary, style: StrokeStyle(lineWidth: 1, dash: isAvailable ? [] : [5, 3]))
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(!isAvailable)
        .opacity(isAvailable ? 1 : 0.6)
        .accessibilityValue(isAvailable ? Text(verbatim: "") : Text("Out of stock"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var stockLine: some View {
        let stock = ProductVariantPickerLogic.stock(of: shownSize, in: selectedColor, lowStockThreshold: lowStockThreshold)
        let textLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))

        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: symbol(for: stock))
                .foregroundStyle(tint(for: stock))
                .accessibilityHidden(true)

            textLayout {
                if let selectedColor, let shownSize {
                    Text("\(Text(selectedColor.name)), \(shownSize)")
                        .fontWeight(.semibold)
                }

                Text(stock.title)
                    .foregroundStyle(tint(for: stock))
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }

    private func symbol(for stock: ProductVariantPickerStock) -> String {
        switch stock {
        case .chooseColor, .chooseSize: "hand.tap"
        case .inStock: "checkmark.circle.fill"
        case .low: "exclamationmark.circle.fill"
        case .soldOut: "xmark.circle.fill"
        }
    }

    private func tint(for stock: ProductVariantPickerStock) -> Color {
        switch stock {
        case .chooseColor, .chooseSize: .secondary
        case .inStock: .green
        case .low: .orange
        case .soldOut: .red
        }
    }
}

/// A color a ``ProductVariantPicker`` offers, with the units left of each size.
nonisolated struct ProductVariantPickerColor: Identifiable, Equatable {
    /// The identity of the color, which the selection binding holds.
    let id: String
    /// The name shown beside the title and read by VoiceOver, like "Ocean".
    let name: LocalizedStringResource
    /// The color of its dot.
    let swatch: Color
    /// The units left of each size. A size missing from it, or at 0, is out of stock.
    let stock: [String: Int]
}

/// What the stock line of a ``ProductVariantPicker`` says.
nonisolated enum ProductVariantPickerStock: Equatable {
    /// No color is chosen yet.
    case chooseColor
    /// A color is chosen and no size yet.
    case chooseSize
    /// More units are left than the low stock threshold.
    case inStock
    /// The units left, at or under the low stock threshold.
    case low(Int)
    /// None are left of the chosen size in the chosen color.
    case soldOut

    /// The text of the line, in the language of the app.
    var title: LocalizedStringResource {
        switch self {
        case .chooseColor: "Choose a color"
        case .chooseSize: "Choose a size"
        case .inStock: "In stock"
        case .low(let units): "Only \(units) left"
        case .soldOut: "Out of stock"
        }
    }
}

/// The rules of a ``ProductVariantPicker`` that do not need a view.
nonisolated enum ProductVariantPickerLogic {
    /// Whether a size can be chosen: the color has some left, or, with no color chosen, any color does.
    static func isAvailable(_ size: String, for color: ProductVariantPickerColor?, in colors: [ProductVariantPickerColor]) -> Bool {
        guard let color else {
            return colors.contains { units(of: size, in: $0) > 0 }
        }
        return units(of: size, in: color) > 0
    }

    /// The size that stays selected once a color is chosen: the same one, or `nil` when the color
    /// has none of it.
    static func keptSize(_ size: String?, for color: ProductVariantPickerColor?, in colors: [ProductVariantPickerColor]) -> String? {
        guard let size, isAvailable(size, for: color, in: colors) else { return nil }
        return size
    }

    /// What the stock line says for a color and a size.
    static func stock(of size: String?, in color: ProductVariantPickerColor?, lowStockThreshold: Int) -> ProductVariantPickerStock {
        guard let color else { return .chooseColor }
        guard let size else { return .chooseSize }

        let units = units(of: size, in: color)
        if units <= 0 { return .soldOut }
        return units <= lowStockThreshold ? .low(units) : .inStock
    }

    private static func units(of size: String, in color: ProductVariantPickerColor) -> Int {
        color.stock[size] ?? 0
    }
}

// MARK: - Demo

struct ProductVariantPickerDemo: View {
    private enum Step {
        case color(String)
        case size(String)
    }

    private let colors = [
        ProductVariantPickerColor(id: "ocean", name: "Ocean", swatch: Color(red: 0.16, green: 0.42, blue: 0.82), stock: ["XS": 3, "S": 8, "M": 2, "L": 6]),
        ProductVariantPickerColor(id: "clay", name: "Clay", swatch: Color(red: 0.84, green: 0.43, blue: 0.30), stock: ["S": 5, "L": 1, "XL": 4]),
        ProductVariantPickerColor(id: "sage", name: "Sage", swatch: Color(red: 0.42, green: 0.62, blue: 0.46), stock: ["XS": 6, "S": 7, "M": 9, "XL": 2]),
        ProductVariantPickerColor(id: "plum", name: "Plum", swatch: Color(red: 0.55, green: 0.34, blue: 0.66), stock: ["M": 4, "L": 3]),
        ProductVariantPickerColor(id: "sand", name: "Sand", swatch: Color(red: 0.86, green: 0.74, blue: 0.55), stock: ["XS": 2, "S": 5, "M": 5, "L": 8, "XL": 6]),
    ]
    private let sizes = ["XS", "S", "M", "L", "XL"]
    private let script: [Step] = [.size("M"), .color("clay"), .size("L"), .color("sage"), .size("XL"), .color("ocean")]

    @State private var colorID: String? = "ocean"
    @State private var size: String?
    @State private var isAdded = false
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var swatch: Color {
        colors.first { $0.id == colorID }?.swatch ?? .gray
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Image(systemName: "tshirt.fill")
                    .font(.system(size: 150))
                    .foregroundStyle(swatch.gradient)
                    .shadow(color: swatch.opacity(0.35), radius: 16, y: 10)
                    .frame(maxWidth: .infinity)
                    .frame(height: 260)
                    .background(swatch.opacity(0.14).gradient, in: .rect(cornerRadius: 28))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Everyday Tee")
                        .font(.title2.bold())

                    Text(28, format: .currency(code: "USD"))
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)

                ProductVariantPicker(colors: colors, sizes: sizes, selectedColorID: $colorID, selectedSize: $size)

                Button {
                    isAdded = true
                } label: {
                    Label(isAdded ? "Added to Bag" : "Add to Bag", systemImage: isAdded ? "checkmark" : "bag.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .disabled(colorID == nil || size == nil)
            }
            .padding(24)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .animation(reduceMotion ? nil : .smooth, value: colorID)
        .onChange(of: colorID) { isAdded = false }
        .onChange(of: size) { isAdded = false }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.1))
                guard !Task.isCancelled, isAutoPlaying else { return }
                switch script[step % script.count] {
                case .color(let id): colorID = id
                case .size(let name): size = name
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
    ProductVariantPickerDemo()
}
