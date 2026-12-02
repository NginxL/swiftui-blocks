// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import UIKit

/// A button that copies a string to the pasteboard and confirms it.
///
/// After a tap its copy symbol turns into a checkmark and its title into ``copiedTitle`` for
/// ``confirmation``, then both return. Tapping again while it confirms starts the wait over.
/// It plays a success haptic and VoiceOver announces ``copiedTitle``. It is a plain `Button`
/// with a `Label`, so it takes the tint and the button style from the environment, and
/// `.labelStyle(.iconOnly)` makes the icon-only variant, which VoiceOver still reads by its
/// title. With Reduce Motion the symbol crossfades instead of being replaced.
struct CopyFeedbackButton: View {
    /// The text the button puts on the pasteboard.
    let value: String
    /// The title of the button, and its VoiceOver label in every state.
    var title: LocalizedStringResource = "Copy"
    /// The title shown while the button confirms the copy, and what VoiceOver announces.
    var copiedTitle: LocalizedStringResource = "Copied"
    /// How long the confirmation stays before the button returns.
    var confirmation: Duration = .seconds(1.5)
    /// Runs right after the value is copied, or nothing.
    var onCopy: (@MainActor () -> Void)?

    @State private var feedback = CopyFeedbackButtonFeedback()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: copy) {
            Label {
                ZStack(alignment: .leading) {
                    Text(title)
                        .opacity(feedback.isConfirming ? 0 : 1)
                        .accessibilityHidden(feedback.isConfirming)
                    Text(copiedTitle)
                        .opacity(feedback.isConfirming ? 1 : 0)
                        .accessibilityHidden(!feedback.isConfirming)
                }
            } icon: {
                Image(systemName: "doc.on.doc")
                    .hidden()
                    .overlay {
                        Image(systemName: feedback.isConfirming ? "checkmark" : "doc.on.doc")
                            .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
                    }
                    .accessibilityHidden(true)
            }
        }
        .accessibilityLabel(Text(title))
        .sensoryFeedback(.success, trigger: feedback.copies)
        .task(id: feedback.copies) {
            guard feedback.isConfirming else { return }
            let copy = feedback.copies
            do {
                try await Task.sleep(for: confirmation)
            } catch {
                return
            }
            withAnimation(.smooth) { feedback.expire(copy) }
        }
    }

    private func copy() {
        UIPasteboard.general.string = value
        withAnimation(.smooth) { feedback.copy() }
        AccessibilityNotification.Announcement(String(localized: copiedTitle)).post()
        onCopy?()
    }
}

/// Whether a ``CopyFeedbackButton`` is confirming a copy, and which copy it waits on, so
/// only the latest tap ends the confirmation.
nonisolated struct CopyFeedbackButtonFeedback: Equatable {
    private(set) var copies = 0
    private(set) var isConfirming = false

    mutating func copy() {
        copies += 1
        isConfirming = true
    }

    /// Ends the confirmation, unless another copy came after the one given.
    mutating func expire(_ copy: Int) {
        guard copy == copies else { return }
        isConfirming = false
    }
}

// MARK: - Demo

struct CopyFeedbackButtonDemo: View {
    private let inviteCode = "K7Q-2FM-9XP"
    private let apiKey = "demo_key_4f9a2c71b8e3"
    private let snippet = "curl -H \"Authorization: Bearer $KEY\" \\\n  https://api.example.com/v1/projects"

    @State private var shares = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Invite your team")
                        .font(.largeTitle.bold())
                    Text("Share the code, the key or the request below.")
                        .foregroundStyle(.secondary)
                }

                inviteCard
                keyRow
                snippetCard
            }
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: 760, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .tint(.indigo)
    }

    private var inviteCard: some View {
        VStack(spacing: 14) {
            Text("Invite code")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(inviteCode)
                .font(.system(.title, design: .monospaced, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .environment(\.layoutDirection, .leftToRight)
            CopyFeedbackButton(value: inviteCode, title: "Copy Code") {
                shares += 1
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Text("Shares this week: \(shares)")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
                .animation(.smooth, value: shares)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 20, style: .continuous))
    }

    private var keyRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("API key")
                .font(.headline)
            HStack(spacing: 12) {
                Image(systemName: "key.horizontal.fill")
                    .foregroundStyle(.indigo)
                    .accessibilityHidden(true)
                Text(apiKey)
                    .font(.system(.callout, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .environment(\.layoutDirection, .leftToRight)
                Spacer(minLength: 0)
                CopyFeedbackButton(value: apiKey, title: "Copy API Key")
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
            }
            .padding(.leading, 16)
            .padding(.trailing, 8)
            .padding(.vertical, 8)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 14, style: .continuous))
        }
    }

    private var snippetCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Request")
                    .font(.headline)
                Spacer()
                CopyFeedbackButton(value: snippet)
                    .buttonStyle(.borderless)
                    .fixedSize()
            }
            Text(snippet)
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(.white.opacity(0.9))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(Color(white: 0.13), in: .rect(cornerRadius: 14, style: .continuous))
                .environment(\.layoutDirection, .leftToRight)
        }
    }
}

#Preview {
    CopyFeedbackButtonDemo()
}
