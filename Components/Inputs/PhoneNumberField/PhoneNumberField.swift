// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A phone number field with a country button that shows the flag and the dial code.
///
/// The button opens a list of ``countries`` to search by name or by code. The number is
/// formatted as it is typed with the pattern of the chosen country, keeps only digits, drops the
/// leading `0` people dial at home, and stops at the longest number of that country. Changing the
/// country keeps the digits and formats them again. Pasting or autofilling a number that starts
/// with a plus, like `+34 612 34 56 78`, selects its country; a code that is not among
/// ``countries`` is read as digits of the current country. The cursor keeps its place among the
/// digits when the field rewrites its text, so a digit can be fixed in the middle: deleting a
/// separator deletes the digit before it, and a full number takes no more digits until one is
/// deleted. The whole box focuses the field when tapped. In a right-to-left layout the code and the digits
/// stay left to right, while the list of countries follows the layout. With Reduce Motion the
/// checkmark of a valid number fades in instead of growing.
struct PhoneNumberField: View {
    /// The number in international form, a plus, the dial code and the digits, like
    /// `+34612345678`, or empty when no digit is typed. The field writes it, and setting it from
    /// outside fills the field.
    @Binding var number: String
    /// Whether ``number`` has a length the chosen country allows. The field writes it. It checks
    /// the length only, not that the number exists.
    @Binding var isValid: Bool
    /// The region code of the country selected at first, like `ES`. Defaults to the region of the
    /// device, or the first of ``countries`` when it is not among them.
    var region: String = Locale.current.region?.identifier ?? "US"
    /// The countries to choose from. Must not be empty.
    var countries: [PhoneNumberFieldCountry] = PhoneNumberFieldCountry.all
    /// The name VoiceOver reads for the field.
    var title: LocalizedStringResource = "Phone number"

    @State private var selectedID: String?
    @State private var text = ""
    @State private var selection: TextSelection?
    @State private var isPicking = false
    @FocusState private var isFocused: Bool
    @ScaledMetric(relativeTo: .body) private var separatorHeight: CGFloat = 24
    @Environment(\.locale) private var locale
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let cornerRadius: CGFloat = 14

    // A field of digits alone takes the direction of the layout, so a mark keeps it left to right.
    private var directionMark: String {
        layoutDirection == .rightToLeft ? "\u{200E}" : ""
    }

