// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A key of an ``AmountEntryKeypad``.
nonisolated enum AmountEntryKeypadKey: Hashable, Sendable {
    /// A digit from 0 to 9.
    case digit(Int)
    /// The decimal separator, drawn as the one of the locale.
    case separator
    /// Removes the last character, or everything when held.
    case delete
}

/// The rules of an ``AmountEntryKeypad`` that do not need a view.
///
/// The amount being typed is kept as text with ASCII digits and `.` as the separator, whatever the
/// locale, so that `12.` and `12.50` stay as they were typed.
nonisolated enum AmountEntryKeypadLogic {
    static let maxFractionDigits = 2
    static let rows: [[AmountEntryKeypadKey]] = [
        [.digit(1), .digit(2), .digit(3)],
        [.digit(4), .digit(5), .digit(6)],
        [.digit(7), .digit(8), .digit(9)],
        [.separator, .digit(0), .delete],
    ]

    /// The decimals an amount in the currency `currencyCode` takes: its minor units, like 2 for
    /// `"USD"` and 0 for `"JPY"`, and never more than two.
    static func fractionDigits(currencyCode: String) -> Int {
        let probe = Decimal(1).formatted(
            .currency(code: currencyCode).presentation(.isoCode).locale(Locale(identifier: "en_US_POSIX"))
        )
        guard let separator = probe.lastIndex(of: ".") else { return 0 }
        return min(maxFractionDigits, probe[probe.index(after: separator)...].filter(\.isNumber).count)
    }

    /// The text after pressing `key`, or `nil` when the key is refused: a second separator, a
    /// decimal past `fractionDigits`, or an amount past `limit`.
    static func text(_ text: String, pressing key: AmountEntryKeypadKey, limit: Decimal, fractionDigits: Int) -> String? {
        let edited: String
        switch key {
        case .digit(let digit):
            guard (0...9).contains(digit) else { return nil }
            if let separator = text.firstIndex(of: ".") {
                guard text[separator...].count <= fractionDigits else { return nil }
                edited = text + String(digit)
            } else {
                edited = text == "0" ? String(digit) : text + String(digit)
            }
        case .separator:
            guard fractionDigits > 0, !text.contains(".") else { return nil }
            edited = (text.isEmpty ? "0" : text) + "."
        case .delete:
            let shorter = String(text.dropLast())
            return shorter == "0" ? "" : shorter
        }
        return amount(of: edited) > limit ? nil : edited
    }

    /// The text for the amount plus `preset`, or `nil` when the sum passes `limit`.
    static func text(_ text: String, adding preset: Decimal, limit: Decimal, fractionDigits: Int) -> String? {
        let sum = amount(of: text) + preset
        return sum > limit ? nil : self.text(for: sum, fractionDigits: fractionDigits)
    }

    /// The text for an amount rounded to `fractionDigits`: no decimals when it is whole, all of
    /// them otherwise, and empty for zero or less.
    static func text(for amount: Decimal, fractionDigits: Int) -> String {
        guard amount > 0 else { return "" }
        let style = Decimal.FormatStyle(locale: Locale(identifier: "en_US_POSIX"))
            .grouping(.never)
            .precision(.fractionLength(0...fractionDigits))
        let text = amount.formatted(style)
        guard let separator = text.firstIndex(of: ".") else { return text }
        let typed = text.distance(from: separator, to: text.endIndex) - 1
        return text + String(repeating: "0", count: fractionDigits - typed)
    }

    /// The amount the text stands for, 0 when it is empty.
    static func amount(of text: String) -> Decimal {
        Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) ?? 0
    }

    /// The text as it is shown: in the currency and the separators of `locale`, keeping the
    /// decimals typed so far and a separator typed last.
    static func display(_ text: String, currencyCode: String, locale: Locale) -> String {
        let decimals = text.firstIndex(of: ".").map { text.distance(from: $0, to: text.endIndex) - 1 } ?? 0
        var style = Decimal.FormatStyle.Currency(code: currencyCode, locale: locale)
            .precision(.fractionLength(decimals))
        if text.hasSuffix(".") {
            style = style.decimalSeparator(strategy: .always)
        }
        return amount(of: text).formatted(style)
    }

    /// The share of the full font size for a display `length` characters long: 1 up to five, like `$100`, then
    /// smaller as it grows, and never under a half.
    static func fontScale(forLength length: Int) -> CGFloat {
        min(1, max(0.5, 5 / CGFloat(max(length, 1))))
    }

    /// How far to the side the display is while it shakes, for a `progress` from 0 to 1.
    static func shake(at progress: Double) -> Double {
        guard progress > 0, progress < 1 else { return 0 }
        return sin(progress * 8 * .pi) * 14 * (1 - progress)
    }

    /// How red the display is while it flashes instead of shaking, from 0 to 1.
    static func flash(at progress: Double) -> Double {
        guard progress > 0, progress < 1 else { return 0 }
        return sin(progress * .pi)
    }
}

