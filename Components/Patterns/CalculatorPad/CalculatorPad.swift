// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// One of the four operations of a ``CalculatorPad``.
nonisolated enum CalculatorPadOperation: CaseIterable, Sendable {
    case add, subtract, multiply, divide

    /// The name VoiceOver reads for its key.
    var title: LocalizedStringResource {
        switch self {
        case .add: "Add"
        case .subtract: "Subtract"
        case .multiply: "Multiply"
        case .divide: "Divide"
        }
    }

    var systemImage: String {
        switch self {
        case .add: "plus"
        case .subtract: "minus"
        case .multiply: "multiply"
        case .divide: "divide"
        }
    }

    /// The result of `lhs` and `rhs`, or `nil` when it has none: a division by zero or a result
    /// too large for `Decimal`.
    ///
    /// A result too small for `Decimal` to hold with all its digits is 0, as on a pocket
    /// calculator. A product or a quotient with a long mantissa reaches that from about 1e-90,
    /// short of the 1e-128 a short number like 1e-128 itself can reach.
    func apply(_ lhs: Decimal, _ rhs: Decimal) -> Decimal? {
        let result: Decimal
        let expectedOrder: Int
        switch self {
        case .add: return Self.valid(lhs + rhs)
        case .subtract: return Self.valid(lhs - rhs)
        case .multiply:
            guard !lhs.isZero, !rhs.isZero else { return 0 }
            result = lhs * rhs
            expectedOrder = Self.order(of: lhs) + Self.order(of: rhs)
        case .divide:
            guard !rhs.isZero else { return nil }
            guard !lhs.isZero else { return 0 }
            result = lhs / rhs
            expectedOrder = Self.order(of: lhs) - Self.order(of: rhs)
        }
        // Decimal wraps a product past its smallest exponent round to a huge number instead of failing.
        if !result.isNaN, abs(Self.order(of: result) - expectedOrder) <= 1 {
            return result
        }
        return expectedOrder < 0 ? 0 : nil
    }

    private static func valid(_ result: Decimal) -> Decimal? {
        result.isNaN ? nil : result
    }

    private static func order(of number: Decimal) -> Int {
        number.exponent + "\(number.significand)".count - 1
    }
}

/// A key of a ``CalculatorPad``.
nonisolated enum CalculatorPadKey: Hashable, Sendable {
    case digit(Int)
    case decimal
    case operation(CalculatorPadOperation)
    case equals, clear, sign, percent

    /// The name VoiceOver reads for the key.
    var title: LocalizedStringResource {
        switch self {
        case .digit(let digit): "\(digit)"
        case .decimal: "Decimal Point"
        case .operation(let operation): operation.title
        case .equals: "Equals"
        case .clear: "All Clear"
        case .sign: "Change Sign"
        case .percent: "Percent"
        }
    }
}

/// What a key press did to a ``CalculatorPadEngine``.
nonisolated enum CalculatorPadOutcome: Sendable {
    /// The key changed the entry or the pending operation.
    case accepted
    /// The key was ignored: a digit past the limit, a second separator, or any key but clear after an error.
    case refused
    /// The display now shows a result, or an error.
    case result
}

