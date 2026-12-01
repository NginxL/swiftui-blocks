// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// One category of a ``StorageUsageBar``.
struct StorageUsageBarSegment: Identifiable, Equatable {
    /// What tells the segment apart, and what ``StorageUsageBar/selection`` holds. Unique in a bar.
    let id: String
    /// The name shown in the legend and read by VoiceOver.
    let title: LocalizedStringResource
    /// The amount the category takes, in the unit of the bar. Zero, negative and non-finite values
    /// take no room in the bar.
    let value: Double
    /// The fill of the segment and of its dot in the legend.
    let color: Color
}

/// A rounded bar split into colored segments in proportion to what each category takes, like the
/// storage screen of a phone.
///
/// What the segments leave is the free space, listed last in the legend under the bar. Tapping a
/// segment or its legend row selects it: the other segments dim and the line over the bar shows
/// its size and share of the capacity. Tapping it again, or the free space, clears the selection.
/// A segment too small to see keeps a minimum width, taken from the free space first and then
/// from the larger segments. When the values add up to more than the capacity, the bar is full
/// and each share is measured against their sum.
///
/// The segments grow one after another when the bar appears and slide to their new widths when
/// the values change. With Reduce Motion they are there at once and change without sliding. In a
/// right-to-left layout the segments start from the right. VoiceOver reads the bar as one summary
/// and each legend row as its name, size and share.
struct StorageUsageBar: View {
    /// The categories, in the order they fill the bar from the leading edge.
    let segments: [StorageUsageBarSegment]
    /// How much fits, in ``unit``. Zero measures the segments against their sum, and the caption
    /// and VoiceOver then give only the used amount, without "of".
    let capacity: Double
    /// The id of the selected segment, or `nil`. An id that is not in ``segments`` selects nothing.
    @Binding var selection: String?
    /// The unit of ``capacity`` and of every value, used to write sizes such as "38.2 GB".
    var unit: UnitInformationStorage = .gigabytes

    @State private var revealedCount = 0
    @ScaledMetric(relativeTo: .body) private var barHeight: CGFloat = 22
    @ScaledMetric(relativeTo: .subheadline) private var dotSize: CGFloat = 10
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let gap: CGFloat = 2
    private let minimumSegmentWidth: CGFloat = 6
    private let dimmedOpacity = 0.3
    private let minimumTapSize: CGFloat = 44

