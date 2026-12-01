// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// The composer of an assistant chat, with attachments, a mode and a button that sends or stops.
///
/// The field grows with its text up to five lines. The plus button opens ``attachMenu``, whose
/// buttons add to ``attachments``, shown as chips above the field that can be removed. The capsule
/// picks one of ``modes``. The trailing button is a microphone while the composer is empty, a send
/// arrow once it has text or an attachment, and a stop square while an answer streams; VoiceOver
/// reads each state. Sending empties the composer and locks it until ``onSubmit`` returns or stop is
/// tapped. With an accessibility text size the plus, the mode and the trailing button go under the
/// field. With Reduce Motion the button changes without animating.
struct PromptComposerBar<AttachMenu: View>: View {
    /// The draft in the field. The bar empties it on send.
    @Binding var text: String
    /// The items shown as chips above the field. Each chip removes its item, and the bar empties
    /// the list on send.
    @Binding var attachments: [PromptComposerBarAttachment]
    /// The mode the capsule shows, one of ``modes``.
    @Binding var mode: PromptComposerBarMode
    /// The modes the capsule offers. With fewer than two the capsule is hidden.
    var modes: [PromptComposerBarMode]
    /// The text of the empty field, also its VoiceOver label.
    var prompt: LocalizedStringResource = "Ask anything"
    /// The fill of the send and stop button. Its symbol takes white or black from it.
    var tint: Color = .blue
    /// Called when the microphone is tapped. Without it the empty composer shows a disabled send
    /// arrow instead of the microphone.
    var onDictate: (() -> Void)? = nil
    /// Called with the trimmed text and the attachments when they are sent.
    ///
    /// The bar stays locked, with a stop button, until it returns. Stop cancels its task and
    /// unlocks the bar at once, so the closure should end when `Task.isCancelled` turns true.
    var onSubmit: @MainActor (String, [PromptComposerBarAttachment]) async -> Void
    /// The buttons of the plus menu. They add to ``attachments``.
    @ViewBuilder var attachMenu: AttachMenu

    @State private var isStreaming = false
    @State private var submission: Task<Void, Never>?
    @State private var submissionCount = 0
    @FocusState private var isFocused: Bool
    @ScaledMetric(relativeTo: .body) private var buttonSize = 34.0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let touchSize: CGFloat = 44
    private let spacing: CGFloat = 8

    private var action: PromptComposerBarAction {
        PromptComposerBarLogic.action(
            text: text, attachmentCount: attachments.count, isStreaming: isStreaming, canDictate: onDictate != nil
        )
    }

