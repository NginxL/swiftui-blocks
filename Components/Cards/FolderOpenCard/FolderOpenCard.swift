// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A folder drawn in code that opens to fan out the papers inside it.
///
/// Tapping the folder opens it: the front flap tilts forward in perspective and the papers rise
/// and fan out. Tapping a paper brings it forward, tapping it again puts it back, and tapping
/// the folder closes it. The folder keeps room above itself for the papers, so opening it never
/// covers the views around it, but a fan of four or five papers spills a little past its sides.
///
/// VoiceOver reads the flap as a button with the title and whether it is open, and each paper
/// as a button of its own while the folder is open. With Reduce Motion the flap stays flat and
/// the papers fade in where the fan would put them instead of rising. In a right-to-left layout
/// the fan runs from the right.
struct FolderOpenCard<Papers: View>: View {
    /// The name on the front flap, which VoiceOver reads as the label of the folder.
    let title: LocalizedStringResource
    /// The color of the folder. The title takes white or black from it.
    var color: Color = .blue
    /// The width of the folder, in points. Its height is 0.72 of it, and the room it keeps above
    /// for the papers adds 0.54 more.
    var size: CGFloat = 200
    /// Whether the folder is closed, open, or open with one paper in front.
    @Binding var state: FolderOpenCardState
    /// The papers, one view each, up to five. Each is drawn on its own sheet from the
    /// top-leading corner, and the folder ignores any past the fifth.
    ///
    /// Every sheet has a fixed size, 0.84 of `size` wide and about half of it tall, and clips
    /// anything taller: keep a paper's content short, or let it drop a line or a symbol at large
    /// Dynamic Type sizes, as the demo does with `ViewThatFits`.
    @ViewBuilder var papers: Papers

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var height: CGFloat { size * FolderOpenCardLogic.heightRatio }
    private var cornerRadius: CGFloat { size * 0.06 }
    private var paperCornerRadius: CGFloat { size * 0.035 }

    var body: some View {
        Group(subviews: papers) { subviews in
            let shown = Array(subviews.prefix(FolderOpenCardLogic.maxPapers))

            ZStack(alignment: .top) {
                back

                ForEach(shown.indices, id: \.self) { index in
                    paper(shown[index], index: index, count: shown.count)
                }

                flap
                    .zIndex(Double(FolderOpenCardLogic.maxPapers + 1))
            }
            .frame(width: size, height: height)
            .padding(.top, height * FolderOpenCardLogic.headroomRatio)
            .animation(reduceMotion ? .easeInOut(duration: 0.25) : .spring(duration: 0.5, bounce: 0.3), value: state)
        }
        .accessibilityElement(children: .contain)
    }

    private var back: some View {
        FolderOpenCardBackShape(cornerRadius: cornerRadius)
            .fill(color.mix(with: .black, by: 0.28).gradient)
            .contentShape(FolderOpenCardBackShape(cornerRadius: cornerRadius))
            .onTapGesture { state = state.tappingFolder() }
            .accessibilityHidden(true)
    }

