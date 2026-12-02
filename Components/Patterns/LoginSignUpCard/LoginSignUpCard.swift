// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A card that logs in or signs up, with a switch between the two at its top.
///
/// Log in asks for an email and a password. Sign up adds a name and a second password, and
/// the card grows to make room for them. The fields fill in from the keychain, the eye shows a
/// password, and the return key moves to the next field and, on the last one, submits. Nothing
/// is marked wrong until the first attempt; from then on each field says what it is missing as
/// it is typed, and a failed attempt moves the focus to the first field to fix. While
/// ``onSubmit`` runs, the button shows a spinner and the card waits; a failure shows its reason
/// under the button, which VoiceOver also announces. With Reduce Motion the card changes size
/// without animating.
struct LoginSignUpCard: View {
    /// The minimum number of characters of a new password. Log in accepts any password that is
    /// not empty, because an account may predate the rule.
    var minimumPasswordLength = 8
    /// Logs in or signs up with the form, trimmed of spaces around the name and the email, and
    /// returns `nil` when it succeeds or the reason it failed.
    let onSubmit: (LoginSignUpCardMode, LoginSignUpCardForm) async -> LocalizedStringResource?

    @State private var mode = LoginSignUpCardMode.logIn
    @State private var form = LoginSignUpCardForm()
    @State private var hasAttempted = false
    @State private var isSubmitting = false
    @State private var failure: LocalizedStringResource?
    @State private var revealed: Set<LoginSignUpCardField> = []
    @FocusState private var focus: LoginSignUpCardField?
    @ScaledMetric(relativeTo: .body) private var iconWidth = 26.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let fieldCornerRadius: CGFloat = 14

    private var fields: [LoginSignUpCardField] {
        LoginSignUpCardLogic.fields(in: mode)
    }

