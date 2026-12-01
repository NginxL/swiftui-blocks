// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

extension View {
    /// Adds the bar above the keyboard that a form needs: Previous and Next arrows that move
    /// the focus through `fields` in order, a Done button that dismisses the keyboard, and a
    /// middle area for quick insertions into the focused field.
    ///
    /// The items go in the keyboard placement of the toolbar, so the bar follows the keyboard
    /// and takes the look of the system on each version. An arrow is disabled when there is no
    /// field before or after the focused one, and disabled fields are skipped. The arrows point
    /// in the direction of reading and VoiceOver reads them as Previous and Next.
    ///
    /// The insertions sit next to Done, on the trailing side. When the items do not fit, as with
    /// the larger text sizes, the system moves the last ones, Done included, into a More menu:
    /// keep the insertions few and short.
    ///
    /// - Parameters:
    ///   - focus: The focus of the form, the binding of a `@FocusState` with an optional value.
    ///   - fields: The fields in the order the arrows move through them.
    ///   - disabled: The fields the arrows skip, such as one that is disabled in the form.
    ///   - doneTitle: The title of the button that dismisses the keyboard.
    ///   - accessory: The buttons of the middle area for the focused field, which insert text
    ///     into it, like domain suffixes for an email. Leave it empty for a field without any.
    func keyboardAccessoryBar<Field: Hashable, Accessory: View>(
        focus: FocusState<Field?>.Binding,
        fields: [Field],
        disabled: Set<Field> = [],
        doneTitle: LocalizedStringResource = "Done",
        @ViewBuilder accessory: @escaping (Field) -> Accessory
    ) -> some View {
        modifier(KeyboardAccessoryBarModifier(focus: focus, fields: fields, disabled: disabled, doneTitle: doneTitle, accessory: accessory))
    }

    /// Adds the bar above the keyboard with Previous, Next and Done, and no middle area.
    ///
    /// - Parameters:
    ///   - focus: The focus of the form, the binding of a `@FocusState` with an optional value.
    ///   - fields: The fields in the order the arrows move through them.
    ///   - disabled: The fields the arrows skip, such as one that is disabled in the form.
    ///   - doneTitle: The title of the button that dismisses the keyboard.
    func keyboardAccessoryBar<Field: Hashable>(
        focus: FocusState<Field?>.Binding,
        fields: [Field],
        disabled: Set<Field> = [],
        doneTitle: LocalizedStringResource = "Done"
    ) -> some View {
        keyboardAccessoryBar(focus: focus, fields: fields, disabled: disabled, doneTitle: doneTitle) { _ in EmptyView() }
    }
}

private struct KeyboardAccessoryBarModifier<Field: Hashable, Accessory: View>: ViewModifier {
    let focus: FocusState<Field?>.Binding
    let fields: [Field]
    let disabled: Set<Field>
    let doneTitle: LocalizedStringResource
    let accessory: (Field) -> Accessory

    func body(content: Content) -> some View {
        let focused = focus.wrappedValue
        let previous = KeyboardAccessoryBarLogic.field(before: focused, in: fields, skipping: disabled)
        let next = KeyboardAccessoryBarLogic.field(after: focused, in: fields, skipping: disabled)

        content.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Button {
                    focus.wrappedValue = previous
                } label: {
                    Label("Previous", systemImage: "chevron.backward")
                }
                .disabled(previous == nil)

                Button {
                    focus.wrappedValue = next
                } label: {
                    Label("Next", systemImage: "chevron.forward")
                }
                .disabled(next == nil)

                Spacer()

                if let focused {
                    accessory(focused)
                }

                Button {
                    focus.wrappedValue = nil
                } label: {
                    Text(doneTitle)
                        .fontWeight(.semibold)
                }
            }
        }
    }
}

/// The rules of a keyboard accessory bar that do not need a view.
nonisolated enum KeyboardAccessoryBarLogic {
    /// The field the Previous arrow moves to, or `nil` at the start.
    static func field<Field: Hashable>(before focused: Field?, in fields: [Field], skipping disabled: Set<Field> = []) -> Field? {
        guard let focused, let index = fields.firstIndex(of: focused) else { return nil }
        return fields[..<index].last { !disabled.contains($0) }
    }

    /// The field the Next arrow moves to, or `nil` at the end.
    static func field<Field: Hashable>(after focused: Field?, in fields: [Field], skipping disabled: Set<Field> = []) -> Field? {
        guard let focused, let index = fields.firstIndex(of: focused) else { return nil }
        return fields[(index + 1)...].first { !disabled.contains($0) }
    }
}

// MARK: - Demo

private enum KeyboardAccessoryBarDemoField: CaseIterable {
    case name, email, company, notes
}

struct KeyboardAccessoryBarDemo: View {
    @State private var name = ""
    @State private var email = ""
    @State private var company = ""
    @State private var notes = ""
    @State private var isTeam = true
    @FocusState private var focus: KeyboardAccessoryBarDemoField?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Full name", text: $name)
                        .textContentType(.name)
                        .focused($focus, equals: .name)

                    TextField("Email", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .email)
                }

                Section {
                    Toggle("Signing up for a team", isOn: $isTeam)

                    TextField("Company", text: $company)
                        .textContentType(.organizationName)
                        .focused($focus, equals: .company)
                        .disabled(!isTeam)
                } footer: {
                    Text("Without a team, the arrows skip the company.")
                }

                Section("Notes") {
                    TextField("Anything we should know", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                        .focused($focus, equals: .notes)
                }
            }
            .navigationTitle("Create account")
            .keyboardAccessoryBar(
                focus: $focus,
                fields: KeyboardAccessoryBarDemoField.allCases,
                disabled: isTeam ? [] : [.company]
            ) { field in
                if field == .email {
                    ForEach([".com", ".org", ".net"], id: \.self) { suffix in
                        Button(suffix) {
                            email += suffix
                        }
                    }
                }
            }
        }
    }
}

#Preview {
    KeyboardAccessoryBarDemo()
}