/// The state of a pocket calculator, without a view.
///
/// Operations chain as they are entered, so `2 + 3 × 4 =` is 20. Equals pressed again repeats the
/// last operation, and right after an operation it uses the display as the second number, so
/// `5 × =` is 25. Percent and sign act on the entry, or on the result shown.
nonisolated struct CalculatorPadEngine: Equatable, Sendable {
    static let maxDigits = 9

    /// The number on the display, kept with all its digits.
    private(set) var number: Decimal = 0
    /// Whether the display shows an error, which only clear removes.
    private(set) var isError = false

    private var entry: String?
    private var isNegative = false
    private var accumulator: Decimal = 0
    private var pending: CalculatorPadOperation?
    private var awaitsOperand = false
    private var lastOperation: CalculatorPadOperation?
    private var lastOperand: Decimal = 0

    /// The operation waiting for its second number, until a digit is typed.
    var highlighted: CalculatorPadOperation? {
        awaitsOperand ? pending : nil
    }

    init() {}

    /// Creates a calculator that shows `number`, ready for a new entry or an operation on it.
    init(number: Decimal) {
        self.number = number
    }

    /// Applies `key` and returns what it did.
    @discardableResult
    mutating func press(_ key: CalculatorPadKey) -> CalculatorPadOutcome {
        guard !isError || key == .clear else { return .refused }
        switch key {
        case .digit(let digit):
            guard (0...9).contains(digit) else { return .refused }
            return type(Character(String(digit)))
        case .decimal:
            return type(".")
        case .operation(let operation):
            return operate(operation)
        case .equals:
            return equals()
        case .clear:
            self = Self()
            return .accepted
        case .sign:
            toggleSign()
            return .accepted
        case .percent:
            show(CalculatorPadOperation.divide.apply(number, 100) ?? 0)
            awaitsOperand = false
            return .result
        }
    }

    /// The display in the separators of `locale`: the entry as it was typed, or a result with nine
    /// significant digits at most, in scientific notation from a billion.
    func display(locale: Locale) -> String {
        guard let entry else { return Self.result(number, locale: locale) }
        let decimals = entry.firstIndex(of: ".").map { entry.distance(from: $0, to: entry.endIndex) - 1 } ?? 0
        var style = Decimal.FormatStyle(locale: locale).precision(.fractionLength(decimals))
        if entry.hasSuffix(".") {
            style = style.decimalSeparator(strategy: .always)
        }
        let text = Self.decimal(entry).formatted(style)
        return isNegative ? "-" + text : text
    }

    private static func result(_ number: Decimal, locale: Locale) -> String {
        let magnitude = abs(number)
        let style = Decimal.FormatStyle(locale: locale).precision(.significantDigits(1...maxDigits))
        let isTiny = !magnitude.isZero && magnitude < Decimal(sign: .plus, exponent: -8, significand: 1)
        guard magnitude >= Decimal(sign: .plus, exponent: maxDigits, significand: 1) || isTiny else {
            return number.formatted(style)
        }
        return number.formatted(style.notation(.scientific))
    }

    private static func decimal(_ text: String) -> Decimal {
        Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) ?? 0
    }

    private mutating func type(_ character: Character) -> CalculatorPadOutcome {
        if entry == nil {
            isNegative = false
        }
        var text = entry ?? ""
        guard text.filter(\.isNumber).count < Self.maxDigits else { return .refused }
        if character == "." {
            guard !text.contains(".") else { return .refused }
            text = (text.isEmpty ? "0" : text) + "."
        } else {
            text = text == "0" ? String(character) : text + String(character)
        }
        entry = text
        awaitsOperand = false
        number = Self.decimal(text) * (isNegative ? -1 : 1)
        return .accepted
    }

    private mutating func operate(_ operation: CalculatorPadOperation) -> CalculatorPadOutcome {
        var outcome = CalculatorPadOutcome.accepted
        if let pending, !awaitsOperand {
            guard let result = pending.apply(accumulator, number) else { return fail() }
            accumulator = result
            show(result)
            outcome = .result
        } else if pending == nil {
            accumulator = number
            entry = nil
        }
        pending = operation
        awaitsOperand = true
        return outcome
    }

    private mutating func equals() -> CalculatorPadOutcome {
        let operation: CalculatorPadOperation
        let lhs: Decimal
        if let pending {
            operation = pending
            lhs = accumulator
            lastOperand = number
        } else if let lastOperation {
            operation = lastOperation
            lhs = number
        } else {
            show(number)
            return .accepted
        }
        guard let result = operation.apply(lhs, lastOperand) else { return fail() }
        lastOperation = operation
        pending = nil
        awaitsOperand = false
        show(result)
        return .result
    }

    private mutating func toggleSign() {
        if entry == nil, awaitsOperand || number.isZero {
            entry = "0"
            isNegative = true
            awaitsOperand = false
            number = 0
        } else if let entry {
            isNegative.toggle()
            number = Self.decimal(entry) * (isNegative ? -1 : 1)
        } else {
            number = -number
        }
    }

    private mutating func show(_ result: Decimal) {
        entry = nil
        isNegative = false
        number = result
    }

    private mutating func fail() -> CalculatorPadOutcome {
        isError = true
        return .result
    }
}

/// A working four-function calculator: a display over a grid of round keys.
///
/// It behaves like a pocket calculator, described in ``CalculatorPadEngine``, and calculates with
/// `Decimal`, so 0.1 + 0.2 is 0.3. An entry holds nine digits at most, and the display groups them
/// with the separators of the locale and shrinks a long number to fit. Dividing by zero shows Error
/// until All Clear is pressed. The pending operation stays highlighted until the next digit, and
/// each key springs when pressed, or dims with Reduce Motion. VoiceOver reads the keys by name and
/// the display after each result. The calculator stays left to right in right-to-left languages,
/// like a phone's. The keys are round, so the height of the pad follows its width.
struct CalculatorPad: View {
    /// The number on the display, written after every key. Setting it from outside shows that
    /// number and forgets the calculation in progress.
    ///
    /// While the display shows Error, it keeps the last number typed or shown, such as the 0 of a
    /// division by zero, until All Clear sets it to 0.
    @Binding var value: Decimal
    /// The color of the operation and equals keys, whose symbols take white or black from it.
    var tint: Color = .orange

    @State private var engine = CalculatorPadEngine()
    @State private var presses = 0
    @State private var refusals = 0
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var displaySize = 80.0

    private let spacing: CGFloat = 12
    private let rows: [[CalculatorPadKey]] = [
        [.clear, .sign, .percent, .operation(.divide)],
        [.digit(7), .digit(8), .digit(9), .operation(.multiply)],
        [.digit(4), .digit(5), .digit(6), .operation(.subtract)],
        [.digit(1), .digit(2), .digit(3), .operation(.add)],
        [.digit(0), .decimal, .equals],
    ]

