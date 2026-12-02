// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

nonisolated enum TearOffTicketCardLogic {
    /// How far a horizontal drag on screen pulls the stub away from the perforation, in points.
    ///
    /// A drag toward the body pulls nothing. In a right-to-left layout the stub sits on the left,
    /// so a drag to the left pulls it.
    static func pull(for translation: CGFloat, layoutDirection: LayoutDirection) -> CGFloat {
        max(layoutDirection == .rightToLeft ? -translation : translation, 0)
    }

    /// Whether a drag that has just started belongs to the stub.
    ///
    /// Only a mostly horizontal drag does. A vertical one, or a diagonal tie, is left to an
    /// enclosing scroll view.
    static func claimsDrag(translation: CGSize) -> Bool {
        abs(translation.width) > abs(translation.height)
    }

    /// How far along the tear is, from 0 to 1, for a pull and the distance that tears the stub.
    static func progress(pull: CGFloat, distance: CGFloat) -> CGFloat {
        guard distance > 0 else { return 0 }
        return min(max(pull / distance, 0), 1)
    }

    /// Whether a pull is long enough to tear the stub off.
    static func tears(pull: CGFloat, distance: CGFloat) -> Bool {
        distance > 0 && pull >= distance
    }

    /// The widths of a barcode for `code`, in units, alternating bar and gap and starting and
    /// ending with a bar. The same code always gives the same bars.
    static func bars(for code: String) -> [Int] {
        var widths = [1, 1, 1, 1]
        for byte in code.utf8.map(Int.init) {
            widths += [byte % 3 + 1, byte / 5 % 2 + 1, byte / 7 % 3 + 1, byte / 21 % 2 + 1]
        }
        return widths + [1, 1, 1]
    }
}

/// A ticket with a stub you tear off along a dotted perforation to mark it as used.
///
/// Drag the stub away from the body: it leans around its corner as it comes, and once it has
/// travelled `tearDistance` it comes off, falls and fades, `isUsed` turns true and a stamp marks
/// the body. Released sooner, it springs back. Setting `isUsed` yourself plays the same tear, and
/// setting it back to false brings a new stub.
///
/// In a right-to-left layout the stub is on the left and is pulled to the left. With Reduce
/// Motion on, the stub fades out where it is instead of falling. VoiceOver reads the ticket as
/// one element with a Use ticket action.
struct TearOffTicketCard<Content: View, Stub: View>: View {
    /// Whether the stub has been torn off. The ticket writes it when the stub comes off.
    @Binding var isUsed: Bool
    /// The width of the stub, in points.
    var stubWidth: CGFloat = 96
    /// How far the stub has to be pulled before it comes off, in points.
    var tearDistance: CGFloat = 60
    /// The color of the paper. The perforation, the stamp and the content's default foreground
    /// take white or black from it.
    var paper: Color = Color(.secondarySystemGroupedBackground)
    /// The text of the stamp on a used ticket.
    var stampText: LocalizedStringResource = "Used"
    /// The main part of the ticket, which stays.
    @ViewBuilder var content: () -> Content
    /// The part that tears off, such as a ``TearOffTicketCardBarcode``.
    @ViewBuilder var stub: () -> Stub

    private let cornerRadius: CGFloat = 20
    private let notchRadius: CGFloat = 14
    private let maxLean: Double = 9

    @State private var pull: CGFloat = 0
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var ink: TearOffTicketCardContrastingForeground {
        TearOffTicketCardContrastingForeground(background: paper)
    }

    var body: some View {
        HStack(spacing: 0) {
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(paper)
                .clipShape(piece(perforatedEdge: .trailing))
                .overlay(alignment: .trailing) { perforation }
                .overlay(alignment: .trailing) { stamp }

            ZStack {
                if !isUsed {
                    stubPiece
                }
            }
            .frame(width: stubWidth)
            .frame(maxHeight: .infinity)
            .animation(reduceMotion ? .easeOut(duration: 0.3) : .easeIn(duration: 0.55), value: isUsed)
        }
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(ink)
        .sensoryFeedback(.success, trigger: isUsed) { _, used in used }
        .accessibilityElement(children: .combine)
        .accessibilityActions {
            if !isUsed {
                Button("Use ticket") { isUsed = true }
            }
        }
    }

