// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// The details of a payment that a ``PaymentSuccessScreen`` shows on its receipt.
nonisolated struct PaymentSuccessScreenReceipt: Sendable {
    /// The amount paid, in `currencyCode`.
    var amount: Decimal
    /// The ISO 4217 code of the currency, like `USD` or `EUR`.
    var currencyCode: String
    /// Who was paid.
    var recipient: String
    /// When the payment was made.
    var date: Date
    /// The name of the payment method, like a card or an account.
    var method: String
    /// The number of the card or account. Only its last four digits are shown.
    var methodNumber: String
    /// The reference of the payment, shown in groups of four and copied as it is given.
    var reference: String
}

/// How a payment ended.
nonisolated enum PaymentSuccessScreenOutcome: Equatable, Sendable {
    /// The payment went through.
    case success
    /// The payment was turned down, for the reason given.
    case failure(LocalizedStringResource)
}

/// A payment confirmation screen: a badge that draws its checkmark, the amount, a line of status
/// and a receipt card with the details, over Done and Share receipt buttons.
///
/// A ``PaymentSuccessScreenOutcome/failure(_:)`` shows a cross, the reason and a Try again
/// button instead of Share receipt. The badge scales in with a burst of soft rings, the glyph
/// draws itself and the receipt slides up; with Reduce Motion everything fades in instead.
/// VoiceOver announces the result when the screen appears and reads each line of the receipt as
/// a label and a value. To play the entrance again, give the screen a new `id`.
struct PaymentSuccessScreen: View {
    /// The details of the payment.
    let receipt: PaymentSuccessScreenReceipt
    /// Whether the payment went through or why it did not.
    var outcome: PaymentSuccessScreenOutcome = .success
    /// Runs when Done is tapped.
    let onDone: () -> Void
    /// Runs when Try again is tapped, on a failed payment.
    var onRetry: () -> Void = {}

    @State private var hasAppeared = false
    @State private var isCopied = false
    @ScaledMetric(relativeTo: .largeTitle) private var badgeSize = 88.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let cardRadius: CGFloat = 20
    private let notchRadius: CGFloat = 11
    private let cardPadding: CGFloat = 20

