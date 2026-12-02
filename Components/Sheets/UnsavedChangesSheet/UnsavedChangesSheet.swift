// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// What a ``UnsavedChangesSheet`` does when someone tries to close it.
nonisolated enum UnsavedChangesSheetCloseAction: Equatable {
    /// Close the sheet at once: there is nothing to lose.
    case dismiss
    /// Ask first whether to throw the changes away.
    case confirm
}

/// The rules of a ``UnsavedChangesSheet`` that do not need a view.
nonisolated enum UnsavedChangesSheetLogic {
    /// What a close attempt does: ask while there are unsaved changes, close otherwise.
    static func closeAction(hasChanges: Bool) -> UnsavedChangesSheetCloseAction {
        hasChanges ? .confirm : .dismiss
    }

    /// Whether the fields of a draft differ from the original ones, in the same order.
    ///
    /// Spaces and new lines around a text do not count, so typing a space and deleting it, or
    /// only adding one at the end, leaves nothing to save. Spaces inside a text do count.
    static func hasChanges(_ draft: [String], from original: [String]) -> Bool {
        draft.map(trimmed) != original.map(trimmed)
    }

    /// The text without the spaces and new lines around it, as a draft is compared and saved.
    static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// The frame of an editing sheet that guards unsaved work: a navigation bar with Cancel and
/// Save around the content you pass.
///
/// While ``hasChanges`` is true, swiping the sheet down does nothing, and Cancel asks whether to
/// discard the changes or keep editing. With no changes, both close the sheet at once and Save
/// stays off. Save runs ``onSave`` and closes the sheet.
///
/// The dialog comes from the Cancel button. On iOS 18 it is an action sheet at the bottom with a
/// Keep Editing button; from iOS 26 it is a bubble next to Cancel, and the system leaves that
/// button out, because tapping outside the bubble keeps editing.
///
/// Present it as the root of a `sheet`. It brings its own `NavigationStack`, so put a `Form` or
/// any other view inside, and keep the draft in the view that holds it, so a sheet opened again
/// starts from the saved values.
struct UnsavedChangesSheet<Content: View>: View {
    /// The title in the middle of the navigation bar.
    let title: LocalizedStringResource
    /// Whether the draft differs from what was saved. It turns Save on and guards the closing.
    let hasChanges: Bool
    /// Runs when Save is tapped, before the sheet closes. Write the draft back here.
    let onSave: () -> Void
    /// Runs when the changes are discarded from the dialog, before the sheet closes. A Cancel
    /// with nothing to lose closes the sheet without calling it.
    var onDiscard: (() -> Void)?
    /// The text of the button that closes the sheet without saving.
    var cancelTitle: LocalizedStringResource
    /// The text of the button that saves the draft and closes the sheet.
    var saveTitle: LocalizedStringResource
    /// The question the dialog asks when Cancel would lose changes.
    var question: LocalizedStringResource
    /// The destructive button of the dialog, which throws the changes away.
    var discardTitle: LocalizedStringResource
    /// The button of the dialog that goes back to the sheet, shown where the system shows a
    /// cancel button.
    var keepEditingTitle: LocalizedStringResource
    /// The editing content, like a `Form` with its fields.
    @ViewBuilder let content: Content

    @State private var isConfirming = false
    @Environment(\.dismiss) private var dismiss

    /// Creates the frame of an editing sheet around `content`.
    ///
    /// - Parameters:
    ///   - title: The title in the middle of the navigation bar.
    ///   - hasChanges: Whether the draft differs from what was saved.
    ///   - cancelTitle: The text of the button that closes without saving.
    ///   - saveTitle: The text of the button that saves and closes.
    ///   - question: The question the dialog asks before discarding changes.
    ///   - discardTitle: The destructive button of the dialog.
    ///   - keepEditingTitle: The button of the dialog that goes back to editing.
    ///   - onSave: Runs when Save is tapped, before the sheet closes.
    ///   - onDiscard: Runs when the changes are discarded, before the sheet closes.
    ///   - content: The editing content.
    init(
        _ title: LocalizedStringResource,
        hasChanges: Bool,
        cancelTitle: LocalizedStringResource = "Cancel",
        saveTitle: LocalizedStringResource = "Save",
        question: LocalizedStringResource = "Are you sure you want to discard your changes?",
        discardTitle: LocalizedStringResource = "Discard Changes",
        keepEditingTitle: LocalizedStringResource = "Keep Editing",
        onSave: @escaping () -> Void,
        onDiscard: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.hasChanges = hasChanges
        self.cancelTitle = cancelTitle
        self.saveTitle = saveTitle
        self.question = question
        self.discardTitle = discardTitle
        self.keepEditingTitle = keepEditingTitle
        self.onSave = onSave
        self.onDiscard = onDiscard
        self.content = content()
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(Text(title))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(action: cancel) {
                            Text(cancelTitle)
                        }
                        .confirmationDialog(Text(question), isPresented: $isConfirming, titleVisibility: .visible) {
                            Button(role: .destructive) {
                                onDiscard?()
                                dismiss()
                            } label: {
                                Text(discardTitle)
                            }

                            Button(role: .cancel) {} label: {
                                Text(keepEditingTitle)
                            }
                        }
                    }

                    ToolbarItem(placement: .confirmationAction) {
                        Button {
                            onSave()
                            dismiss()
                        } label: {
                            Text(saveTitle)
                        }
                        .disabled(!hasChanges)
                    }
                }
        }
        .interactiveDismissDisabled(hasChanges)
    }

    private func cancel() {
        switch UnsavedChangesSheetLogic.closeAction(hasChanges: hasChanges) {
        case .dismiss: dismiss()
        case .confirm: isConfirming = true
        }
    }
}