    private var stubPiece: some View {
        let progress = TearOffTicketCardLogic.progress(pull: pull, distance: tearDistance)

        return stub()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(paper)
            .clipShape(piece(perforatedEdge: .leading))
            .contentShape(piece(perforatedEdge: .leading))
            .rotationEffect(.degrees(reduceMotion ? 0 : progress * maxLean), anchor: .bottomLeading)
            .offset(x: pull)
            .gesture(TearOffTicketCardPan(onChange: drag, onEnd: release))
            .transition(
                .asymmetric(
                    insertion: .opacity,
                    removal: reduceMotion ? .opacity : .modifier(active: TearOffTicketCardFall(isFalling: true), identity: TearOffTicketCardFall(isFalling: false))
                )
            )
    }

    private func drag(_ translation: CGFloat) {
        guard !isUsed else { return }
        let pulled = TearOffTicketCardLogic.pull(for: translation, layoutDirection: layoutDirection)
        if TearOffTicketCardLogic.tears(pull: pulled, distance: tearDistance) {
            isUsed = true
        } else {
            pull = pulled
        }
    }

    private func release() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.45)) { pull = 0 }
    }

    private func piece(perforatedEdge: HorizontalEdge) -> TearOffTicketCardShape {
        TearOffTicketCardShape(perforatedEdge: perforatedEdge, cornerRadius: cornerRadius, notchRadius: notchRadius)
    }

    private var perforation: some View {
        TearOffTicketCardPerforation()
            .stroke(ink.opacity(0.45), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 7]))
            .frame(width: 2)
            .padding(.vertical, notchRadius + 6)
            .offset(x: 1)
            .accessibilityHidden(true)
    }

    private var stamp: some View {
        ZStack {
            if isUsed {
                Text(stampText)
                    .font(.system(.title, design: .rounded, weight: .black))
                    .textCase(.uppercase)
                    .tracking(2)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 3))
                    .foregroundStyle(ink.opacity(0.8))
                    .rotationEffect(.degrees(-12))
                    .padding(.trailing, notchRadius * 2)
                    .transition(reduceMotion ? .opacity : .scale(scale: 1.8).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.3) : .spring(duration: 0.35, bounce: 0.35).delay(isUsed ? 0.25 : 0), value: isUsed)
    }
}

/// The outline of one part of a ticket: rounded on the outside, straight along the perforation,
/// with a half notch cut into each of its corners there.
///
/// Two of them side by side, one perforated on its trailing edge and one on its leading edge, make
/// a whole ticket with a round notch at each end of the perforation.
nonisolated struct TearOffTicketCardShape: Shape {
    /// The edge along the perforation, where the notches cut in.
    var perforatedEdge: HorizontalEdge
    /// The radius of the outer corners, in points.
    var cornerRadius: CGFloat = 20
    /// The radius of the notches, in points.
    var notchRadius: CGFloat = 14

    func path(in rect: CGRect) -> Path {
        let limit = min(rect.width, rect.height) / 2
        let corner = min(cornerRadius, limit)
        let notch = min(notchRadius, limit)

        var path = Path()
        path.move(to: CGPoint(x: rect.minX + corner, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - notch, y: rect.minY))
        path.addRelativeArc(center: CGPoint(x: rect.maxX, y: rect.minY), radius: notch, startAngle: .degrees(180), delta: .degrees(-90))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - notch))
        path.addRelativeArc(center: CGPoint(x: rect.maxX, y: rect.maxY), radius: notch, startAngle: .degrees(270), delta: .degrees(-90))
        path.addLine(to: CGPoint(x: rect.minX + corner, y: rect.maxY))
        path.addRelativeArc(center: CGPoint(x: rect.minX + corner, y: rect.maxY - corner), radius: corner, startAngle: .degrees(90), delta: .degrees(90))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + corner))
        path.addRelativeArc(center: CGPoint(x: rect.minX + corner, y: rect.minY + corner), radius: corner, startAngle: .degrees(180), delta: .degrees(90))
        path.closeSubpath()

        guard perforatedEdge == .leading else { return path }
        return path.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: rect.minX + rect.maxX, ty: 0))
    }
}

/// A barcode drawn from bars that run across it, stacked from top to bottom, for the stub of a
/// ``TearOffTicketCard``.
///
/// The bars come from the characters of `code`, so the same code always looks the same. They take
/// the foreground style.
struct TearOffTicketCardBarcode: View {
    /// The text the bars are made from.
    let code: String