    private var isSuccess: Bool { outcome == .success }
    private var tint: Color { isSuccess ? .green : .red }
    private var amountText: String { receipt.amount.formatted(.currency(code: receipt.currencyCode)) }
    private var spokenMethod: Text {
        let digits = PaymentSuccessScreenLogic.lastFour(of: receipt.methodNumber)
        return digits.isEmpty ? Text(receipt.method) : Text("\(receipt.method) ending in \(digits)")
    }
    private var maskedMethod: String { PaymentSuccessScreenLogic.maskedMethod(receipt.method, number: receipt.methodNumber) }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                badge
                summary
                card
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 32)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { buttons }
        .background(Color(.systemGroupedBackground))
        .onAppear { hasAppeared = true }
        .task { await announce() }
    }

    // MARK: - Pieces

    private var badge: some View {
        ZStack {
            if !reduceMotion {
                ForEach(0..<3, id: \.self) { ring in
                    Circle()
                        .stroke(tint.opacity(0.35), lineWidth: 6)
                        .scaleEffect(hasAppeared ? 1.6 + 0.25 * Double(ring) : 1)
                        .opacity(hasAppeared ? 0 : 1)
                        .animation(.easeOut(duration: 0.9).delay(0.25 + 0.1 * Double(ring)), value: hasAppeared)
                }
            }

            Circle()
                .fill(tint.gradient)

            PaymentSuccessScreenGlyph(isSuccess: isSuccess)
                .trim(from: 0, to: hasAppeared || reduceMotion ? 1 : 0)
                .stroke(.white, style: StrokeStyle(lineWidth: badgeSize * 0.08, lineCap: .round, lineJoin: .round))
                .animation(.easeOut(duration: 0.4).delay(0.3), value: hasAppeared)
                .environment(\.layoutDirection, .leftToRight)
        }
        .frame(width: badgeSize, height: badgeSize)
        .scaleEffect(hasAppeared || reduceMotion ? 1 : 0.2)
        .opacity(hasAppeared ? 1 : 0)
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(duration: 0.5, bounce: 0.45), value: hasAppeared)
        .padding(.vertical, badgeSize * 0.2)
        .accessibilityHidden(true)
    }

    private var summary: some View {
        VStack(spacing: 6) {
            Text(receipt.amount, format: .currency(code: receipt.currencyCode))
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .monospacedDigit()

            Text(isSuccess ? "Payment successful" : "Payment failed")
                .font(.headline)
                .foregroundStyle(isSuccess ? Color.secondary : Color.red)

            if case .failure(let reason) = outcome {
                Text(reason)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .modifier(PaymentSuccessScreenEntrance(isShown: hasAppeared, delay: 0.4, reduceMotion: reduceMotion))
    }

    private var card: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Text(receipt.recipient.prefix(1))
                    .font(.headline)
                    .foregroundStyle(tint)
                    .frame(width: badgeSize * 0.5, height: badgeSize * 0.5)
                    .background(tint.opacity(0.15), in: .circle)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("To")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(receipt.recipient)
                        .font(.headline)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("To"))
                .accessibilityValue(Text(receipt.recipient))
            }
            .padding(cardPadding)
            .background(Color(.secondarySystemGroupedBackground), in: PaymentSuccessScreenTicketHalf(isTop: true, cornerRadius: cardRadius, notchRadius: notchRadius))

            VStack(spacing: 14) {
                row("Date") {
                    Text(receipt.date, format: .dateTime.day().month().year().hour().minute())
                }
                row("Method", value: spokenMethod) {
                    Text(maskedMethod)
                }
                referenceRow
            }
            .padding(cardPadding)
            .background(Color(.secondarySystemGroupedBackground), in: PaymentSuccessScreenTicketHalf(isTop: false, cornerRadius: cardRadius, notchRadius: notchRadius))
            .overlay(alignment: .top) {
                PaymentSuccessScreenDash()
                    .stroke(.separator, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                    .frame(height: 1)
                    .padding(.horizontal, notchRadius + 8)
            }
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.08), radius: 12, y: 5)
        .modifier(PaymentSuccessScreenEntrance(isShown: hasAppeared, delay: 0.5, distance: 40, reduceMotion: reduceMotion))
    }

    private var referenceRow: some View {
        HStack(spacing: 8) {
            row("Reference", value: Text(receipt.reference).speechSpellsOutCharacters()) {
                Text(PaymentSuccessScreenLogic.groupedReference(receipt.reference))
                    .monospaced()
            }

            Button(action: copyReference) {
                Image(systemName: "doc.on.doc")
                    .hidden()
                    .overlay {
                        Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .padding(13)
                    .contentShape(.rect)
                    .padding(-13)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text(isCopied ? "Reference copied" : "Copy reference"))
        }
    }

    private func row(_ label: LocalizedStringResource, value: Text? = nil, @ViewBuilder content: () -> Text) -> some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        let text = content()

        return layout {
            Text(label)
                .foregroundStyle(.secondary)
            if !isStacked {
                Spacer(minLength: 12)
            }
            text
                .fontWeight(.medium)
                .multilineTextAlignment(isStacked ? .leading : .trailing)
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(value ?? text)
    }

    private var buttons: some View {
        VStack(spacing: 10) {
            if isSuccess {
                Button(action: onDone) {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                ShareLink(item: shareText) {
                    Label("Share receipt", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            } else {
                Button(action: onRetry) {
                    Text("Try again").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button(action: onDone) {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .controlSize(.large)
        .fontWeight(.semibold)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(.bar)
        .modifier(PaymentSuccessScreenEntrance(isShown: hasAppeared, delay: 0.7, reduceMotion: reduceMotion))
    }

    // MARK: - Actions

    private var shareText: String {
        let date = receipt.date.formatted(date: .abbreviated, time: .shortened)
        return String(localized: "Paid \(amountText) to \(receipt.recipient)\n\(date)\n\(maskedMethod)\nReference \(receipt.reference)")
    }

    private func copyReference() {
        UIPasteboard.general.string = receipt.reference
        isCopied = true
        AccessibilityNotification.Announcement(String(localized: "Reference copied")).post()
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            isCopied = false
        }
    }

    private func announce() async {
        try? await Task.sleep(for: .seconds(0.6))
        guard !Task.isCancelled else { return }
        let message = switch outcome {
        case .success:
            String(localized: "Payment of \(amountText) to \(receipt.recipient) successful")
        case .failure(let reason):
            String(localized: "Payment failed. \(String(localized: reason))")
        }
        AccessibilityNotification.Announcement(message).post()
    }
}

/// The rules of a ``PaymentSuccessScreen`` that do not need a view.
nonisolated enum PaymentSuccessScreenLogic {
    private static let digitsShown = 4
    private static let groupSize = 4

    /// The last four digits of a card or account number, or fewer when it has fewer.
    static func lastFour(of number: String) -> String {
        String(number.filter(\.isNumber).suffix(digitsShown))
    }

    /// The name of a payment method followed by four dots and the last four digits of its number.
    static func maskedMethod(_ method: String, number: String) -> String {
        let digits = lastFour(of: number)
        return digits.isEmpty ? method : "\(method) •••• \(digits)"
    }

    /// A reference in uppercase, without spaces or separators, in groups of four characters.
    static func groupedReference(_ reference: String) -> String {
        let characters = Array(reference.uppercased().filter { $0.isLetter || $0.isNumber })
        return stride(from: 0, to: characters.count, by: groupSize)
            .map { String(characters[$0..<min($0 + groupSize, characters.count)]) }
            .joined(separator: " ")
    }
}

/// Fades a piece in, rising from below unless Reduce Motion is on.
private struct PaymentSuccessScreenEntrance: ViewModifier {
    let isShown: Bool
    let delay: Double
    var distance: CGFloat = 16
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || reduceMotion ? 0 : distance)
            .animation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(duration: 0.6, bounce: 0.2).delay(delay), value: isShown)
    }
}

/// A checkmark or a cross, drawn as lines so it can be trimmed.
private nonisolated struct PaymentSuccessScreenGlyph: Shape {
    let isSuccess: Bool

    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }

        var path = Path()
        if isSuccess {
            path.move(to: point(0.29, 0.52))
            path.addLine(to: point(0.44, 0.66))
            path.addLine(to: point(0.72, 0.37))
        } else {
            let near = 0.34, far = 0.66
            path.move(to: point(near, near))
            path.addLine(to: point(far, far))
            path.move(to: point(far, near))
            path.addLine(to: point(near, far))
        }
        return path
    }
}

/// One half of the receipt card, with half circles cut out of the corners where the halves meet.
private nonisolated struct PaymentSuccessScreenTicketHalf: Shape {
    let isTop: Bool
    let cornerRadius: CGFloat
    let notchRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let outer = isTop ? cornerRadius : 0
        let inner = isTop ? 0 : cornerRadius
        let card = UnevenRoundedRectangle(topLeadingRadius: outer, bottomLeadingRadius: inner, bottomTrailingRadius: inner, topTrailingRadius: outer)
            .path(in: rect)
        let y = isTop ? rect.maxY : rect.minY
        var notches = Path()
        notches.addEllipse(in: CGRect(x: rect.minX - notchRadius, y: y - notchRadius, width: notchRadius * 2, height: notchRadius * 2))
        notches.addEllipse(in: CGRect(x: rect.maxX - notchRadius, y: y - notchRadius, width: notchRadius * 2, height: notchRadius * 2))
        return card.subtracting(notches)
    }
}

