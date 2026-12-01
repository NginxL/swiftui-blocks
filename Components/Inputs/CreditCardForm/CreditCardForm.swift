// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A payment card form with a live preview of the card above its fields.
///
/// The number is grouped as it is typed, in the grouping of the kind of card its first digits
/// point to, and the name and the expiry appear on the card as they are typed. While the
/// security code is focused the card turns over to show its back; with Reduce Motion it
/// crossfades instead. Each field moves the focus to the next once it is complete, and shows
/// what is wrong under it once it is left. The card is decoration that VoiceOver skips: the
/// fields carry everything. The digits read left to right in a right-to-left layout too.
struct CreditCardForm: View {
    /// What has been typed, formatted as it is shown. Ask it ``CreditCardFormDetails/isValid(now:)``
    /// to know when the payment can go ahead.
    @Binding var details: CreditCardFormDetails

    @State private var leftFields: Set<CreditCardFormField> = []
    @FocusState private var focusedField: CreditCardFormField?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let fieldRadius: CGFloat = 12
    private let fieldSpacing: CGFloat = 14

    var body: some View {
        let showsBack = focusedField == .securityCode

        VStack(spacing: 20) {
            CreditCardFormCard(
                details: details,
                angle: !reduceMotion && showsBack ? 180 : 0,
                fadesToBack: reduceMotion && showsBack
            )
            .animation(reduceMotion ? .easeInOut(duration: 0.3) : .smooth(duration: 0.6), value: showsBack)

            VStack(spacing: fieldSpacing) {
                field("Card number", for: .number) {
                    TextField(text: $details[.number], prompt: Text(verbatim: "0000 0000 0000 0000")) { Text("Card number") }
                        .keyboardType(.numberPad)
                        .textContentType(.creditCardNumber)
                        .modifier(CreditCardFormDigitsLeftToRight())
                }

                field("Name on card", for: .name) {
                    TextField(text: $details[.name], prompt: Text("Full name")) { Text("Name on card") }
                        .textContentType(.creditCardName)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .onSubmit { focusedField = .expiry }
                }

                let row = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: fieldSpacing))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: 12))

                row {
                    field("Expiry", for: .expiry) {
                        TextField(text: $details[.expiry], prompt: Text("MM/YY")) { Text("Expiry") }
                            .keyboardType(.numberPad)
                            .textContentType(.creditCardExpiration)
                            .modifier(CreditCardFormDigitsLeftToRight())
                    }

                    field("Security code", for: .securityCode) {
                        TextField(text: $details[.securityCode], prompt: Text(verbatim: String(repeating: "0", count: details.kind.codeLength))) {
                            Text("Security code")
                        }
                        .keyboardType(.numberPad)
                        .textContentType(.creditCardSecurityCode)
                        .modifier(CreditCardFormDigitsLeftToRight())
                    }
                }
            }
        }
        .onChange(of: focusedField) { old, _ in
            if let old { leftFields.insert(old) }
        }
        .onChange(of: details) { old, new in
            var formatted = old
            for field in CreditCardFormField.allCases where new[field] != old[field] {
                if formatted.enter(new[field], in: field), let next = field.next { focusedField = next }
            }
            if formatted != new { details = formatted }
        }
    }

    private func field(
        _ title: LocalizedStringResource,
        for kind: CreditCardFormField,
        @ViewBuilder input: () -> some View
    ) -> some View {
        let issue = leftFields.contains(kind) && focusedField != kind ? details.issue(in: kind) : nil

        return VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            input()
                .focused($focusedField, equals: kind)
                .accessibilityLabel(Text(title))
                .monospacedDigit()
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: fieldRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: fieldRadius)
                        .strokeBorder(issue == nil ? Color.clear : .red, lineWidth: 1.5)
                }
                .contentShape(.rect(cornerRadius: fieldRadius))
                .onTapGesture { focusedField = kind }

            if let issue {
                Text(issue.title)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: issue)
    }
}