    private var country: PhoneNumberFieldCountry {
        let id = selectedID ?? region
        return countries.first { $0.id == id } ?? countries.first ?? PhoneNumberFieldCountry.all[0]
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 12))

        layout {
            countryButton

            if !dynamicTypeSize.isAccessibilitySize {
                Rectangle()
                    .fill(.separator)
                    .frame(width: 1, height: separatorHeight)
                    .accessibilityHidden(true)
            }

            HStack(spacing: 8) {
                TextField(text: $text, selection: $selection, prompt: Text(verbatim: directionMark + PhoneNumberFieldLogic.placeholder(for: country))) {
                    Text(title)
                }
                .keyboardType(.numberPad)
                .textContentType(.telephoneNumber)
                .monospacedDigit()
                .focused($isFocused)
                .accessibilityLabel(Text(title))

                if isValid {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(.fill.tertiary)
                .onTapGesture { isFocused = true }
                .accessibilityHidden(true)
        }
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(isFocused ? Color.accentColor : .clear, lineWidth: 1.5)
        }
        .environment(\.layoutDirection, .leftToRight)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .snappy(duration: 0.25), value: isValid)
        .sheet(isPresented: $isPicking, onDismiss: { isFocused = true }) {
            PhoneNumberFieldCountryList(countries: countries, selected: country) { selectedID = $0.id }
        }
        .onChange(of: text) { previous, _ in update(previous: previous, cursor: cursor) }
        .onChange(of: selectedID) { update(previous: text, cursor: nil) }
        .onChange(of: number, initial: true) { _, newValue in
            let current = PhoneNumberFieldLogic.international(PhoneNumberFieldLogic.digits(of: text, for: country), for: country)
            if newValue != current { text = newValue }
        }
    }

    private var countryButton: some View {
        Button {
            isPicking = true
        } label: {
            HStack(spacing: 6) {
                Text(country.flag)
                    .font(.title3)

                Text(verbatim: "+\(country.dialCode)")
                    .monospacedDigit()

                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(13)
            .contentShape(.rect)
            .padding(-13)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Country"))
        .accessibilityValue(Text(verbatim: "\(country.name(in: locale)), +\(country.dialCode)"))
        .accessibilityHint(Text("Chooses the country of the number"))
    }

    private var cursor: String.Index? {
        guard case .selection(let range) = selection?.indices else { return nil }
        return range.upperBound
    }

    private func update(previous: String, cursor: String.Index?) {
        let edit = PhoneNumberFieldLogic.change(text, cursor: cursor, previous: previous, country: country, countries: countries)
        if edit.country != country { selectedID = edit.country.id }

        let grouped = PhoneNumberFieldLogic.format(edit.digits, for: edit.country)
        let formatted = grouped.isEmpty ? grouped : directionMark + grouped
        if text != formatted {
            text = formatted
            let insertion = edit.cursor.map { PhoneNumberFieldLogic.cursor(after: $0, in: formatted) } ?? formatted.endIndex
            selection = TextSelection(insertionPoint: insertion)
        }
        let international = PhoneNumberFieldLogic.international(edit.digits, for: edit.country)
        if number != international { number = international }
        let valid = PhoneNumberFieldLogic.isValid(edit.digits, for: edit.country)
        if isValid != valid { isValid = valid }
    }
}

private struct PhoneNumberFieldCountryList: View {
    let countries: [PhoneNumberFieldCountry]
    let selected: PhoneNumberFieldCountry
    let choose: (PhoneNumberFieldCountry) -> Void

    @State private var query = ""
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let matches = PhoneNumberFieldLogic.search(query, in: countries, locale: locale)
        let nameAndCode = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 0))

        NavigationStack {
            List(matches) { country in
                Button {
                    choose(country)
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        Text(country.flag)
                            .accessibilityHidden(true)

                        nameAndCode {
                            Text(country.name(in: locale))
                                .foregroundStyle(Color.primary)

                            if !dynamicTypeSize.isAccessibilitySize {
                                Spacer(minLength: 8)
                            }

                            Text(verbatim: "\u{200E}+\(country.dialCode)")
                                .monospacedDigit()
                                .foregroundStyle(Color.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        if country == selected {
                            Image(systemName: "checkmark")
                                .fontWeight(.semibold)
                                .foregroundStyle(.tint)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .accessibilityAddTraits(country == selected ? .isSelected : [])
            }
            .overlay {
                if matches.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .navigationTitle(Text("Country"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Name or code"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

/// A country a ``PhoneNumberField`` can format numbers for.
nonisolated struct PhoneNumberFieldCountry: Identifiable, Hashable, Sendable {
    /// The region code, like `ES`, which also gives the flag and the name.
    let id: String
    /// The dial code without the plus, like `34`.
    let dialCode: String
    /// How the digits are grouped: each `#` takes a digit and anything else is written as is.
    let pattern: String
    /// How many digits a whole number has, without the dial code.
    let lengths: ClosedRange<Int>
    /// Whether a leading `0`, the one dialled at home, is left out of the number.
    let dropsLeadingZero: Bool

    /// Creates a country.
    ///
    /// - Parameters:
    ///   - id: The region code, like `ES`.
    ///   - dialCode: The dial code without the plus, like `34`.
    ///   - pattern: How the digits are grouped, with a `#` for each digit, like `### ## ## ##`.
    ///     Its digits are the longest number. `nil` groups them by threes, up to the 15 digits an
    ///     international number may have with its code.
    ///   - shortest: The fewest digits of a whole number. `nil` takes the length of `pattern`, or
    ///     6 without one.
    ///   - dropsLeadingZero: Whether a leading `0` is left out, as it is in most countries.
    init(_ id: String, dialCode: String, pattern: String? = nil, shortest: Int? = nil, dropsLeadingZero: Bool = true) {
        let longest = pattern.map { $0.filter { $0 == "#" }.count } ?? 15 - dialCode.count
        self.id = id
        self.dialCode = dialCode
        self.pattern = pattern ?? stride(from: 0, to: longest, by: 3)
            .map { String(repeating: "#", count: min(3, longest - $0)) }
            .joined(separator: " ")
        self.lengths = (shortest ?? (pattern == nil ? 6 : longest))...longest
        self.dropsLeadingZero = dropsLeadingZero
    }

    /// The flag emoji, made from the region code.
    var flag: String {
        String(String.UnicodeScalarView(id.unicodeScalars.compactMap { Unicode.Scalar(0x1F1A5 + $0.value) }))
    }

    /// The name of the country in a locale, like `Spain` in English.
    func name(in locale: Locale) -> String {
        locale.localizedString(forRegionCode: id) ?? id
    }

    /// The built-in countries: sixteen with the pattern of their mobile numbers, the rest grouped
    /// by threes.
    static let all: [PhoneNumberFieldCountry] = [
        PhoneNumberFieldCountry("US", dialCode: "1", pattern: "(###) ###-####"),
        PhoneNumberFieldCountry("CA", dialCode: "1", pattern: "(###) ###-####"),
        PhoneNumberFieldCountry("GB", dialCode: "44", pattern: "#### ######"),
        PhoneNumberFieldCountry("ES", dialCode: "34", pattern: "### ## ## ##"),
        PhoneNumberFieldCountry("FR", dialCode: "33", pattern: "# ## ## ## ##"),
        PhoneNumberFieldCountry("DE", dialCode: "49", pattern: "#### #######", shortest: 10),
        PhoneNumberFieldCountry("IT", dialCode: "39", pattern: "### ### ####", shortest: 9, dropsLeadingZero: false),
        PhoneNumberFieldCountry("PT", dialCode: "351", pattern: "### ### ###"),
        PhoneNumberFieldCountry("NL", dialCode: "31", pattern: "# ########"),
        PhoneNumberFieldCountry("CH", dialCode: "41", pattern: "## ### ## ##"),
        PhoneNumberFieldCountry("MX", dialCode: "52", pattern: "## #### ####"),
        PhoneNumberFieldCountry("BR", dialCode: "55", pattern: "## #####-####", shortest: 10),
        PhoneNumberFieldCountry("IN", dialCode: "91", pattern: "##### #####"),
        PhoneNumberFieldCountry("JP", dialCode: "81", pattern: "##-####-####"),
        PhoneNumberFieldCountry("CN", dialCode: "86", pattern: "### #### ####"),
        PhoneNumberFieldCountry("AU", dialCode: "61", pattern: "### ### ###"),
        PhoneNumberFieldCountry("AE", dialCode: "971"),
        PhoneNumberFieldCountry("AR", dialCode: "54"),
        PhoneNumberFieldCountry("BE", dialCode: "32"),
        PhoneNumberFieldCountry("CL", dialCode: "56"),
        PhoneNumberFieldCountry("CO", dialCode: "57"),
        PhoneNumberFieldCountry("EG", dialCode: "20"),
        PhoneNumberFieldCountry("IE", dialCode: "353"),
        PhoneNumberFieldCountry("KR", dialCode: "82"),
        PhoneNumberFieldCountry("NG", dialCode: "234"),
        PhoneNumberFieldCountry("NO", dialCode: "47"),
        PhoneNumberFieldCountry("PE", dialCode: "51"),
        PhoneNumberFieldCountry("PL", dialCode: "48"),
        PhoneNumberFieldCountry("SE", dialCode: "46"),
        PhoneNumberFieldCountry("SG", dialCode: "65"),
        PhoneNumberFieldCountry("TR", dialCode: "90"),
        PhoneNumberFieldCountry("ZA", dialCode: "27"),
    ]
}

/// The rules of a ``PhoneNumberField`` that do not need a view.
nonisolated enum PhoneNumberFieldLogic {
    /// The digits of a text as ASCII, from any script, without the leading `0` a country leaves
    /// out and no longer than its longest number.
    static func digits(of text: some StringProtocol, for country: PhoneNumberFieldCountry) -> String {
        var digits = asciiDigits(of: text)[...]
        if country.dropsLeadingZero { digits = digits.drop { $0 == "0" } }
        return String(digits.prefix(country.lengths.upperBound))
    }

    /// The digits and the country after the text of the field changes. A text with a plus, as
    /// pasted, selects the country of the code after it, keeping the current one when it shares
    /// that code. A plus without a known code is dropped.
    static func edit(_ text: String, country: PhoneNumberFieldCountry, countries: [PhoneNumberFieldCountry]) -> (country: PhoneNumberFieldCountry, digits: String) {
        if let plus = text.firstIndex(of: "+") {
            let international = asciiDigits(of: text[plus...])
            for length in stride(from: 3, through: 1, by: -1) where international.count >= length {
                let code = String(international.prefix(length))
                let matches = countries.filter { $0.dialCode == code }
                guard let first = matches.first else { continue }
                let match = matches.contains(country) ? country : first
                return (match, digits(of: international.dropFirst(length), for: match))
            }
        }
        return (country, digits(of: text, for: country))
    }

    /// The digits and the country after someone edits the text at a cursor, and how many digits
    /// come before the cursor, or `nil` to put it at the end.
    ///
    /// A text with a plus, or without a cursor, is read as ``edit(_:country:countries:)`` reads
    /// it. Otherwise deleting only a separator also deletes the digit before it, and digits typed
    /// into a number that is already as long as the country allows are refused.
    static func change(_ text: String, cursor: String.Index?, previous: String, country: PhoneNumberFieldCountry, countries: [PhoneNumberFieldCountry]) -> (country: PhoneNumberFieldCountry, digits: String, cursor: Int?) {
        guard let cursor, !text.contains("+") else {
            let edit = edit(text, country: country, countries: countries)
            return (edit.country, edit.digits, nil)
        }
        let split = min(cursor, text.endIndex)
        var head = asciiDigits(of: text[..<split])
        var tail = asciiDigits(of: text[split...])
        if country.dropsLeadingZero {
            head = String(head.drop { $0 == "0" })
            if head.isEmpty { tail = String(tail.drop { $0 == "0" }) }
        }

        let old = digits(of: previous, for: country)
        let longest = country.lengths.upperBound
        if old.count == longest, head.count + tail.count > longest {
            return (country, old, max(0, head.count - (head.count + tail.count - longest)))
        }
        let previousIsFormatted = previous.filter { $0 != "\u{200E}" } == format(old, for: country)
        if head + tail == old, text.count == previous.count - 1, previousIsFormatted, !head.isEmpty {
            head.removeLast()
        }
        let digits = String((head + tail).prefix(longest))
        return (country, digits, min(head.count, digits.count))
    }

    /// The position right after a number of digits in a text, or before its first digit when the
    /// number is 0.
    static func cursor(after count: Int, in text: String) -> String.Index {
        var seen = 0
        for index in text.indices where text[index].isASCII && text[index].isNumber {
            if seen == count { return index }
            seen += 1
            if seen == count { return text.index(after: index) }
        }
        return text.endIndex
    }

    /// The digits grouped with the pattern of a country. A separator is written only once a digit
    /// follows it, so deleting never stops at one, and a single digit is written alone, so the
    /// first keystroke does not rewrite the field.
    static func format(_ digits: String, for country: PhoneNumberFieldCountry) -> String {
        // Rewriting on the first keystroke, while the view around the field changes most, can drop the next one.
        guard digits.count > 1 else { return digits }
        var result = ""
        var pending = ""
        var remaining = digits[...]
        for slot in country.pattern {
            guard let digit = remaining.first else { break }
            if slot == "#" {
                result += pending + String(digit)
                pending = ""
                remaining.removeFirst()
            } else {
                pending.append(slot)
            }
        }
        return result
    }

    /// A placeholder in the shape of the pattern, like `(000) 000-0000`.
    static func placeholder(for country: PhoneNumberFieldCountry) -> String {
        String(country.pattern.map { $0 == "#" ? "0" : $0 })
    }

    /// The number with a plus and the dial code, like `+34612345678`, or empty without digits.
    static func international(_ digits: String, for country: PhoneNumberFieldCountry) -> String {
        digits.isEmpty ? "" : "+" + country.dialCode + digits
    }

    /// Whether the digits have a length the country allows.
    static func isValid(_ digits: String, for country: PhoneNumberFieldCountry) -> Bool {
        country.lengths.contains(digits.count)
    }

    /// The countries whose name in a locale or whose dial code matches a search, by name.
    static func search(_ query: String, in countries: [PhoneNumberFieldCountry], locale: Locale) -> [PhoneNumberFieldCountry] {
        let query = query.trimmingCharacters(in: .whitespaces)
        let code = asciiDigits(of: query)
        let sorted = countries.sorted { $0.name(in: locale).localizedStandardCompare($1.name(in: locale)) == .orderedAscending }
        guard !query.isEmpty else { return sorted }
        return sorted.filter { country in
            country.name(in: locale).localizedStandardContains(query) || (!code.isEmpty && country.dialCode.hasPrefix(code))
        }
    }

    private static func asciiDigits(of text: some StringProtocol) -> String {
        String(text.compactMap { character in
            character.wholeNumberValue.flatMap { (0...9).contains($0) ? Character(String($0)) : nil }
        })
    }
}

// MARK: - Demo

struct PhoneNumberFieldDemo: View {
    @State private var number = ""
    @State private var isValid = false
    @State private var sentTo: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(spacing: 6) {
                    ForEach(0..<3) { step in
                        Capsule()
                            .fill(step < 2 ? Color.accentColor : Color.secondary.opacity(0.25))
                            .frame(height: 4)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel(Text("Step 2 of 3"))

                VStack(alignment: .leading, spacing: 8) {
                    Text("What's your number?")
                        .font(.largeTitle.bold())

                    Text("We'll text you a code to confirm it's you.")
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 10) {
                    PhoneNumberField(number: $number, isValid: $isValid, region: "US")

                    Group {
                        if let sentTo {
                            Label {
                                Text("Code sent to \(Text(verbatim: "\u{2066}\(sentTo)\u{2069}"))")
                            } icon: {
                                Image(systemName: "checkmark.circle.fill")
                            }
                            .foregroundStyle(.green)
                        } else if number.isEmpty {
                            Text("Paste a number that starts with + to pick its country.")
                        } else {
                            Text("Saved as \(Text(verbatim: "\u{2066}\(number)\u{2069}").monospacedDigit())")
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }

                Button {
                    sentTo = number
                } label: {
                    Text("Continue")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!isValid)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onChange(of: number) { sentTo = nil }
    }
}

#Preview {
    PhoneNumberFieldDemo()
}
