// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A plan a ``FeatureComparisonTable`` compares in a column.
struct FeatureComparisonTablePlan: Identifiable {
    /// The identity of the plan, which the selection holds.
    let id: String
    /// The name at the top of the column.
    var name: LocalizedStringResource
    /// The price under the column, already formatted, like `Product.displayPrice` from StoreKit.
    var price: String
    /// What the price covers, under it.
    var period: LocalizedStringResource = "per month"
    /// Whether the column carries the badge.
    var isRecommended = false
}

/// What a plan offers for a feature: a checkmark, a dash or a short text.
///
/// A Boolean literal stands for a checkmark or a dash: `[false, true, .text("1 TB")]`.
nonisolated enum FeatureComparisonTableValue: Equatable, ExpressibleByBooleanLiteral {
    /// A checkmark.
    case included
    /// A dash.
    case excluded
    /// A short text, like a quantity. Keep it to a word or two.
    case text(LocalizedStringResource)

    init(booleanLiteral value: Bool) {
        self = value ? .included : .excluded
    }

    /// The words VoiceOver reads for the value.
    var spokenText: String {
        switch self {
        case .included: String(localized: "Included")
        case .excluded: String(localized: "Not included")
        case .text(let text): String(localized: text)
        }
    }
}

/// A row of a ``FeatureComparisonTable``: a feature and what each plan offers for it.
struct FeatureComparisonTableFeature {
    /// The name of the feature, which wraps when it is long.
    var name: LocalizedStringResource
    /// One value per plan, in the order of the plans. A plan past the end gets a dash.
    var values: [FeatureComparisonTableValue]
}

/// A titled group of rows in a ``FeatureComparisonTable``.
struct FeatureComparisonTableSection {
    /// The title above the group.
    var title: LocalizedStringResource
    /// The rows of the group.
    var features: [FeatureComparisonTableFeature]
}

/// A table that compares plans feature by feature, for a paywall.
///
/// A column per plan shows a checkmark, a dash or a short value for each feature, with the
/// features grouped in titled sections and the price and a button for each plan at the end.
/// The row of plan names stays pinned at the top while the rows scroll, and tapping a name
/// selects that plan and slides the tinted highlight to its column; with Reduce Motion it
/// moves without sliding. The badge stays on the recommended plan. VoiceOver reads each row
/// as one sentence: the feature, then what each plan offers. With large text the feature
/// names wrap and the plan columns keep their width, giving up to 70% of the table; at the
/// accessibility sizes each name moves above its values and the plans share the whole width.
/// Right to left, the columns are mirrored. VoiceOver reads a plan's price and period on its
/// button. The pinned row is drawn on the system background.
struct FeatureComparisonTable: View {
    /// The plans, one column each, from the leading edge. Two or three fit best.
    let plans: [FeatureComparisonTablePlan]
    /// The groups of features, from the top.
    let sections: [FeatureComparisonTableSection]
    /// The plan that is highlighted. Tapping a plan's name or its button sets it.
    @Binding var selection: FeatureComparisonTablePlan.ID
    /// The color of the highlight, the checkmarks, the badge and the buttons.
    var tint: Color = .indigo
    /// The text of the badge over the recommended plan.
    var badge: LocalizedStringResource = "Popular"
    /// Called with the plan whose button was tapped, after it is selected.
    var onChoose: (FeatureComparisonTablePlan.ID) -> Void = { _ in }

    @ScaledMetric(relativeTo: .subheadline) private var preferredColumnWidth: CGFloat = 80
    @State private var availableWidth: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let inset: CGFloat = 16
    private let highlightRadius: CGFloat = 14
    private let highlightOpacity = 0.12
    private let minimumTextScale = 0.7
    private let gap: CGFloat = 8

    private var columnWidth: CGFloat {
        FeatureComparisonTableLogic.planColumnWidth(
            available: availableWidth,
            planCount: plans.count,
            preferred: preferredColumnWidth,
            namesAbove: dynamicTypeSize.isAccessibilitySize
        )
    }

    private var selectedIndex: Int? {
        plans.firstIndex { $0.id == selection }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                Section {
                    ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                        VStack(spacing: 0) {
                            Text(section.title)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 20)
                                .padding(.bottom, 4)
                                .padding(.horizontal, inset)
                                .accessibilityAddTraits(.isHeader)

                            ForEach(Array(section.features.enumerated()), id: \.offset) { _, feature in
                                row(feature)
                            }
                        }
                    }