/// What a ``CreditCardForm`` holds: each field as it is shown, formatted.
nonisolated struct CreditCardFormDetails: Equatable, Sendable {
    /// The card number, grouped with spaces, like `4242 4242 4242 4242`.
    var number = ""
    /// The name on the card, as typed.
    var name = ""
    /// The expiry as `MM/YY`.
    var expiry = ""
    /// The security code, only digits.
    var securityCode = ""

    /// The kind of card the first digits of the number point to.
    var kind: CreditCardFormKind { CreditCardFormLogic.kind(of: number) }

    /// The text of a field, as it is stored: setting it does not format it.
    subscript(field: CreditCardFormField) -> String {
        get {
            switch field {
            case .number: number
            case .name: name
            case .expiry: expiry
            case .securityCode: securityCode
            }
        }
        set {
            switch field {
            case .number: number = newValue
            case .name: name = newValue
            case .expiry: expiry = newValue
            case .securityCode: securityCode = newValue
            }
        }
    }

    /// Writes what was typed into a field, formatted, and returns whether that completed it.
    mutating func enter(_ text: String, in field: CreditCardFormField) -> Bool {
        switch field {
        case .number:
            let wasComplete = CreditCardFormLogic.digits(in: number).count >= kind.length
            number = CreditCardFormLogic.formattedNumber(text)
            securityCode = CreditCardFormLogic.formattedCode(securityCode, kind: kind)
            return !wasComplete && CreditCardFormLogic.digits(in: number).count == kind.length
        case .name:
            name = text
            return false
        case .expiry:
            let wasComplete = expiry.count >= CreditCardFormLogic.expiryLength
            expiry = CreditCardFormLogic.formattedExpiry(text)
            return !wasComplete && expiry.count == CreditCardFormLogic.expiryLength
        case .securityCode:
            securityCode = CreditCardFormLogic.formattedCode(text, kind: kind)
            return false
        }
    }

    /// What is wrong with a field, or `nil` when it is ready.
    ///
    /// - Parameter now: The date the expiry is checked against: a card is valid through the
    ///   last day of its month.
    func issue(in field: CreditCardFormField, now: Date = .now) -> CreditCardFormIssue? {
        switch field {
        case .number:
            let digits = CreditCardFormLogic.digits(in: number)
            if digits.count < kind.length { return .incompleteNumber }
            return CreditCardFormLogic.passesLuhn(digits) ? nil : .invalidNumber
        case .name:
            return name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .missingName : nil
        case .expiry:
            return CreditCardFormLogic.expiryIssue(expiry, now: now)
        case .securityCode:
            return securityCode.count < kind.codeLength ? .incompleteCode : nil
        }
    }

    /// Whether every field is ready, checking the expiry against `now`.
    func isValid(now: Date = .now) -> Bool {
        CreditCardFormField.allCases.allSatisfy { issue(in: $0, now: now) == nil }
    }
}

/// A field of a ``CreditCardForm``.
nonisolated enum CreditCardFormField: CaseIterable, Hashable, Sendable {
    case number, name, expiry, securityCode

    /// The field that takes the focus once this one is complete. The name is never complete
    /// by itself: its Return key moves on.
    var next: Self? {
        switch self {
        case .number: .name
        case .expiry: .securityCode
        case .name, .securityCode: nil
        }
    }
}

/// What keeps a field of a ``CreditCardForm`` from being ready.
nonisolated enum CreditCardFormIssue: Equatable, Sendable {
    case incompleteNumber, invalidNumber, missingName, incompleteExpiry, invalidMonth, expired, incompleteCode

    /// The message shown under the field.
    var title: LocalizedStringResource {
        switch self {
        case .incompleteNumber: "Enter the full card number."
        case .invalidNumber: "This card number is not valid."
        case .missingName: "Enter the name on the card."
        case .incompleteExpiry: "Enter the expiry as MM/YY."
        case .invalidMonth: "Enter a month from 01 to 12."
        case .expired: "This card has expired."
        case .incompleteCode: "Enter the full security code."
        }
    }
}

/// The shape of a card number, told by its first digits: how long it is, how it is grouped and
/// how long its security code is. It names no network on purpose.
nonisolated enum CreditCardFormKind: Equatable, Sendable {
    /// No known prefix yet: grouped as sixteen digits.
    case unknown
    case sixteenDigit
    case fifteenDigit
    case fourteenDigit

    /// How the digits are grouped, a `#` for each digit.
    var pattern: String {
        switch self {
        case .unknown, .sixteenDigit: "#### #### #### ####"
        case .fifteenDigit: "#### ###### #####"
        case .fourteenDigit: "#### ###### ####"
        }
    }

    /// The sizes of the groups of digits.
    var groups: [Int] { pattern.split(separator: " ").map(\.count) }

    /// How many digits the number has.
    var length: Int { pattern.filter { $0 == "#" }.count }

    /// How many digits the security code has.
    var codeLength: Int { self == .fifteenDigit ? 4 : 3 }

    /// The generic label shown on the card.
    var title: LocalizedStringResource {
        switch self {
        case .unknown: "Card"
        case .sixteenDigit: "16-digit card"
        case .fifteenDigit: "15-digit card"
        case .fourteenDigit: "14-digit card"
        }
    }
}