// MARK: - Demo

struct UnsavedChangesSheetDemoProfile: Equatable {
    var name: String
    var bio: String

    var initials: String {
        String(name.split(separator: " ").prefix(2).compactMap(\.first))
    }
}

struct UnsavedChangesSheetDemo: View {
    @State private var profile = UnsavedChangesSheetDemoProfile(name: "Alex Rivera", bio: "Trail runner, coffee snob and weekend baker.")
    @State private var isEditing = false
    @ScaledMetric(relativeTo: .title2) private var avatarSize = 60.0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var rowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 14))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    rowLayout {
                        Group {
                            if profile.initials.isEmpty {
                                Image(systemName: "person.fill")
                            } else {
                                Text(profile.initials)
                            }
                        }
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: avatarSize, height: avatarSize)
                        .background(LinearGradient(colors: [.indigo, .teal], startPoint: .topLeading, endPoint: .bottomTrailing), in: .circle)
                        .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 4) {
                            if profile.name.isEmpty {
                                Text("No Name")
                                    .font(.headline)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text(profile.name)
                                    .font(.headline)
                            }
                            Text(profile.bio)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .padding(.vertical, 6)

                    Button("Edit Profile", systemImage: "pencil") {
                        isEditing = true
                    }
                }

                Section("Account") {
                    Label("Notifications", systemImage: "bell")
                    Label("Privacy", systemImage: "hand.raised")
                    Label("Storage", systemImage: "internaldrive")
                }
            }
            .navigationTitle("Profile")
            .sheet(isPresented: $isEditing) {
                UnsavedChangesSheetDemoEditor(profile: $profile)
            }
        }
    }
}

struct UnsavedChangesSheetDemoEditor: View {
    @Binding var profile: UnsavedChangesSheetDemoProfile
    @State private var draft: UnsavedChangesSheetDemoProfile
    @FocusState private var isNameFocused: Bool

    init(profile: Binding<UnsavedChangesSheetDemoProfile>) {
        _profile = profile
        _draft = State(initialValue: profile.wrappedValue)
    }

    private var hasChanges: Bool {
        UnsavedChangesSheetLogic.hasChanges([draft.name, draft.bio], from: [profile.name, profile.bio])
    }

    var body: some View {
        UnsavedChangesSheet("Edit Profile", hasChanges: hasChanges, onSave: save) {
            Form {
                Section("Name") {
                    TextField("Name", text: $draft.name)
                        .textContentType(.name)
                        .focused($isNameFocused)
                }

                Section("Bio") {
                    TextField("Bio", text: $draft.bio, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .onAppear { isNameFocused = true }
        }
    }

    private func save() {
        profile = UnsavedChangesSheetDemoProfile(
            name: UnsavedChangesSheetLogic.trimmed(draft.name),
            bio: UnsavedChangesSheetLogic.trimmed(draft.bio)
        )
    }
}

#Preview {
    UnsavedChangesSheetDemo()
}