/// A large amount with its currency and a keypad of twelve keys, for entering money.
///
/// The amount allows the decimals of its currency, two at most and none for one like the yen,
/// whose keypad then has no separator key. It drops a leading zero and shrinks its font as it gets
/// longer. A key that would pass ``limit`` is refused: the amount shakes, or with Reduce Motion
/// flashes red, with a haptic. Holding delete clears the amount, which VoiceOver offers as the
/// Clear action, and VoiceOver reads the amount as currency after each key. The keys keep 1, 2, 3
/// from left to right in right-to-left layouts, like a phone's.
struct AmountEntryKeypad: View {
    /// The amount entered. Setting it from outside, for example to 0 after sending, updates the display.
    @Binding var amount: Decimal
    /// The largest amount the keypad accepts, in the currency's units.
    var limit: Decimal = 10_000
    /// The ISO 4217 code of the currency, like `"EUR"`. When `nil`, the currency of the locale, or US dollars.
    var currencyCode: String? = nil
    /// The amounts of the chips above the keys, each added to the amount when tapped. Empty hides them.
    var presets: [Decimal] = [10, 20, 50]

    @State private var text = ""
    @State private var refusals = 0
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var displaySize = 72.0
    @ScaledMetric(relativeTo: .title) private var keyHeight = 64.0

    private let refusalSeconds = 0.45

    private var code: String {
        currencyCode ?? locale.currency?.identifier ?? "USD"
    }

    private var fractionDigits: Int {
        AmountEntryKeypadLogic.fractionDigits(currencyCode: code)
    }

    var body: some View {
        VStack(spacing: 20) {
            display

            if !presets.isEmpty {
                chips
            }

            keys
        }
        .sensoryFeedback(.selection, trigger: text)
        .sensoryFeedback(.error, trigger: refusals)
        .onAppear(perform: syncText)
        .onChange(of: amount, syncText)
    }

    private func syncText() {
        guard AmountEntryKeypadLogic.amount(of: text) != amount else { return }
        text = AmountEntryKeypadLogic.text(for: amount, fractionDigits: fractionDigits)
    }

    private var display: some View {
        let shown = AmountEntryKeypadLogic.display(text, currencyCode: code, locale: locale)
        let size = min(displaySize, keyHeight * 1.5)
        let shakes = !reduceMotion
        let color: Color = text.isEmpty ? .secondary : .primary

        return Text(verbatim: shown)
            .font(.system(size: size * AmountEntryKeypadLogic.fontScale(forLength: shown.count), weight: .semibold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .contentTransition(.numericText())
            .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: shown)
            .keyframeAnimator(initialValue: 0.0, trigger: refusals) { content, progress in
                content
                    .foregroundStyle(shakes ? color : color.mix(with: .red, by: AmountEntryKeypadLogic.flash(at: progress)))
                    .offset(x: shakes ? AmountEntryKeypadLogic.shake(at: progress) : 0)
            } keyframes: { _ in
                LinearKeyframe(1, duration: refusalSeconds)
            }
            .frame(maxWidth: .infinity, minHeight: size * 1.2)
            .accessibilityElement()
            .accessibilityLabel("Amount")
            .accessibilityValue(Text(amount, format: .currency(code: code).locale(locale)))
    }

    private var chips: some View {
        HStack(spacing: 10) {
            ForEach(presets, id: \.self) { preset in
                let label = preset.formatted(.currency(code: code).precision(.fractionLength(0...fractionDigits)).locale(locale))
                Button {
                    add(preset)
                } label: {
                    Text("+\(label)")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .accessibilityLabel("Add \(label)")
            }
        }
    }

    private var keys: some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 8) {
            ForEach(AmountEntryKeypadLogic.rows, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { key in
                        button(for: key)
                    }
                }
            }
        }
        // A keypad keeps 1, 2, 3 from left to right in every language, like a phone's.
        .environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder
    private func button(for key: AmountEntryKeypadKey) -> some View {
        let button = Button {
            press(key)
        } label: {
            face(of: key)
                .font(.system(.title, design: .rounded, weight: .medium))
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, minHeight: 44, maxHeight: keyHeight)
                .contentShape(.rect)
        }
        .buttonStyle(AmountEntryKeypadKeyStyle())