    var body: some View {
        VStack(spacing: 16) {
            Picker(selection: $mode) {
                ForEach(LoginSignUpCardMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            } label: {
                Text("Account")
            }
            .pickerStyle(.segmented)
            .disabled(isSubmitting)

            VStack(spacing: 12) {
                ForEach(fields) { field in
                    row(field)
                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
                }
            }
            .disabled(isSubmitting)

            Button(action: submit) {
                Text(mode.submitTitle)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .opacity(isSubmitting ? 0 : 1)
                    .overlay {
                        if isSubmitting {
                            ProgressView()
                                .tint(.white)
                        }
                    }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityValue(isSubmitting ? Text("In progress") : Text(verbatim: ""))

            if let failure {
                Label {
                    Text(failure)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                .font(.footnote)
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .transition(.opacity)
            }
        }
        .padding(20)
        .background(.regularMaterial, in: .rect(cornerRadius: 28, style: .continuous))
        .animation(reduceMotion ? nil : .snappy, value: mode)
        .animation(reduceMotion ? nil : .snappy, value: hasAttempted)
        .animation(reduceMotion ? nil : .snappy, value: failure == nil)
        .onChange(of: mode) {
            hasAttempted = false
            failure = nil
        }
        .onChange(of: form) {
            failure = nil
        }
    }

    private func row(_ field: LoginSignUpCardField) -> some View {
        let issue = hasAttempted
            ? LoginSignUpCardLogic.issue(for: field, in: form, mode: mode, minimumPasswordLength: minimumPasswordLength)
            : nil

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: field.systemImage)
                        .foregroundStyle(.secondary)
                        .frame(width: iconWidth)
                        .accessibilityHidden(true)
                }

                input(field)
                    .focused($focus, equals: field)
                    .submitLabel(LoginSignUpCardLogic.field(after: field, in: mode) == nil ? .done : .next)
                    .onSubmit { advance(from: field) }
                    .accessibilityLabel(Text(field.title))
                    .accessibilityHint(issue.map { Text($0.message) } ?? Text(verbatim: ""))

                if field.isSecure {
                    Button {
                        revealed.formSymmetricDifference([field])
                        // The swap makes a new field, which can only take the focus once it exists.
                        Task { focus = field }
                    } label: {
                        Image(systemName: revealed.contains(field) ? "eye.slash" : "eye")
                            .foregroundStyle(.secondary)
                            .padding(13)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(.rect)
                            .padding(-13)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(revealed.contains(field) ? Text("Hide password") : Text("Show password"))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(.fill.tertiary, in: .rect(cornerRadius: fieldCornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: fieldCornerRadius, style: .continuous)
                    .strokeBorder(.red, lineWidth: issue == nil ? 0 : 1.5)
            }

            if let issue {
                Text(issue.message)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 4)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
    }

    @ViewBuilder
    private func input(_ field: LoginSignUpCardField) -> some View {
        let text = binding(for: field)

        switch field {
        case .name:
            TextField(text: text) { Text(field.title) }
                .textContentType(.name)
                .textInputAutocapitalization(.words)
        case .email:
            TextField(text: text) { Text(field.title) }
                .textContentType(.username)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .password, .confirmPassword:
            Group {
                if revealed.contains(field) {
                    TextField(text: text) { Text(field.title) }
                } else {
                    SecureField(text: text) { Text(field.title) }
                }
            }
            .textContentType(mode == .logIn ? .password : .newPassword)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        }
    }

    private func binding(for field: LoginSignUpCardField) -> Binding<String> {
        switch field {
        case .name: $form.name
        case .email: $form.email
        case .password: $form.password
        case .confirmPassword: $form.confirmPassword
        }
    }

    private func advance(from field: LoginSignUpCardField) {
        if let next = LoginSignUpCardLogic.field(after: field, in: mode) {
            focus = next
        } else {
            submit()
        }
    }

    private func submit() {
        guard !isSubmitting else { return }
        hasAttempted = true
        failure = nil

        let issues = LoginSignUpCardLogic.issues(in: form, mode: mode, minimumPasswordLength: minimumPasswordLength)
        if let first = issues.first {
            focus = first.field
            AccessibilityNotification.Announcement(String(localized: first.issue.message)).post()
            return
        }

        focus = nil
        isSubmitting = true
        let mode = mode
        let submitted = LoginSignUpCardLogic.submitted(form)
        Task {
            let reason = await onSubmit(mode, submitted)
            isSubmitting = false
            if let reason {
                failure = reason
                AccessibilityNotification.Announcement(String(localized: reason)).post()
            }
        }
    }
}

/// Whether a ``LoginSignUpCard`` logs in to an account or creates one.
nonisolated enum LoginSignUpCardMode: String, CaseIterable, Identifiable, Sendable {
    /// Logs in to an existing account.
    case logIn
    /// Creates a new account.
    case signUp

    var id: Self { self }

    /// The name of the mode in the switch.
    var title: LocalizedStringResource {
        switch self {
        case .logIn: "Log in"
        case .signUp: "Sign up"
        }
    }

    /// The title of the button that submits the form.
    var submitTitle: LocalizedStringResource {
        switch self {
        case .logIn: "Log in"
        case .signUp: "Create account"
        }
    }
}

/// One field of a ``LoginSignUpCard``.
nonisolated enum LoginSignUpCardField: String, CaseIterable, Identifiable, Sendable {
    case name
    case email
    case password
    case confirmPassword

    var id: Self { self }

    /// The placeholder of the field and the name VoiceOver reads for it.
    var title: LocalizedStringResource {
        switch self {
        case .name: "Name"
        case .email: "Email"
        case .password: "Password"
        case .confirmPassword: "Confirm password"
        }
    }

    var systemImage: String {
        switch self {
        case .name: "person"
        case .email: "envelope"
        case .password: "lock"
        case .confirmPassword: "lock.rotation"
        }
    }

    var isSecure: Bool {
        self == .password || self == .confirmPassword
    }
}

/// What has been typed into a ``LoginSignUpCard``.
nonisolated struct LoginSignUpCardForm: Equatable, Sendable {
    /// The name of the person, asked only when signing up.
    var name = ""
    /// The email of the account.
    var email = ""
    /// The password of the account.
    var password = ""
    /// The password typed a second time, asked only when signing up.
    var confirmPassword = ""
}

/// Why a field of a ``LoginSignUpCard`` cannot be submitted yet.
nonisolated enum LoginSignUpCardIssue: Equatable, Sendable {
    case nameMissing
    case emailMissing
    case emailInvalid
    case passwordMissing
    /// The new password is shorter than the minimum length it carries.
    case passwordTooShort(Int)
    case confirmationMissing
    case passwordsDiffer

    /// The message shown under the field.
    var message: LocalizedStringResource {
        switch self {
        case .nameMissing: "Enter your name."
        case .emailMissing: "Enter your email."
        case .emailInvalid: "That does not look like an email."
        case .passwordMissing: "Enter your password."
        case .passwordTooShort(let length): "Too short: the minimum length is \(length)."
        case .confirmationMissing: "Enter the password again."
        case .passwordsDiffer: "The passwords do not match."
        }
    }
}

/// The rules of a ``LoginSignUpCard`` that do not need a view.
nonisolated enum LoginSignUpCardLogic {
    /// The fields a mode shows, in order.
    static func fields(in mode: LoginSignUpCardMode) -> [LoginSignUpCardField] {
        switch mode {
        case .logIn: [.email, .password]
        case .signUp: [.name, .email, .password, .confirmPassword]
        }
    }

    /// The field the return key moves to, or `nil` on the last one.
    static func field(after field: LoginSignUpCardField, in mode: LoginSignUpCardMode) -> LoginSignUpCardField? {
        let fields = fields(in: mode)
        guard let index = fields.firstIndex(of: field), index + 1 < fields.count else { return nil }
        return fields[index + 1]
    }

    /// Whether the text, without surrounding spaces, is shaped like an email.
    static func isEmail(_ text: String) -> Bool {
        let email = trimmed(text)
        guard !email.contains(where: \.isWhitespace) else { return false }
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        let labels = parts[1].split(separator: ".", omittingEmptySubsequences: false)
        return labels.count >= 2 && labels.allSatisfy { !$0.isEmpty }
    }

    /// What keeps a field from being submitted, or `nil` when it is ready.
    static func issue(
        for field: LoginSignUpCardField,
        in form: LoginSignUpCardForm,
        mode: LoginSignUpCardMode,
        minimumPasswordLength: Int
    ) -> LoginSignUpCardIssue? {
        switch field {
        case .name:
            return trimmed(form.name).isEmpty ? .nameMissing : nil
        case .email:
            if trimmed(form.email).isEmpty { return .emailMissing }
            return isEmail(form.email) ? nil : .emailInvalid
        case .password:
            if form.password.isEmpty { return .passwordMissing }
            guard mode == .signUp, form.password.count < minimumPasswordLength else { return nil }
            return .passwordTooShort(minimumPasswordLength)
        case .confirmPassword:
            if form.confirmPassword.isEmpty { return .confirmationMissing }
            return form.confirmPassword == form.password ? nil : .passwordsDiffer
        }
    }

    /// The issues of the fields a mode shows, in their order.
    static func issues(
        in form: LoginSignUpCardForm,
        mode: LoginSignUpCardMode,
        minimumPasswordLength: Int
    ) -> [(field: LoginSignUpCardField, issue: LoginSignUpCardIssue)] {
        fields(in: mode).compactMap { field in
            issue(for: field, in: form, mode: mode, minimumPasswordLength: minimumPasswordLength).map { (field, $0) }
        }
    }

    /// The form as it is submitted: the name and the email without surrounding spaces.
    static func submitted(_ form: LoginSignUpCardForm) -> LoginSignUpCardForm {
        var form = form
        form.name = trimmed(form.name)
        form.email = trimmed(form.email)
        return form
    }

    private static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Demo

struct LoginSignUpCardDemo: View {
    @State private var account: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 10) {
                        Image(systemName: "leaf.circle.fill")
                            .font(.system(size: 56))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)

                        Text("Welcome")
                            .font(.title.bold())
                            .multilineTextAlignment(.center)
                    }

                    if let account {
                        signedIn(account)
                    } else {
                        LoginSignUpCard { mode, form in
                            try? await Task.sleep(for: .seconds(1.2))
                            guard form.email.lowercased() == "taken@example.com" else {
                                account = form.email
                                return nil
                            }
                            switch mode {
                            case .logIn: return "That email and password do not match."
                            case .signUp: return "That email already has an account."
                            }
                        }
                        .transition(.opacity)

                        Text("Use \(Text(verbatim: "taken@example.com").bold()) to see an attempt fail.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(24)
                .frame(maxWidth: 460)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .tint(.indigo)
        .background {
            LinearGradient(
                colors: [.teal.opacity(0.35), .indigo.opacity(0.25), .pink.opacity(0.2)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        }
        .animation(reduceMotion ? nil : .snappy, value: account)
    }

    private func signedIn(_ account: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(.largeTitle)
                .foregroundStyle(.green)
                .accessibilityHidden(true)

            Text("You are in")
                .font(.headline)

            Text(account)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button("Log out") {
                self.account = nil
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(.regularMaterial, in: .rect(cornerRadius: 28, style: .continuous))
        .transition(.opacity)
    }
}

#Preview {
    LoginSignUpCardDemo()
}