/// The rules of a ``CreditCardForm`` that do not need a view.
nonisolated enum CreditCardFormLogic {
    /// The length of a complete expiry, `MM/YY`.
    static let expiryLength = 5

    private static let expiryDigits = 4

    private static let prefixes: [(range: ClosedRange<Int>, kind: CreditCardFormKind)] = [
        (4...4, .sixteenDigit),
        (51...55, .sixteenDigit),
        (2221...2720, .sixteenDigit),
        (6011...6011, .sixteenDigit),
        (65...65, .sixteenDigit),
        (34...34, .fifteenDigit),
        (37...37, .fifteenDigit),
        (36...36, .fourteenDigit),
        (300...305, .fourteenDigit),
    ]

    /// The digits of a text as `0` to `9`, whatever script they were typed in.
    static func digits(in text: String) -> String {
        String(text.compactMap { character in
            guard let value = character.wholeNumberValue, (0...9).contains(value) else { return nil }
            return Character(String(value))
        })
    }

    /// The kind of card the first digits of a number point to.
    static func kind(of number: String) -> CreditCardFormKind {
        let digits = digits(in: number)
        for prefix in prefixes {
            let count = String(prefix.range.lowerBound).count
            if digits.count >= count, let value = Int(digits.prefix(count)), prefix.range.contains(value) { return prefix.kind }
        }
        return .unknown
    }

    /// The number cut to the length of its kind and grouped with spaces. A space is added only
    /// when a digit follows it, so deleting is never stuck on one.
    static func formattedNumber(_ text: String) -> String {
        let kind = kind(of: text)
        var remaining = Substring(digits(in: text).prefix(kind.length))
        var groups: [Substring] = []
        for size in kind.groups where !remaining.isEmpty {
            groups.append(remaining.prefix(size))
            remaining = remaining.dropFirst(size)
        }
        return groups.joined(separator: " ")
    }

    /// The number as the card shows it: every digit still missing is a dot.
    static func maskedNumber(_ text: String) -> String {
        let kind = kind(of: text)
        var remaining = Substring(digits(in: text).prefix(kind.length))
        return kind.groups.map { size in
            let typed = remaining.prefix(size)
            remaining = remaining.dropFirst(typed.count)
            return typed + String(repeating: "•", count: size - typed.count)
        }
        .joined(separator: " ")
    }

    /// The expiry as `MM/YY`. A first digit over 1 can only be a month like `04`, and a pasted
    /// four-digit year keeps its last two digits.
    static func formattedExpiry(_ text: String) -> String {
        var digits = digits(in: text)
        if digits.count == 6 { digits = String(digits.prefix(2) + digits.suffix(2)) }
        if let first = digits.first, first > "1" { digits = "0" + digits }
        digits = String(digits.prefix(expiryDigits))
        guard digits.count > 2 else { return digits }
        return digits.prefix(2) + "/" + digits.dropFirst(2)
    }

    /// The security code cut to the length a kind of card uses.
    static func formattedCode(_ text: String, kind: CreditCardFormKind) -> String {
        String(digits(in: text).prefix(kind.codeLength))
    }

    /// Whether a number passes the Luhn check. An empty number does not.
    static func passesLuhn(_ number: String) -> Bool {
        let values = digits(in: number).compactMap(\.wholeNumberValue)
        guard !values.isEmpty else { return false }
        let sum = values.reversed().enumerated().reduce(0) { sum, item in
            guard !item.offset.isMultiple(of: 2) else { return sum + item.element }
            let doubled = item.element * 2
            return sum + (doubled > 9 ? doubled - 9 : doubled)
        }
        return sum.isMultiple(of: 10)
    }

    /// What is wrong with an expiry, or `nil` when the card is valid in the month of `now`.
    static func expiryIssue(_ expiry: String, now: Date) -> CreditCardFormIssue? {
        let digits = digits(in: expiry)
        guard digits.count == expiryDigits, let month = Int(digits.prefix(2)), let year = Int(digits.suffix(2)) else {
            return .incompleteExpiry
        }
        guard (1...12).contains(month) else { return .invalidMonth }
        let today = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: now)
        let current = (today.year ?? 0, today.month ?? 0)
        return (2000 + year, month) < current ? .expired : nil
    }
}

