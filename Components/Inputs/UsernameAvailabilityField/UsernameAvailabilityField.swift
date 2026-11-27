// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A username field that checks whether the name is free while it is typed.
///
/// The text is kept in lowercase, without autocorrection. After a pause in typing, the field
/// applies the local rules first, a length within ``lengths`` and only the letters a to z,
/// digits, periods and underscores, and then asks ``isAvailable``. A spinner shows at the
/// trailing edge while it runs, then a green checkmark or a red mark, with the reason under the
/// field. Typing again cancels the check, and an answer that arrives late for an older name is
/// ignored. VoiceOver announces the result once it settles. With Reduce Motion the marks fade in
/// instead of growing. In a right-to-left layout the field itself stays left to right, because
/// the name only holds Latin letters and digits, while the line under it follows the layout.
struct UsernameAvailabilityField: View {
    /// The username typed, always in lowercase. The field writes it.
    @Binding var username: String
    /// Where the check of ``username`` stands. The field writes it, so a form can move on only
    /// when it is ``UsernameAvailabilityFieldStatus/available``.
    @Binding var status: UsernameAvailabilityFieldStatus
    /// Whether a name that passed the local rules is free. Called after each pause in typing.
    let isAvailable: (String) async -> Bool
    /// The shortest and the longest name allowed, in characters.
    var lengths: ClosedRange<Int> = 3...20
    /// How long typing has to stop before the name is checked.
    var pause: Duration = .milliseconds(600)
    /// The text shown in the empty field and the name VoiceOver reads for it.
    var prompt: LocalizedStringResource = "Username"

    @State private var checker = UsernameAvailabilityFieldChecker()
    @State private var selection: TextSelection?
    @ScaledMetric(relativeTo: .body) private var markSize: CGFloat = 22
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let cornerRadius: CGFloat = 14

    private var tint: Color {
        switch status {
        case .idle, .checking: .secondary
        case .available: .green
        case .taken, .invalid: .red
        }
    }

    private var lowercasedUsername: Binding<String> {
        Binding {
            username
        } set: { newValue in
            let lowered = newValue.lowercased()
            guard lowered != newValue else {
                username = newValue
                return
            }
            guard lowered != username else { return }
            let edit = UsernameAvailabilityFieldLogic.lowercasedEdit(from: username, to: newValue)
            username = edit.text
            selection = TextSelection(insertionPoint: edit.text.index(edit.text.startIndex, offsetBy: edit.insertionOffset))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(verbatim: "@")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)

                TextField(text: lowercasedUsername, selection: $selection, prompt: Text(prompt)) {
                    Text(prompt)
                }
                .accessibilityLabel(Text(prompt))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)

                mark
                    .frame(width: markSize, height: markSize)
                    .accessibilityHidden(true)
            }
            .environment(\.layoutDirection, .leftToRight)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(.fill.tertiary, in: .rect(cornerRadius: cornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(status.isSettled ? tint : .clear, lineWidth: 1.5)
            }

            Text(status.title(for: username))
                .font(.footnote)
                .foregroundStyle(status == .available ? .primary : tint)
                .padding(.horizontal, 4)
        }
        .animation(.snappy, value: status)
        .onChange(of: username) {
            var reset = Transaction()
            reset.disablesAnimations = true
            withTransaction(reset) {
                checker.edit(&status)
            }
        }
        .onChange(of: status) {
            guard status.isSettled else { return }
            AccessibilityNotification.Announcement(String(localized: status.title(for: username))).post()
        }
        .task(id: checker.generation) {
            let token = checker.generation
            try? await Task.sleep(for: pause)
            guard !Task.isCancelled else { return }
            let name = username
            guard checker.start(name, lengths: lengths, token: token, status: &status) else { return }
            let isFree = await isAvailable(name)
            checker.finish(isAvailable: isFree, token: token, status: &status)
        }
    }

    @ViewBuilder
    private var mark: some View {
        let transition: AnyTransition = reduceMotion ? .opacity : .scale.combined(with: .opacity)

        switch status {
        case .idle:
            Color.clear
        case .checking:
            ProgressView()
                .transition(transition)
        case .available:
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(.green)
                .transition(transition)
        case .taken, .invalid:
            Image(systemName: "xmark.circle.fill")
                .font(.title3)
                .foregroundStyle(.red)
                .transition(transition)
        }
    }
}

/// Where the check of a ``UsernameAvailabilityField`` stands.
nonisolated enum UsernameAvailabilityFieldStatus: Equatable {
    /// Nothing has been checked since the last change.
    case idle
    /// The name passed the local rules and is being checked.
    case checking
    /// The name is free.
    case available
    /// Someone already has the name.
    case taken
    /// The name breaks a local rule, so it was not checked.
    case invalid(UsernameAvailabilityFieldIssue)

    /// Whether the check has an answer, which VoiceOver announces.
    var isSettled: Bool {
        switch self {
        case .idle, .checking: false
        case .available, .taken, .invalid: true
        }
    }

    /// The line shown under the field for a name.
    func title(for name: String) -> LocalizedStringResource {
        switch self {
        case .idle: "Letters a–z, numbers, periods and underscores."
        case .checking: "Checking @\(name)…"
        case .available: "@\(name) is available."
        case .taken: "@\(name) is taken."
        case .invalid(let issue): issue.title
        }
    }
}