/// A horizontal line through the middle of its frame.
private nonisolated struct PaymentSuccessScreenDash: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

// MARK: - Demo

struct PaymentSuccessScreenDemo: View {
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var isFailed = false
    @State private var replays = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let receipt = PaymentSuccessScreenReceipt(
        amount: 42.50,
        currencyCode: "USD",
        recipient: "Juniper Street Bakery",
        date: Date(timeIntervalSinceReferenceDate: 816_100_200),
        method: "Debit card",
        methodNumber: "4000 1234 5678 4821",
        reference: "tx7q4m92kd1a"
    )

    var body: some View {
        PaymentSuccessScreen(
            receipt: receipt,
            outcome: isFailed ? .failure("Your bank declined the payment. No money was taken.") : .success,
            onDone: { replays += 1 },
            onRetry: { isFailed = false }
        )
        .id(replays)
        .safeAreaInset(edge: .top) {
            HStack(spacing: 12) {
                Picker("Result", selection: $isFailed) {
                    Text("Success").tag(false)
                    Text("Failed").tag(true)
                }
                .pickerStyle(.segmented)

                Button("Replay", systemImage: "arrow.counterclockwise") {
                    replays += 1
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .background(Color(.systemGroupedBackground))
        }
        .onChange(of: isFailed) { replays += 1 }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(4.5))
                guard !Task.isCancelled, isAutoPlaying else { return }
                replays += 1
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
    PaymentSuccessScreenDemo()
}