    private var canSend: Bool {
        PromptComposerBarLogic.canSend(text: text, attachmentCount: attachments.count, isStreaming: isStreaming)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            if !attachments.isEmpty {
                chips
            }

            if dynamicTypeSize.isAccessibilitySize {
                field
                HStack(spacing: spacing) {
                    plusMenu
                    modeMenu
                    Spacer(minLength: 0)
                    trailingButton
                }
            } else {
                HStack(alignment: .bottom, spacing: spacing) {
                    plusMenu
                    HStack(alignment: .bottom, spacing: 4) {
                        field
                        modeMenu
                        trailingButton
                    }
                    .padding(.trailing, 4)
                    .background(.fill.tertiary, in: .rect(cornerRadius: touchSize / 2))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, spacing)
        .animation(reduceMotion ? nil : .snappy, value: attachments)
        .animation(reduceMotion ? nil : .snappy, value: action)
    }

    private var field: some View {
        TextField(text: $text, prompt: Text(prompt), axis: .vertical) {
            Text(prompt)
        }
        .lineLimit(1...5)
        .focused($isFocused)
        .accessibilityLabel(Text(prompt))
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .frame(minHeight: touchSize)
        .background {
            Color.clear
                .contentShape(.rect)
                .onTapGesture { isFocused = true }
                .accessibilityHidden(true)
        }
        .disabled(isStreaming)
        .background(.fill.tertiary.opacity(dynamicTypeSize.isAccessibilitySize ? 1 : 0), in: .rect(cornerRadius: touchSize / 2))
    }

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: spacing) {
                ForEach(attachments) { attachment in
                    chip(attachment)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                }
            }
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(.trailing, for: .initialOffset)
        .defaultScrollAnchor(.trailing, for: .sizeChanges)
        .frame(minHeight: touchSize)
    }

    private func chip(_ attachment: PromptComposerBarAttachment) -> some View {
        HStack(spacing: 6) {
            Image(systemName: attachment.systemImage)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Text(attachment.name)
                .lineLimit(1)

            Button {
                attachments.removeAll { $0.id == attachment.id }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
                    .frame(minWidth: touchSize, minHeight: touchSize)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(isStreaming)
            .accessibilityLabel(Text("Remove \(attachment.name)"))
        }
        .font(.subheadline)
        .padding(.leading, 12)
        .background(.fill.tertiary, in: .capsule)
    }

    private var plusMenu: some View {
        Menu {
            attachMenu
        } label: {
            Label("Attach", systemImage: "plus")
                .labelStyle(.iconOnly)
                .font(.body.weight(.semibold))
                .frame(width: buttonSize, height: buttonSize)
                .background(.fill.tertiary, in: .circle)
                .frame(minWidth: touchSize, minHeight: touchSize)
                .contentShape(.rect)
        }
        .foregroundStyle(.primary)
        .opacity(isStreaming ? 0.4 : 1)
        .disabled(isStreaming)
    }

    @ViewBuilder
    private var modeMenu: some View {
        if modes.count > 1 {
            Menu {
                Picker(selection: $mode) {
                    ForEach(modes) { mode in
                        Label {
                            Text(mode.title)
                        } icon: {
                            Image(systemName: mode.systemImage)
                        }
                        .tag(mode)
                    }
                } label: {
                    Text("Mode")
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: mode.systemImage)
                    Text(mode.title)
                }
                .font(.footnote.weight(.medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.background.secondary, in: .capsule)
                .frame(minHeight: touchSize)
                .contentShape(.rect)
            }
            .foregroundStyle(.primary)
            .accessibilityLabel("Mode")
            .accessibilityValue(Text(mode.title))
        }
    }

    private var trailingButton: some View {
        let isFilled = action != .dictate

        return Button(action: tapTrailing) {
            Image(systemName: action.systemImage)
                .font(.body.weight(.bold))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(isFilled ? AnyShapeStyle(PromptComposerBarContrastingForeground(background: tint)) : AnyShapeStyle(.primary))
                .frame(width: buttonSize, height: buttonSize)
                .background(isFilled ? tint : .clear, in: .circle)
                .frame(minWidth: touchSize, minHeight: touchSize)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(action == .send && !canSend ? 0.4 : 1)
        .disabled(action == .send && !canSend)
        .accessibilityLabel(Text(action.title))
    }

    private func tapTrailing() {
        switch action {
        case .dictate:
            onDictate?()
        case .send:
            submit()
        case .stop:
            submission?.cancel()
            submission = nil
            isStreaming = false
        }
    }

    private func submit() {
        guard canSend else { return }
        let sentText = PromptComposerBarLogic.trimmed(text)
        let sentAttachments = attachments
        isStreaming = true
        isFocused = false
        text = ""
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { attachments = [] }
        submissionCount += 1
        let token = submissionCount
        submission = Task {
            await onSubmit(sentText, sentAttachments)
            guard token == submissionCount else { return }
            submission = nil
            isStreaming = false
        }
    }
}

/// An item attached to a ``PromptComposerBar``, shown as a chip with a symbol and a name.
nonisolated struct PromptComposerBarAttachment: Identifiable, Equatable, Sendable {
    /// The identity of the item.
    var id = UUID()
    /// The name on the chip, like a file name.
    var name: String
    /// The SF Symbol on the chip.
    var systemImage: String
}

/// A mode a ``PromptComposerBar`` offers in its capsule, told apart by its ``id``.
nonisolated struct PromptComposerBarMode: Identifiable, Hashable, Sendable {
    /// The identity of the mode.
    var id: String
    /// The name on the capsule and in its menu.
    var title: LocalizedStringResource
    /// The SF Symbol before the name.
    var systemImage: String

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// What the trailing button of a ``PromptComposerBar`` does.
nonisolated enum PromptComposerBarAction: Equatable {
    /// Starts dictation: the composer is empty.
    case dictate
    /// Sends the text and the attachments.
    case send
    /// Stops the answer that is streaming.
    case stop

    /// The VoiceOver label of the button.
    var title: LocalizedStringResource {
        switch self {
        case .dictate: "Dictate"
        case .send: "Send"
        case .stop: "Stop answer"
        }
    }

    /// The SF Symbol of the button.
    var systemImage: String {
        switch self {
        case .dictate: "mic.fill"
        case .send: "arrow.up"
        case .stop: "stop.fill"
        }
    }
}

/// The rules of a ``PromptComposerBar`` that do not need a view.
nonisolated enum PromptComposerBarLogic {
    /// The text as it is sent: without surrounding spaces and new lines.
    static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Whether there is something to send and nothing streaming.
    static func canSend(text: String, attachmentCount: Int, isStreaming: Bool) -> Bool {
        !isStreaming && (!trimmed(text).isEmpty || attachmentCount > 0)
    }

    /// What the trailing button does: stop while streaming, send when there is something to send,
    /// and dictate when the composer is empty and dictation is available.
    static func action(text: String, attachmentCount: Int, isStreaming: Bool, canDictate: Bool) -> PromptComposerBarAction {
        if isStreaming {
            return .stop
        }
        if canSend(text: text, attachmentCount: attachmentCount, isStreaming: false) {
            return .send
        }
        return canDictate ? .dictate : .send
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct PromptComposerBarContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

private struct PromptComposerBarDemoMessage: Identifiable {
    let id = UUID()
    let isUser: Bool
    var text: String
    var attachments: [PromptComposerBarAttachment] = []
}

struct PromptComposerBarDemo: View {
    private static let modes = [
        PromptComposerBarMode(id: "quick", title: "Quick", systemImage: "bolt"),
        PromptComposerBarMode(id: "think", title: "Think", systemImage: "lightbulb"),
        PromptComposerBarMode(id: "research", title: "Research", systemImage: "magnifyingglass"),
    ]
    private let answer = """
        Here is a calm three day plan. Day one: arrive early, walk the old harbour and have \
        dinner by the water. Day two: rent bikes and follow the coast path to the lighthouse, \
        with a picnic on the way. Day three: a slow morning market, then one last swim before \
        the train home.
        """

    @State private var draft = ""
    @State private var attachments = [PromptComposerBarAttachment(name: "Packing list.pdf", systemImage: "doc")]
    @State private var mode = modes[0]
    @State private var messages = [
        PromptComposerBarDemoMessage(isUser: true, text: "What should I pack for a weekend by the sea in spring?"),
        PromptComposerBarDemoMessage(isUser: false, text: "Layers: a light jacket, a warm sweater for the evenings, comfortable shoes for walking and something for a swim if you are brave."),
        PromptComposerBarDemoMessage(isUser: true, text: "Can you help me plan a short trip?"),
        PromptComposerBarDemoMessage(isUser: false, text: "Of course. Tell me where you want to go and what you enjoy."),
    ]

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                ForEach(messages) { message in
                    bubble(message)
                }
            }
            .padding()
        }
        .defaultScrollAnchor(.bottom)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PromptComposerBar(
                text: $draft,
                attachments: $attachments,
                mode: $mode,
                modes: Self.modes,
                onDictate: { draft = "plan three days by the sea" },
                onSubmit: stream
            ) {
                Button("Photo", systemImage: "photo") {
                    attachments.append(.init(name: "Beach.heic", systemImage: "photo"))
                }
                Button("File", systemImage: "doc") {
                    attachments.append(.init(name: "Train times.pdf", systemImage: "doc"))
                }
                Button("Link", systemImage: "link") {
                    attachments.append(.init(name: "coast-path.example", systemImage: "link"))
                }
            }
            .background(.bar)
        }
    }

    private func bubble(_ message: PromptComposerBarDemoMessage) -> some View {
        VStack(alignment: message.isUser ? .trailing : .leading, spacing: 6) {
            ForEach(message.attachments) { attachment in
                Label(attachment.name, systemImage: "paperclip")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !message.text.isEmpty {
                Text(message.text)
                    .padding(.horizontal, message.isUser ? 14 : 0)
                    .padding(.vertical, message.isUser ? 9 : 0)
                    .background(message.isUser ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 18))
            }
        }
        .frame(maxWidth: .infinity, alignment: message.isUser ? .trailing : .leading)
        .padding(message.isUser ? .leading : .trailing, message.isUser ? 48 : 0)
    }

    private func stream(_ text: String, _ sent: [PromptComposerBarAttachment]) async {
        messages.append(.init(isUser: true, text: text, attachments: sent))
        messages.append(.init(isUser: false, text: ""))
        let index = messages.count - 1
        for word in answer.split(separator: " ") {
            do {
                try await Task.sleep(for: .seconds(0.09))
            } catch {
                return
            }
            messages[index].text += (messages[index].text.isEmpty ? "" : " ") + word
        }
    }
}

#Preview {
    PromptComposerBarDemo()
}