    private var flap: some View {
        Button {
            state = state.tappingFolder()
        } label: {
            UnevenRoundedRectangle(
                topLeadingRadius: cornerRadius * 0.7,
                bottomLeadingRadius: cornerRadius,
                bottomTrailingRadius: cornerRadius,
                topTrailingRadius: cornerRadius * 0.7
            )
            .fill(LinearGradient(colors: [color.mix(with: .white, by: 0.18), color], startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .bottomLeading) {
                Text(title)
                    .font(.headline)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(FolderOpenCardContrastingForeground(background: color))
                    .padding(size * 0.07)
            }
            .shadow(color: .black.opacity(0.18), radius: 4, y: -1)
            .frame(height: height * 0.72)
        }
        .buttonStyle(.plain)
        .rotation3DEffect(
            .degrees(state.isOpen && !reduceMotion ? -34 : 0),
            axis: (x: 1, y: 0, z: 0),
            anchor: .bottom,
            perspective: 0.5
        )
        .frame(maxHeight: .infinity, alignment: .bottom)
        .accessibilityLabel(title)
        .accessibilityValue(Text(state.title))
        .accessibilitySortPriority(1)
    }

    private func paper(_ subview: Subview, index: Int, count: Int) -> some View {
        let placement = FolderOpenCardLogic.placement(index: index, count: count, state: state)
        let isFront = state == .front(index)

        return Button {
            state = state.tappingPaper(index)
        } label: {
            subview
                .padding(size * 0.05)
                .frame(width: size * 0.84, height: height * 0.7, alignment: .topLeading)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: paperCornerRadius))
                .clipShape(.rect(cornerRadius: paperCornerRadius))
                .overlay(.primary.opacity(0.08), in: .rect(cornerRadius: paperCornerRadius).stroke(lineWidth: 1))
                .contentShape(.rect(cornerRadius: paperCornerRadius))
                .shadow(color: .black.opacity(isFront ? 0.25 : 0.12), radius: isFront ? 12 : 3, y: isFront ? 6 : 1)
        }
        .buttonStyle(.plain)
        .scaleEffect(placement.scale)
        .rotationEffect(.degrees(placement.angle), anchor: .bottom)
        .offset(x: placement.x * size, y: (placement.y + FolderOpenCardLogic.paperTopRatio) * height)
        .animation(reduceMotion ? nil : .spring(duration: 0.55, bounce: 0.28).delay(Double(index) * 0.03), value: state)
        .opacity(reduceMotion && !state.isOpen ? 0 : 1)
        .zIndex(isFront ? Double(FolderOpenCardLogic.maxPapers + 2) : Double(index + 1))
        .accessibilityHidden(!state.isOpen)
        .accessibilityAddTraits(isFront ? .isSelected : [])
    }
}

/// Whether a ``FolderOpenCard`` is closed, open, or open with one of its papers in front.
nonisolated enum FolderOpenCardState: Equatable, Sendable {
    /// The papers wait inside, with only their tops showing.
    case closed
    /// The papers fan out above the folder.
    case open
    /// The folder is open and the paper at this index stands in front of the others.
    case front(Int)

    /// Whether the papers are out of the folder.
    var isOpen: Bool { self != .closed }

    /// What VoiceOver reads as the value of the folder.
    var title: LocalizedStringResource {
        switch self {
        case .closed: "Closed"
        case .open: "Open"
        case .front(let index): "Open, paper \(index + 1) in front"
        }
    }

    /// The state after a tap on the folder: a closed folder opens and an open one closes.
    func tappingFolder() -> Self {
        self == .closed ? .open : .closed
    }

    /// The state after a tap on the paper at `index`: it opens a closed folder, brings the paper
    /// forward, or puts it back when it is already in front.
    func tappingPaper(_ index: Int) -> Self {
        switch self {
        case .closed: .open
        case .open: .front(index)
        case .front(let current): current == index ? .open : .front(index)
        }
    }
}

/// Where a paper of a ``FolderOpenCard`` sits, relative to its place inside the closed folder.
nonisolated struct FolderOpenCardPlacement: Equatable, Sendable {
    /// The horizontal offset, as a fraction of the folder's width. Positive is trailing.
    var x: Double
    /// The vertical offset, as a fraction of the folder's height. Negative is up.
    var y: Double
    /// The rotation in degrees, around the bottom of the paper.
    var angle: Double
    /// The scale of the paper.
    var scale: Double = 1
}

/// The proportions of a ``FolderOpenCard`` and the fan of its papers.
nonisolated enum FolderOpenCardLogic {
    static let maxPapers = 5
    static let heightRatio = 0.72
    static let headroomRatio = 0.75
    static let paperTopRatio = 0.18

    private static let fanStep = 0.25
    private static let fanAngle = 10.0
    private static let fanRise = 0.6
    private static let fanDrop = 0.05

    /// How many of `count` papers the folder shows.
    static func visibleCount(_ count: Int) -> Int {
        min(max(count, 0), maxPapers)
    }

    /// The placement of the paper at `index` of `count`, a fan symmetric around the middle paper.
    static func placement(index: Int, count: Int, state: FolderOpenCardState) -> FolderOpenCardPlacement {
        let shown = max(visibleCount(count), 1)
        let position = Double(index) - Double(shown - 1) / 2

        switch state {
        case .closed:
            return FolderOpenCardPlacement(x: 0, y: 0, angle: position * 1.5)
        case .front(let front) where front == index && front < shown:
            return FolderOpenCardPlacement(x: 0, y: -0.78, angle: 0, scale: 1.2)
        case .open, .front:
            return FolderOpenCardPlacement(
                x: position * fanStep,
                y: -fanRise + position * position * fanDrop,
                angle: position * fanAngle
            )
        }
    }
}