    var body: some View {
        VStack(spacing: spacing) {
            display

            Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
                ForEach(rows, id: \.self) { row in
                    GridRow {
                        ForEach(row, id: \.self) { key in
                            button(for: key)
                        }
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        // A calculator keeps 7, 8, 9 and its display in the same places in every language.
        .environment(\.layoutDirection, .leftToRight)
        .sensoryFeedback(.selection, trigger: presses)
        .sensoryFeedback(.error, trigger: refusals)
        .onAppear(perform: sync)
        .onChange(of: value, sync)
    }

    private var display: some View {
        Group {
            if engine.isError {
                Text("Error")
            } else {
                Text(verbatim: engine.display(locale: locale))
            }
        }
        .font(.system(size: min(displaySize, 120), weight: .light, design: .rounded))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.3)
        .contentTransition(reduceMotion ? .identity : .numericText())
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: engine)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.horizontal, spacing)
        .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder
    private func button(for key: CalculatorPadKey) -> some View {
        let isHighlighted = engine.highlighted.map { key == .operation($0) } ?? false
        let button = Button {
            press(key)
        } label: {
            face(of: key)
        }
        .buttonStyle(CalculatorPadKeyStyle(role: role(of: key), tint: tint, isHighlighted: isHighlighted))
        .accessibilityLabel(Text(key.title))
        .accessibilityAddTraits(isHighlighted ? .isSelected : [])

        if key == .digit(0) {
            button.gridCellColumns(2)
        } else {
            button.aspectRatio(1, contentMode: .fit)
        }
    }

    @ViewBuilder
    private func face(of key: CalculatorPadKey) -> some View {
        switch key {
        case .digit(0):
            HStack(spacing: 0) {
                Text(verbatim: "0")
                    .frame(maxWidth: .infinity)
                Color.clear
                    .frame(maxWidth: .infinity)
            }
        case .digit(let digit):
            Text(verbatim: String(digit))
        case .decimal:
            Text(verbatim: locale.decimalSeparator ?? ".")
        case .operation(let operation):
            Image(systemName: operation.systemImage)
        case .equals:
            Image(systemName: "equal")
        case .clear:
            Text("AC")
        case .sign:
            Image(systemName: "plus.forwardslash.minus")
        case .percent:
            Image(systemName: "percent")
        }
    }

    private func role(of key: CalculatorPadKey) -> CalculatorPadKeyStyle.Role {
        switch key {
        case .digit, .decimal: .digit
        case .clear, .sign, .percent: .function
        case .operation, .equals: .operation
        }
    }

    private func press(_ key: CalculatorPadKey) {
        switch engine.press(key) {
        case .refused:
            refusals += 1
            return
        case .result:
            let shown = engine.isError ? String(localized: "Error") : engine.display(locale: locale)
            AccessibilityNotification.Announcement(shown).post()
        case .accepted:
            break
        }
        presses += 1
        value = engine.number
    }

    private func sync() {
        guard value != engine.number else { return }
        engine = CalculatorPadEngine(number: value)
    }
}

private struct CalculatorPadKeyStyle: ButtonStyle {
    enum Role {
        case digit, function, operation
    }

    let role: Role
    let tint: Color
    let isHighlighted: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let isPressed = configuration.isPressed

        configuration.label
            .font(.system(.title, design: .rounded, weight: .medium))
            .minimumScaleFactor(0.5)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(background, in: .capsule)
            .overlay {
                if isHighlighted {
                    Capsule().strokeBorder(tint, lineWidth: 2)
                }
            }
            .overlay {
                if isPressed {
                    Capsule().fill(.primary.opacity(0.15))
                }
            }
            .contentShape(.capsule)
            .scaleEffect(isPressed && !reduceMotion ? 0.9 : 1)
            .opacity(isPressed && reduceMotion ? 0.6 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.55), value: isPressed)
            .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: isHighlighted)
    }

    private var foreground: AnyShapeStyle {
        switch role {
        case .digit, .function: AnyShapeStyle(.primary)
        case .operation where isHighlighted: AnyShapeStyle(tint)
        case .operation: AnyShapeStyle(CalculatorPadContrastingForeground(background: tint))
        }
    }

    private var background: AnyShapeStyle {
        switch role {
        case .digit: AnyShapeStyle(Color(.systemGray5))
        case .function: AnyShapeStyle(Color(.systemGray3))
        case .operation where isHighlighted: AnyShapeStyle(CalculatorPadContrastingForeground(background: tint))
        case .operation: AnyShapeStyle(tint)
        }
    }
}

/// White or black, whichever reads better over `background`.
nonisolated struct CalculatorPadContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct CalculatorPadDemo: View {
    private let people: Decimal = 4

    @State private var total: Decimal = 84
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Label("Split the bill", systemImage: "person.3.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text((CalculatorPadOperation.divide.apply(total, people) ?? 0).formatted(.currency(code: "USD")))
                    .font(.title.weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .animation(reduceMotion ? nil : .snappy, value: total)
                Text("each, for 4 people")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .background(.fill.quaternary, in: .rect(cornerRadius: 20))
            .accessibilityElement(children: .combine)

            Spacer(minLength: 0)

            CalculatorPad(value: $total)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

#Preview {
    CalculatorPadDemo()
}