    var body: some View {
        let bars = TearOffTicketCardLogic.bars(for: code)
        let units = CGFloat(max(bars.reduce(0, +), 1))

        Canvas { context, size in
            let unit = size.height / units
            var y: CGFloat = 0
            for (index, width) in bars.enumerated() {
                let height = CGFloat(width) * unit
                if index.isMultiple(of: 2) {
                    context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: height)), with: .foreground)
                }
                y += height
            }
        }
        .accessibilityHidden(true)
    }
}

// A UIKit pan, because a SwiftUI drag on the stub keeps an enclosing scroll view from scrolling.
private struct TearOffTicketCardPan: UIGestureRecognizerRepresentable {
    let onChange: (CGFloat) -> Void
    let onEnd: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> TearOffTicketCardPanDelegate {
        TearOffTicketCardPanDelegate()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            onChange(recognizer.location(in: nil).x - context.coordinator.touchDown.x)
        case .ended, .cancelled, .failed:
            onEnd()
        default:
            break
        }
    }
}

private final class TearOffTicketCardPanDelegate: NSObject, UIGestureRecognizerDelegate {
    var touchDown: CGPoint = .zero

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if gestureRecognizer.numberOfTouches == 0 {
            touchDown = touch.location(in: nil)
        }
        return true
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        let location = gestureRecognizer.location(in: nil)
        return TearOffTicketCardLogic.claimsDrag(translation: CGSize(width: location.x - touchDown.x, height: location.y - touchDown.y))
    }
}

private nonisolated struct TearOffTicketCardPerforation: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
    }
}

private struct TearOffTicketCardFall: ViewModifier {
    let isFalling: Bool

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(isFalling ? 32 : 0), anchor: .bottomLeading)
            .offset(x: isFalling ? 40 : 0, y: isFalling ? 260 : 0)
            .opacity(isFalling ? 0 : 1)
    }
}

nonisolated struct TearOffTicketCardContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct TearOffTicketCardDemo: View {
    @State private var isUsed = false
    @State private var stubs = 1
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let paper = Color(red: 0.32, green: 0.24, blue: 0.78)

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 6) {
                    Text("Your ticket")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text(isUsed ? "Checked in. Enjoy the show." : "Tear off the stub at the gate.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                TearOffTicketCard(isUsed: $isUsed, paper: paper) {
                    details
                } stub: {
                    stubContent
                }
                .shadow(color: paper.opacity(0.35), radius: 18, y: 10)

                Button("New stub", systemImage: "arrow.counterclockwise") {
                    isUsed = false
                    stubs += 1
                }
                .buttonStyle(.bordered)
                .disabled(!isUsed)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 40)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(isUsed ? 1.0 : 2.2))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if isUsed {
                    isUsed = false
                    stubs += 1
                } else {
                    isUsed = true
                    if reduceMotion { return }
                }
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Open air · Live", systemImage: "music.note")
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .tracking(1.2)
                .opacity(0.8)

            Text("Night Garden Sessions")
                .font(.system(.title, design: .rounded, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)

            Text("Sat, June 13 · 8:30 PM")
                .font(.subheadline)
                .opacity(0.85)

            let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 20))
            layout {
                field("Gate", "B")
                field("Row", "12")
                field("Seat", "24")
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RadialGradient(colors: [.white.opacity(0.14), .clear], center: .topTrailing, startRadius: 0, endRadius: 200))
    }

    private func field(_ title: LocalizedStringResource, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .textCase(.uppercase)
                .opacity(0.7)
            Text(verbatim: value)
                .font(.headline.monospacedDigit())
        }
        .accessibilityElement(children: .combine)
    }

    private var stubContent: some View {
        VStack(spacing: 10) {
            Text("Admit one")
                .font(.caption2.weight(.bold))
                .textCase(.uppercase)
                .tracking(1)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.5)
            TearOffTicketCardBarcode(code: "NG-\(stubs + 426)")
                .frame(maxHeight: .infinity)
                .padding(.horizontal, 6)
            Text(verbatim: "No. \(stubs + 426)")
                .font(.caption2.monospacedDigit())
                .opacity(0.8)
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.12))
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
    TearOffTicketCardDemo()
}