                    footer
                } header: {
                    header
                }
            }
            .background(alignment: .topTrailing) {
                highlight(RoundedRectangle(cornerRadius: highlightRadius))
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 - 2 * inset }
        .animation(reduceMotion ? nil : .snappy, value: selection)
    }

    private var header: some View {
        HStack(alignment: .bottom, spacing: 0) {
            Spacer(minLength: 0)

            ForEach(plans) { plan in
                Button {
                    selection = plan.id
                } label: {
                    VStack(spacing: 6) {
                        badgeView
                            .opacity(plan.isRecommended ? 1 : 0)
                            .accessibilityHidden(true)

                        Text(plan.name)
                            .font(.subheadline.bold())
                            .foregroundStyle(plan.id == selection ? tint : Color.primary)
                            .lineLimit(2)
                            .minimumScaleFactor(minimumTextScale)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 10)
                    .padding(.bottom, gap)
                    .frame(width: columnWidth)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(plan.isRecommended ? Text("\(plan.name), \(badge)") : Text(plan.name))
                .accessibilityAddTraits(plan.id == selection ? .isSelected : [])
            }
        }
        .padding(.horizontal, inset)
        .background(alignment: .topTrailing) {
            highlight(UnevenRoundedRectangle(topLeadingRadius: highlightRadius, topTrailingRadius: highlightRadius))
        }
        .background(.background)
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private var badgeView: some View {
        ViewThatFits(in: .horizontal) {
            Text(badge)
                .lineLimit(1)
            Image(systemName: "star.fill")
        }
        .font(.caption2.bold())
        .foregroundStyle(FeatureComparisonTableContrastingForeground(background: tint))
        .padding(.horizontal, gap)
        .padding(.vertical, 3)
        .background(tint, in: .capsule)
        .padding(.horizontal, 4)
    }

    private func row(_ feature: FeatureComparisonTableFeature) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: gap))
            : AnyLayout(HStackLayout(spacing: 0))

        return layout {
            Text(feature.name)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 0) {
                ForEach(plans.indices, id: \.self) { index in
                    cell(FeatureComparisonTableLogic.value(at: index, in: feature.values))
                        .frame(width: columnWidth)
                }
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, inset)
        .overlay(alignment: .bottom) {
            Divider()
                .padding(.leading, inset)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spokenRow(feature)))
    }

    @ViewBuilder
    private func cell(_ value: FeatureComparisonTableValue) -> some View {
        switch value {
        case .included:
            Image(systemName: "checkmark")
                .font(.body.weight(.semibold))
                .foregroundStyle(tint)
        case .excluded:
            Image(systemName: "minus")
                .font(.body)
                .foregroundStyle(.tertiary)
        case .text(let text):
            Text(text)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(minimumTextScale)
                .padding(.horizontal, 4)
        }
    }

    private var footer: some View {
        HStack(alignment: .top, spacing: 0) {
            Spacer(minLength: 0)

            ForEach(plans) { plan in
                let isSelected = plan.id == selection

                VStack(spacing: 2) {
                    Group {
                        Text(plan.price)
                            .font(.subheadline.bold())
                            .monospacedDigit()
                        Text(plan.period)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .accessibilityHidden(true)

                    Button {
                        selection = plan.id
                        onChoose(plan.id)
                    } label: {
                        ViewThatFits(in: .horizontal) {
                            Text("Choose")
                            Image(systemName: "arrow.forward")
                        }
                        .font(.footnote.bold())
                        .lineLimit(1)
                        .foregroundStyle(isSelected ? AnyShapeStyle(FeatureComparisonTableContrastingForeground(background: tint)) : AnyShapeStyle(tint))
                        .padding(.horizontal, gap)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isSelected ? tint : tint.opacity(0.15), in: .capsule)
                        .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, gap)
                    .accessibilityLabel(Text("Choose \(plan.name)"))
                    .accessibilityValue(Text("\(plan.price), \(plan.period)"))
                }
                .lineLimit(1)
                .minimumScaleFactor(minimumTextScale)
                .padding(.horizontal, 6)
                .padding(.top, 16)
                .padding(.bottom, 10)
                .frame(width: columnWidth)
            }
        }
        .padding(.horizontal, inset)
    }

    private func highlight(_ shape: some Shape) -> some View {
        let trailingColumns = CGFloat(plans.count - 1 - (selectedIndex ?? 0))

        return shape
            .fill(tint.opacity(highlightOpacity))
            .frame(width: columnWidth)
            .offset(x: -(inset + trailingColumns * columnWidth))
            .opacity(selectedIndex == nil ? 0 : 1)
            .accessibilityHidden(true)
    }

    private func spokenRow(_ feature: FeatureComparisonTableFeature) -> String {
        FeatureComparisonTableLogic.spokenRow(
            feature: String(localized: feature.name),
            plans: plans.map { String(localized: $0.name) },
            values: feature.values
        )
    }
}