        switch key {
        case .digit:
            button
        case .separator where fractionDigits == 0:
            button
                .hidden()
                .disabled(true)
                .accessibilityHidden(true)
        case .separator:
            button.accessibilityLabel("Decimal separator")
        case .delete:
            button
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in clear() })
                .accessibilityLabel("Delete")
                .accessibilityHint("Hold to clear the amount.")
                .accessibilityAction(named: "Clear", clear)
        }
    }

    @ViewBuilder
    private func face(of key: AmountEntryKeypadKey) -> some View {
        switch key {
        case .digit(let digit):
            Text(verbatim: String(digit))
        case .separator:
            Text(verbatim: locale.decimalSeparator ?? ".")
        case .delete:
            Image(systemName: "delete.backward")
                .font(.title2)
        }
    }

    private func press(_ key: AmountEntryKeypadKey) {
        guard let edited = AmountEntryKeypadLogic.text(text, pressing: key, limit: limit, fractionDigits: fractionDigits) else {
            let isOverLimit = AmountEntryKeypadLogic.text(
                text, pressing: key, limit: .greatestFiniteMagnitude, fractionDigits: fractionDigits
            ) != nil
            refuse(isOverLimit)
            return
        }
        update(edited)
    }

    private func add(_ preset: Decimal) {
        guard let edited = AmountEntryKeypadLogic.text(text, adding: preset, limit: limit, fractionDigits: fractionDigits) else {
            refuse(true)
            return
        }
        update(edited)
    }

    private func clear() {
        update("")
    }

    private func update(_ edited: String) {
        text = edited
        amount = AmountEntryKeypadLogic.amount(of: edited)
        announce(amount.formatted(.currency(code: code).locale(locale)))
    }

    private func refuse(_ isOverLimit: Bool) {
        refusals += 1
        guard isOverLimit else { return }
        let most = limit.formatted(.currency(code: code).locale(locale))
        announce(String(localized: "The most is \(most)"))
    }

    private func announce(_ message: String) {
        AccessibilityNotification.Announcement(message).post()
    }
}

private struct AmountEntryKeypadKeyStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? AnyShapeStyle(.fill.secondary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 18))
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.86 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Demo

struct AmountEntryKeypadDemo: View {
    private let dailyLimit: Decimal = 2_500

    @State private var amount: Decimal = 0
    @State private var sent: Decimal?

    var body: some View {
        VStack(spacing: 20) {
            recipient

            Spacer(minLength: 0)

            AmountEntryKeypad(amount: $amount, limit: dailyLimit, currencyCode: "USD", presets: [10, 25, 100])

            Group {
                if let sent {
                    Label("Sent \(sent.formatted(.currency(code: "USD"))) to Maya", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Text("Up to \(dailyLimit.formatted(.currency(code: "USD").precision(.fractionLength(0)))) a day")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.footnote.weight(.medium))

            Button {
                send()
            } label: {
                Text("Send")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(amount <= 0)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }

    private var recipient: some View {
        HStack(spacing: 10) {
            Text(verbatim: "MR")
                .font(.subheadline.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(4)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing), in: .circle)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text("To Maya Ruiz")
                    .font(.subheadline.weight(.semibold))
                Text(verbatim: "@maya.ruiz")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 16)
        .padding(.vertical, 6)
        .background(.fill.tertiary, in: .capsule)
        .accessibilityElement(children: .combine)
    }

    private func send() {
        sent = amount
        amount = 0
        Task {
            try? await Task.sleep(for: .seconds(2))
            sent = nil
        }
    }
}

#Preview {
    AmountEntryKeypadDemo()
}