/// The back panel of a ``FolderOpenCard``, with its tab at the top leading corner.
nonisolated struct FolderOpenCardBackShape: Shape {
    var cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let tabHeight = rect.height * 0.12
        let tabWidth = rect.width * 0.38
        let radius = min(cornerRadius, tabHeight)
        var path = Path()
        path.addRoundedRect(
            in: CGRect(x: rect.minX, y: rect.minY + tabHeight, width: rect.width, height: rect.height - tabHeight),
            cornerSize: CGSize(width: cornerRadius, height: cornerRadius),
            style: .continuous
        )
        path.addRoundedRect(
            in: CGRect(x: rect.minX, y: rect.minY, width: tabWidth, height: tabHeight * 2),
            cornerSize: CGSize(width: radius, height: radius),
            style: .continuous
        )
        return path
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct FolderOpenCardContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct FolderOpenCardDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var states: [FolderOpenCardState] = [.closed, .closed, .closed]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Documents")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))

                VStack(spacing: 4) {
                    FolderOpenCard(title: "Invoices", color: .blue, size: 180, state: $states[0]) {
                        FolderOpenCardDemoPaper(symbol: "doc.text", title: "INV-0142", detail: 1_240)
                        FolderOpenCardDemoPaper(symbol: "doc.text", title: "INV-0143", detail: 386.5)
                        FolderOpenCardDemoPaper(symbol: "doc.text", title: "INV-0144", detail: 2_015)
                    }
                    .zIndex(states[0].isOpen ? 1 : 0)

                    FolderOpenCard(title: "Travel", color: .orange, size: 180, state: $states[1]) {
                        FolderOpenCardDemoNote(symbol: "airplane", title: "Lisbon", detail: "Seat 14A · Gate B7")
                        FolderOpenCardDemoNote(symbol: "bed.double", title: "Hotel", detail: "Two nights")
                        FolderOpenCardDemoNote(symbol: "tram", title: "Day pass", detail: "Zones 1 and 2")
                        FolderOpenCardDemoNote(symbol: "map", title: "Old town", detail: "Walking route")
                    }
                    .zIndex(states[1].isOpen ? 1 : 0)

                    FolderOpenCard(title: "Notes", color: .yellow, size: 180, state: $states[2]) {
                        FolderOpenCardDemoNote(symbol: "lightbulb", title: "Ideas", detail: "A garden on the roof")
                        FolderOpenCardDemoNote(symbol: "cart", title: "Groceries", detail: "Lemons, rice, basil")
                    }
                    .zIndex(states[2].isOpen ? 1 : 0)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            var folder = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(0.4))
                guard !Task.isCancelled, isAutoPlaying else { return }
                states[folder] = .open

                try? await Task.sleep(for: .seconds(1.1))
                guard !Task.isCancelled, isAutoPlaying else { return }
                states[folder] = .front(1)

                try? await Task.sleep(for: .seconds(1.1))
                guard !Task.isCancelled, isAutoPlaying else { return }
                states[folder] = .closed
                folder = (folder + 1) % states.count
            }
        }
    }
}

private struct FolderOpenCardDemoPaper: View {
    let symbol: String
    let title: String
    let detail: Double

    var body: some View {
        ViewThatFits(in: .vertical) {
            content(showsSymbol: true)
            content(showsSymbol: false)
        }
        .accessibilityElement(children: .combine)
    }

    private func content(showsSymbol: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if showsSymbol {
                Image(systemName: symbol)
                    .foregroundStyle(.blue)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(.caption.weight(.semibold))
            Text(detail, format: .currency(code: "USD"))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }
}

private struct FolderOpenCardDemoNote: View {
    let symbol: String
    let title: LocalizedStringResource
    let detail: LocalizedStringResource

    var body: some View {
        ViewThatFits(in: .vertical) {
            content(showsSymbol: true, lineLimit: 2)
            content(showsSymbol: false, lineLimit: 2)
            content(showsSymbol: false, lineLimit: 1)
        }
        .accessibilityElement(children: .combine)
    }

    private func content(showsSymbol: Bool, lineLimit: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if showsSymbol {
                Image(systemName: symbol)
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(.caption.weight(.semibold))
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .lineLimit(lineLimit)
        .minimumScaleFactor(0.5)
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
    FolderOpenCardDemo()
}