/// The rules of a ``FeatureComparisonTable`` that do not need a view.
nonisolated enum FeatureComparisonTableLogic {
    private static let planShare: CGFloat = 0.7

    /// The value a plan shows in a row, or a dash when the row has none for it.
    static func value(at index: Int, in values: [FeatureComparisonTableValue]) -> FeatureComparisonTableValue {
        values.indices.contains(index) ? values[index] : .excluded
    }

    /// The sentence VoiceOver reads for a row: the feature, then each plan and what it offers.
    static func spokenRow(feature: String, plans: [String], values: [FeatureComparisonTableValue]) -> String {
        let offers = plans.indices.map { "\(plans[$0]), \(value(at: $0, in: values).spokenText)" }
        return "\(feature): " + offers.joined(separator: "; ")
    }

    /// The width of each plan column.
    ///
    /// Beside the feature names, it is the preferred width, narrowed so the names keep 30% of
    /// the room. With the names above the values, the plans share the whole width.
    static func planColumnWidth(available: CGFloat, planCount: Int, preferred: CGFloat, namesAbove: Bool = false) -> CGFloat {
        guard planCount > 0, available > 0 else { return 0 }
        let share = namesAbove ? 1 : planShare
        return min(namesAbove ? .infinity : preferred, available * share / CGFloat(planCount))
    }
}

/// White or black, whichever reads better on a ``FeatureComparisonTable`` tint.
nonisolated struct FeatureComparisonTableContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct FeatureComparisonTableDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var selection = "plus"
    @State private var chosen: FeatureComparisonTablePlan.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let plans = [
        FeatureComparisonTablePlan(id: "free", name: "Free", price: 0.0.formatted(.currency(code: "USD")), period: "forever"),
        FeatureComparisonTablePlan(id: "plus", name: "Plus", price: 3.99.formatted(.currency(code: "USD")), isRecommended: true),
        FeatureComparisonTablePlan(id: "pro", name: "Pro", price: 8.99.formatted(.currency(code: "USD"))),
    ]

    private let sections = [
        FeatureComparisonTableSection(title: "Notes", features: [
            FeatureComparisonTableFeature(name: "Sync across devices", values: [true, true, true]),
            FeatureComparisonTableFeature(name: "Storage", values: [.text("1 GB"), .text("50 GB"), .text("1 TB")]),
            FeatureComparisonTableFeature(name: "Offline notebooks", values: [false, true, true]),
            FeatureComparisonTableFeature(name: "Version history", values: [.text("7 days"), .text("1 year"), .text("Forever")]),
        ]),
        FeatureComparisonTableSection(title: "Sharing", features: [
            FeatureComparisonTableFeature(name: "Shared notebooks", values: [.text("1"), .text("10"), .text("No limit")]),
            FeatureComparisonTableFeature(name: "Comments and mentions", values: [false, true, true]),
            FeatureComparisonTableFeature(name: "Team admin controls", values: [false, false, true]),
            FeatureComparisonTableFeature(name: "Priority support", values: [false, false, true]),
        ]),
    ]

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                Image(systemName: "book.pages.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.indigo.gradient)
                    .accessibilityHidden(true)

                Text("Upgrade your notebook")
                    .font(.title2.bold())

                Group {
                    if let plan = plans.first(where: { $0.id == chosen }) {
                        Text("Continuing with \(plan.name)")
                    } else {
                        Text("Compare the plans and pick one.")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 8)

            FeatureComparisonTable(plans: plans, sections: sections, selection: $selection) { plan in
                chosen = plan
            }
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.2))
                guard !Task.isCancelled, isAutoPlaying else { return }
                let index = plans.firstIndex { $0.id == selection } ?? 0
                selection = plans[(index + 1) % plans.count].id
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
    FeatureComparisonTableDemo()
}