    private var values: [Double] { segments.map(\.value) }
    private var used: Double { StorageUsageBarLogic.used(values) }
    private var shownSegments: [StorageUsageBarSegment] {
        segments.filter { StorageUsageBarLogic.sanitized($0.value) > 0 }
    }
    private var selectedSegment: StorageUsageBarSegment? {
        segments.first { $0.id == selection }
    }
    private var visibleCount: Int { reduceMotion ? .max : revealedCount }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            caption
            bar
            legend
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: segments)
        .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: capacity)
        .animation(.snappy(duration: 0.25), value: selection)
        .task {
            guard !reduceMotion else {
                revealedCount = .max
                return
            }
            while revealedCount < shownSegments.count {
                try? await Task.sleep(for: .milliseconds(revealedCount == 0 ? 300 : 150))
                guard !Task.isCancelled else { return }
                withAnimation(.smooth(duration: 0.45)) { revealedCount += 1 }
            }
            revealedCount = .max
        }
    }

    private var caption: some View {
        let segment = selectedSegment

        return adaptiveStack {
            HStack(spacing: 8) {
                if let segment {
                    Circle()
                        .fill(segment.color)
                        .frame(width: dotSize, height: dotSize)
                        .accessibilityHidden(true)
                }
                Text(segment?.title ?? "Used")
            }
            .font(.headline)
            .frame(maxWidth: .infinity, alignment: .leading)

            Group {
                if let segment {
                    Text("\(size(segment.value)) · \(percent(segment.value))")
                } else if let total = StorageUsageBarLogic.shownCapacity(capacity) {
                    Text("\(size(used)) of \(size(total))")
                } else {
                    Text(size(used))
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .monospacedDigit()
            .contentTransition(reduceMotion ? .opacity : .numericText())
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var bar: some View {
        let shown = shownSegments
        let values = shown.map(\.value)

        return GeometryReader { proxy in
            let gaps = gap * CGFloat(max(shown.count - 1, 0))
            let widths = StorageUsageBarLogic.widths(
                for: values,
                capacity: capacity,
                in: max(proxy.size.width - gaps, 0),
                minimumWidth: minimumSegmentWidth
            )

            HStack(spacing: gap) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, segment in
                    Rectangle()
                        .fill(segment.color)
                        .frame(width: index < visibleCount ? widths[index] : 0)
                        .opacity(isDimmed(segment) ? dimmedOpacity : 1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: barHeight)
            .background(.quaternary)
            .clipShape(.rect(cornerRadius: barHeight * 0.3, style: .continuous))
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .onTapGesture { location in
                let x = layoutDirection == .rightToLeft ? proxy.size.width - location.x : location.x
                guard let index = StorageUsageBarLogic.segmentIndex(atX: x, in: widths, gap: gap) else {
                    selection = nil
                    return
                }
                toggle(shown[index].id)
            }
        }
        .frame(height: max(barHeight, minimumTapSize))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Storage"))
        .accessibilityValue(barValue)
    }

    private var barValue: Text {
        guard let total = StorageUsageBarLogic.shownCapacity(capacity) else {
            return Text("\(size(used)) used")
        }
        return Text("\(size(used)) of \(size(total)) used")
    }

    private var legend: some View {
        let free = StorageUsageBarLogic.free(of: values, capacity: capacity)

        return VStack(spacing: 0) {
            ForEach(segments) { segment in
                let isSelected = segment.id == selectedSegment?.id

                Button {
                    toggle(segment.id)
                } label: {
                    legendRow(Text(segment.title), size: size(segment.value), dot: segment.color, isDimmed: isDimmed(segment))
                        .fontWeight(isSelected ? .semibold : nil)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(segment.title))
                .accessibilityValue(Text("\(size(segment.value)), \(percent(segment.value))"))
                .accessibilityAddTraits(isSelected ? .isSelected : [])

                if segment.id != segments.last?.id || free > 0 {
                    Divider()
                }
            }

            if free > 0 {
                legendRow(Text("Free"), size: size(free), dot: .quaternary, isDimmed: false)
                    .accessibilityElement(children: .combine)
            }
        }
    }

    private func legendRow(_ title: Text, size: String, dot: some ShapeStyle, isDimmed: Bool) -> some View {
        adaptiveStack {
            HStack(spacing: 10) {
                Circle()
                    .fill(dot)
                    .frame(width: dotSize, height: dotSize)
                    .opacity(isDimmed ? dimmedOpacity : 1)
                    .accessibilityHidden(true)
                title
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(size)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .font(.subheadline)
        .padding(.vertical, 6)
        .frame(minHeight: minimumTapSize)
        .contentShape(.rect)
    }

    private func adaptiveStack(@ViewBuilder content: () -> some View) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout(content)
    }

    private func isDimmed(_ segment: StorageUsageBarSegment) -> Bool {
        selectedSegment.map { $0.id != segment.id } ?? false
    }

    private func toggle(_ id: String) {
        selection = selection == id ? nil : id
    }

    private func size(_ value: Double) -> String {
        Measurement(value: StorageUsageBarLogic.sanitized(value), unit: unit).formatted(.byteCount(style: .file))
    }

    private func percent(_ value: Double) -> String {
        StorageUsageBarLogic.share(of: value, in: values, capacity: capacity)
            .formatted(.percent.precision(.significantDigits(1...2)))
    }
}

nonisolated enum StorageUsageBarLogic {
    static func sanitized(_ value: Double) -> Double {
        value.isFinite ? max(value, 0) : 0
    }

    static func used(_ values: [Double]) -> Double {
        values.reduce(0) { $0 + sanitized($1) }
    }

    static func free(of values: [Double], capacity: Double) -> Double {
        max(sanitized(capacity) - used(values), 0)
    }

    /// The capacity to write after "of", or `nil` when there is none to write.
    static func shownCapacity(_ capacity: Double) -> Double? {
        sanitized(capacity) > 0 ? capacity : nil
    }

    /// The part of the bar a value takes: of the capacity, or of the used amount when it is larger.
    static func share(of value: Double, in values: [Double], capacity: Double) -> Double {
        let scale = max(sanitized(capacity), used(values))
        return scale > 0 ? sanitized(value) / scale : 0
    }

    /// The width of each value in a bar of `width` points. A value that would be thinner than
    /// `minimumWidth` gets that width, paid for by the free part first and then by shrinking the
    /// wider values in proportion, so the widths never add up to more than `width`.
    static func widths(for values: [Double], capacity: Double, in width: CGFloat, minimumWidth: CGFloat) -> [CGFloat] {
        let values = values.map(sanitized)
        let scale = max(sanitized(capacity), used(values))
        let shown = values.indices.filter { values[$0] > 0 }
        guard scale > 0, width > 0, !shown.isEmpty else { return values.map { _ in 0 } }

        let natural = values.map { CGFloat($0 / scale) * width }
        let minimum = min(max(minimumWidth, 0), width / CGFloat(shown.count))
        var pinned = Set(shown.filter { natural[$0] < minimum })
        while true {
            let flexible = shown.filter { !pinned.contains($0) }
            let room = width - CGFloat(pinned.count) * minimum
            let flexibleWidth = flexible.reduce(0) { $0 + natural[$1] }
            let factor = flexibleWidth > room ? room / flexibleWidth : 1
            let squeezed = flexible.filter { natural[$0] * factor < minimum }
            guard squeezed.isEmpty else {
                pinned.formUnion(squeezed)
                continue
            }
            return values.indices.map { index in
                guard values[index] > 0 else { return 0 }
                return pinned.contains(index) ? minimum : natural[index] * factor
            }
        }
    }

    /// The index of the width under `x`, measured from the leading edge. The gap after a segment
    /// belongs to it, and a point past the last one, on the free part, finds nothing.
    static func segmentIndex(atX x: CGFloat, in widths: [CGFloat], gap: CGFloat) -> Int? {
        guard x >= 0 else { return nil }
        var end: CGFloat = 0
        for (index, width) in widths.enumerated() {
            end += width + gap
            if x < end { return index }
        }
        return nil
    }
}

// MARK: - Demo

private enum StorageUsageBarDemoDevice: String, CaseIterable, Identifiable {
    case phone, tablet

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .phone: "Phone"
        case .tablet: "Tablet"
        }
    }

    var capacity: Double {
        switch self {
        case .phone: 128
        case .tablet: 256
        }
    }

    var segments: [StorageUsageBarSegment] {
        let values: [Double] = switch self {
        case .phone: [24.6, 38.2, 12.4, 0.3, 10.9]
        case .tablet: [41.3, 18.6, 96.8, 0.2, 12.1]
        }
        return [
            StorageUsageBarSegment(id: "apps", title: "Apps", value: values[0], color: .blue),
            StorageUsageBarSegment(id: "photos", title: "Photos", value: values[1], color: .orange),
            StorageUsageBarSegment(id: "media", title: "Media", value: values[2], color: .pink),
            StorageUsageBarSegment(id: "mail", title: "Mail", value: values[3], color: .green),
            StorageUsageBarSegment(id: "system", title: "System", value: values[4], color: .gray),
        ]
    }
}

struct StorageUsageBarDemo: View {
    @State private var device = StorageUsageBarDemoDevice.phone
    @State private var selection: String?
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Storage")
                    .font(.largeTitle.bold())

                // A closure, not `show` itself: Swift 6.3 crashes converting the method to this setter.
                Picker("Device", selection: Binding(get: { device }, set: { show($0) })) {
                    ForEach(StorageUsageBarDemoDevice.allCases) { device in
                        Text(device.title).tag(device)
                    }
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 12) {
                    Text(Measurement(value: device.capacity, unit: UnitInformationStorage.gigabytes).formatted(.byteCount(style: .file)))
                        .font(.title.bold())
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : .smooth, value: device)

                    StorageUsageBar(segments: device.segments, capacity: device.capacity, selection: $selection)
                        .id(device)
                }
                .padding(16)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(step == 0 ? 1.2 : step.isMultiple(of: 2) ? 1.7 : 2.8))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if step.isMultiple(of: 2) {
                    selection = device.segments.max { $0.value < $1.value }?.id
                } else {
                    show(device == .phone ? .tablet : .phone)
                }
                step += 1
            }
        }
    }

    private func show(_ newDevice: StorageUsageBarDemoDevice) {
        selection = nil
        device = newDevice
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
    StorageUsageBarDemo()
}