/// Keeps the digits of a field in left-to-right order, so groups separated by spaces do not
/// swap places, while the field still lines up with the right-to-left text around it.
private struct CreditCardFormDigitsLeftToRight: ViewModifier {
    @Environment(\.layoutDirection) private var layoutDirection

    func body(content: Content) -> some View {
        content
            .multilineTextAlignment(layoutDirection == .rightToLeft ? .trailing : .leading)
            .environment(\.layoutDirection, .leftToRight)
    }
}

/// The card above the form. `Animatable`, so the face it shows changes halfway through the turn.
private struct CreditCardFormCard: View, Animatable {
    let details: CreditCardFormDetails
    var angle: Double
    let fadesToBack: Bool

    private let cornerRadius: CGFloat = 18
    private let aspectRatio: CGFloat = 1.586

    nonisolated var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        let showsBack = angle >= 90 || fadesToBack

        ZStack {
            front
                .opacity(showsBack ? 0 : 1)

            back
                .rotation3DEffect(.degrees(angle >= 90 ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                .opacity(showsBack ? 1 : 0)
        }
        .aspectRatio(aspectRatio, contentMode: .fit)
        .frame(maxWidth: 330)
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
        .foregroundStyle(.white)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private var surface: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(LinearGradient(colors: [Color(red: 0.16, green: 0.2, blue: 0.42), Color(red: 0.42, green: 0.18, blue: 0.5)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(alignment: .topTrailing) {
                Circle()
                    .fill(.white.opacity(0.08))
                    .scaleEffect(1.3)
                    .offset(x: 70, y: -90)
            }
            .clipShape(.rect(cornerRadius: cornerRadius))
            .shadow(color: .black.opacity(0.25), radius: 16, y: 10)
    }

    private var front: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(LinearGradient(colors: [Color(red: 0.95, green: 0.83, blue: 0.55), Color(red: 0.78, green: 0.62, blue: 0.32)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 44, height: 32)

                Spacer()

                Label {
                    Text(details.kind.title)
                } icon: {
                    Image(systemName: "wave.3.right")
                }
                .font(.caption.weight(.semibold))
                .textCase(.uppercase)
                .opacity(0.85)
                .contentTransition(.opacity)
            }

            Spacer(minLength: 8)

            Text(verbatim: CreditCardFormLogic.maskedNumber(details.number))
                .font(.title3.monospaced().weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Spacer(minLength: 8)

            HStack(alignment: .bottom) {
                caption("Card holder", value: details.name.isEmpty ? String(localized: "Your name") : details.name)

                Spacer(minLength: 16)

                caption("Expires", value: details.expiry.isEmpty ? String(localized: "MM/YY") : details.expiry)
                    .fixedSize()
            }
        }
        .padding(20)
        .background { surface }
    }

    private var back: some View {
        VStack(alignment: .leading, spacing: 14) {
            Rectangle()
                .fill(.black.opacity(0.75))
                .frame(height: 40)
                .padding(.top, 24)

            HStack(spacing: 12) {
                Text(verbatim: details.securityCode.isEmpty ? String(repeating: "•", count: details.kind.codeLength) : details.securityCode)
                    .font(.body.monospaced().weight(.semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(.white.opacity(0.9), in: .rect(cornerRadius: 3))

                Text("Code")
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .opacity(0.8)
            }
            .padding(.horizontal, 20)

            Spacer(minLength: 0)
        }
        .background { surface }
    }

    private func caption(_ title: LocalizedStringResource, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .textCase(.uppercase)
                .opacity(0.7)

            Text(verbatim: value)
                .font(.subheadline.weight(.semibold))
                .textCase(.uppercase)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

// MARK: - Demo

struct CreditCardFormDemo: View {
    private let total = 48.9

    @State private var details = CreditCardFormDetails()
    @State private var isPaid = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Checkout")
                        .font(.title2.bold())

                    Spacer()

                    Text(total, format: .currency(code: "USD"))
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }

                CreditCardForm(details: $details)

                Button {
                    isPaid = true
                } label: {
                    Group {
                        if isPaid {
                            Label("Paid", systemImage: "checkmark")
                        } else {
                            Text("Pay \(total, format: .currency(code: "USD"))")
                        }
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(isPaid ? .green : nil)
                .disabled(!details.isValid())
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(uiColor: .systemGroupedBackground))
        .onChange(of: details) { isPaid = false }
    }
}

#Preview {
    CreditCardFormDemo()
}