/// A local rule that a name breaks.
nonisolated enum UsernameAvailabilityFieldIssue: Equatable {
    /// The name is shorter than the minimum given.
    case tooShort(Int)
    /// The name is longer than the maximum given.
    case tooLong(Int)
    /// The name has a character other than a to z, 0 to 9, a period or an underscore.
    case invalidCharacters

    /// The reason shown under the field.
    var title: LocalizedStringResource {
        switch self {
        case .tooShort(let minimum): "Too short. The minimum is \(minimum)."
        case .tooLong(let maximum): "Too long. The maximum is \(maximum)."
        case .invalidCharacters: "Only a–z, 0–9, periods and underscores."
        }
    }
}

/// The local rules of a ``UsernameAvailabilityField``.
nonisolated enum UsernameAvailabilityFieldLogic {
    /// The first rule a name breaks, checking its characters before its length, or `nil`.
    static func issue(for name: String, lengths: ClosedRange<Int>) -> UsernameAvailabilityFieldIssue? {
        let isAllowed = name.unicodeScalars.allSatisfy { scalar in
            ("a"..."z").contains(scalar) || ("0"..."9").contains(scalar) || scalar == "." || scalar == "_"
        }
        if !isAllowed { return .invalidCharacters }
        if name.count < lengths.lowerBound { return .tooShort(lengths.lowerBound) }
        if name.count > lengths.upperBound { return .tooLong(lengths.upperBound) }
        return nil
    }

    /// Where the insertion point goes, in characters from the start, after an edit turns `old`
    /// into `new`: right after the text the edit inserted, found as what follows the end that
    /// both names share.
    static func insertionOffset(from old: String, to new: String) -> Int {
        let sharedEnd = zip(old.reversed(), new.reversed()).prefix { $0 == $1 }.count
        return new.count - min(sharedEnd, old.count, new.count)
    }

    /// The lowercased text after an edit turns `old` into `new`, with the insertion point in it.
    ///
    /// The insertion point is found in `new` before it is lowercased, because a capital that
    /// repeats the letter before it would otherwise read as part of the end both names share.
    static func lowercasedEdit(from old: String, to new: String) -> (text: String, insertionOffset: Int) {
        let text = new.lowercased()
        return (text, min(insertionOffset(from: old, to: new), text.count))
    }
}

/// The state machine of a ``UsernameAvailabilityField``: every edit starts a new generation, and
/// only the check of the newest one may change the status.
nonisolated struct UsernameAvailabilityFieldChecker {
    /// The number of the newest edit, which a check carries as its token.
    private(set) var generation = 0

    /// Starts a new generation and sets the status back to idle.
    mutating func edit(_ status: inout UsernameAvailabilityFieldStatus) {
        generation += 1
        status = .idle
    }

    /// Applies the local rules to a name and returns whether it should be checked remotely.
    func start(
        _ name: String,
        lengths: ClosedRange<Int>,
        token: Int,
        status: inout UsernameAvailabilityFieldStatus
    ) -> Bool {
        guard token == generation, !name.isEmpty else { return false }
        if let issue = UsernameAvailabilityFieldLogic.issue(for: name, lengths: lengths) {
            status = .invalid(issue)
            return false
        }
        status = .checking
        return true
    }

    /// Settles the status with the answer of a check, unless a newer edit came after it.
    func finish(isAvailable: Bool, token: Int, status: inout UsernameAvailabilityFieldStatus) {
        guard token == generation, status == .checking else { return }
        status = isAvailable ? .available : .taken
    }
}

// MARK: - Demo

struct UsernameAvailabilityFieldDemo: View {
    @State private var username = ""
    @State private var status = UsernameAvailabilityFieldStatus.idle
    @State private var savedName: String?
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        ForEach(1...3, id: \.self) { step in
                            Capsule()
                                .fill(step <= 2 ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                                .frame(height: 4)
                        }
                    }
                    .accessibilityHidden(true)

                    Text("Step 2 of 3")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Pick a username")
                        .font(.largeTitle.bold())

                    Text("This is how friends find you. You can change it later.")
                        .foregroundStyle(.secondary)
                }

                UsernameAvailabilityField(username: $username, status: $status) { name in
                    try? await Task.sleep(for: .seconds(0.7))
                    return !["alex", "sam", "river", "admin", "jordan"].contains(name)
                }
                .focused($isFieldFocused)

                Button {
                    savedName = username
                } label: {
                    Text("Continue")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(status != .available)

                if let savedName {
                    Label {
                        Text("Saved as @\(savedName)")
                    } icon: {
                        Image(systemName: "checkmark")
                            .foregroundStyle(.green)
                    }
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                } else {
                    Text("Taken in this demo: alex, sam, river, admin and jordan.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(24)
        }
        .scrollDismissesKeyboard(.interactively)
        .tint(.indigo)
        .onChange(of: username) {
            savedName = nil
        }
        .onAppear {
            isFieldFocused = true
        }
    }
}

#Preview {
    UsernameAvailabilityFieldDemo()
}
