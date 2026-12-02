// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A button of the card that ``alertDialogCard(isPresented:title:message:systemImage:dismissesOnBackdropTap:buttons:)`` shows.
struct AlertDialogCardButton {
    /// The text on the button.
    let title: LocalizedStringResource
    /// `.cancel` for the button the backdrop tap and the escape gesture run, `.destructive` to draw it in red, or `nil`.
    var role: ButtonRole?
    /// Runs when the button is tapped, after the dialog starts to hide.
    var action: () -> Void

    /// Creates a button for an alert dialog card.
    ///
    /// - Parameters:
    ///   - title: The text on the button.
    ///   - role: `.cancel`, `.destructive` or `nil`.
    ///   - action: Runs when the button is tapped, after the dialog starts to hide.
    init(_ title: LocalizedStringResource, role: ButtonRole? = nil, action: @escaping () -> Void = {}) {
        self.title = title
        self.role = role
        self.action = action
    }
}

nonisolated enum AlertDialogCardLogic {
    /// The button that cancels the dialog: the one with the cancel role, if any.
    static func cancelIndex(in roles: [ButtonRole?]) -> Int? {
        roles.firstIndex { $0 == .cancel }
    }

    /// The order the buttons are drawn in: the cancel button leads side by side and goes last when stacked.
    static func order(of roles: [ButtonRole?], stacked: Bool) -> [Int] {
        let indices = Array(roles.indices)
        guard let cancel = cancelIndex(in: roles) else { return indices }
        let others = indices.filter { $0 != cancel }
        return stacked ? others + [cancel] : [cancel] + others
    }
}

extension View {
    /// Shows a card in the middle of a dimmed screen with a symbol, a title, a message and its buttons.
    ///
    /// Apply it to the root of the screen, so the backdrop covers all of it. The card
    /// springs in and fades out; with Reduce Motion on, it only fades. Tapping the
    /// backdrop or the escape gesture of VoiceOver runs the button with the `.cancel`
    /// role, or just closes the dialog when there is none. VoiceOver stays inside the
    /// card while it shows. With accessibility text sizes the buttons stack, the cancel
    /// one last, and the card scrolls when it is taller than the screen.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the dialog shows. Every button, the backdrop tap and the escape gesture set it back to `false`.
    ///   - title: The headline of the card, where VoiceOver lands when it appears.
    ///   - message: The text under the title, or `nil` for none.
    ///   - systemImage: The name of an SF Symbol drawn above the title, or `nil` for none. It is red when a button is destructive, and takes the tint otherwise.
    ///   - dismissesOnBackdropTap: Whether a tap on the dimmed backdrop cancels the dialog. Set it to `false` to force a choice; the escape gesture still cancels.
    ///   - buttons: One or two buttons. Side by side the cancel one leads.
    func alertDialogCard(
        isPresented: Binding<Bool>,
        title: LocalizedStringResource,
        message: LocalizedStringResource? = nil,
        systemImage: String? = nil,
        dismissesOnBackdropTap: Bool = true,
        buttons: [AlertDialogCardButton]
    ) -> some View {
        modifier(AlertDialogCardModifier(
            isPresented: isPresented,
            title: title,
            message: message,
            systemImage: systemImage,
            dismissesOnBackdropTap: dismissesOnBackdropTap,
            buttons: buttons
        ))
    }
}

private struct AlertDialogCardModifier: ViewModifier {
    @Binding var isPresented: Bool
    let title: LocalizedStringResource
    let message: LocalizedStringResource?
    let systemImage: String?
    let dismissesOnBackdropTap: Bool
    let buttons: [AlertDialogCardButton]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(isPresented)
            .overlay {
                ZStack {
                    if isPresented {
                        Color.black.opacity(0.4)
                            .ignoresSafeArea()
                            .onTapGesture {
                                if dismissesOnBackdropTap { cancel() }
                            }
                            .accessibilityHidden(true)
                            .transition(.opacity)

                        AlertDialogCardPanel(
                            title: title,
                            message: message,
                            systemImage: systemImage,
                            buttons: buttons,
                            run: run,
                            cancel: cancel
                        )
                        .padding(24)
                        .zIndex(1)
                        .transition(.asymmetric(
                            insertion: reduceMotion ? .opacity : .scale(scale: 0.85).combined(with: .opacity),
                            removal: .opacity
                        ))
                    }
                }
                .animation(animation, value: isPresented)
            }
    }

    private var animation: Animation {
        if reduceMotion { return .easeInOut(duration: 0.2) }
        return isPresented ? .spring(duration: 0.4, bounce: 0.3) : .easeOut(duration: 0.2)
    }

    private func run(_ button: AlertDialogCardButton) {
        guard isPresented else { return }
        isPresented = false
        button.action()
    }

    private func cancel() {
        guard isPresented else { return }
        isPresented = false
        if let index = AlertDialogCardLogic.cancelIndex(in: buttons.map(\.role)) {
            buttons[index].action()
        }
    }
}

private struct AlertDialogCardPanel: View {
    let title: LocalizedStringResource
    let message: LocalizedStringResource?
    let systemImage: String?
    let buttons: [AlertDialogCardButton]
    let run: (AlertDialogCardButton) -> Void
    let cancel: () -> Void

    private let buttonSpacing: CGFloat = 10
    @ScaledMetric(relativeTo: .body) private var maximumWidth = 300.0
    @AccessibilityFocusState private var isTitleFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }
                .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: maximumWidth)
        .background(.regularMaterial)
        .clipShape(.rect(cornerRadius: 28, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 24, y: 10)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, cancel)
        .onAppear { isTitleFocused = true }
    }

    private var card: some View {
        VStack(spacing: 12) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.largeTitle)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(symbolStyle)
                    .padding(.bottom, 4)
                    .accessibilityHidden(true)
            }

            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)

            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            buttonRow
                .padding(.top, 10)
        }
        .multilineTextAlignment(.center)
        .padding(22)
        .frame(maxWidth: .infinity)
    }

    private var symbolStyle: AnyShapeStyle {
        buttons.contains { $0.role == .destructive } ? AnyShapeStyle(.red) : AnyShapeStyle(.tint)
    }

    @ViewBuilder private var buttonRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: buttonSpacing) { buttonViews(stacked: true) }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: buttonSpacing) { buttonViews(stacked: false) }
                VStack(spacing: buttonSpacing) { buttonViews(stacked: true) }
            }
        }
    }

    private func buttonViews(stacked: Bool) -> some View {
        ForEach(AlertDialogCardLogic.order(of: buttons.map(\.role), stacked: stacked), id: \.self) { index in
            let button = buttons[index]
            if button.role == .cancel {
                label(of: button).buttonStyle(.bordered)
            } else if button.role == .destructive {
                label(of: button).buttonStyle(.borderedProminent).tint(.red)
            } else {
                label(of: button).buttonStyle(.borderedProminent)
            }
        }
    }

    private func label(of button: AlertDialogCardButton) -> some View {
        Button(role: button.role) {
            run(button)
        } label: {
            Text(button.title)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
        }
        .controlSize(.large)
        .buttonBorderShape(.capsule)
    }
}

// MARK: - Demo

struct AlertDialogCardDemo: View {
    @State private var showsSync = false
    @State private var showsReminders = false
    @State private var showsDelete = false
    @State private var choice: LocalizedStringResource = "Nothing chosen yet"
    @ScaledMetric(relativeTo: .body) private var iconWidth = 26.0

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.background.secondary)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 18) {
                    cover

                    VStack(spacing: 4) {
                        Text("Coastal Trail")
                            .font(.title.bold())
                        Text("12 photos · 3 notes")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    VStack(spacing: 0) {
                        row("Sync Status", systemImage: "icloud") { showsSync = true }
                        Divider().padding(.leading, iconWidth + 28)
                        row("Reminders", systemImage: "bell") { showsReminders = true }
                        Divider().padding(.leading, iconWidth + 28)
                        row("Delete Trip", systemImage: "trash", isDestructive: true) { showsDelete = true }
                    }
                    .background(.background.tertiary, in: .rect(cornerRadius: 18, style: .continuous))

                    Label {
                        Text(choice)
                    } icon: {
                        Image(systemName: "hand.tap")
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                }
                .padding(24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(.center, for: .alignment)
        }
        .alertDialogCard(
            isPresented: $showsSync,
            title: "All caught up",
            message: "Your notes were saved to every device a moment ago.",
            systemImage: "checkmark.icloud.fill",
            buttons: [AlertDialogCardButton("OK") { choice = "Sync status: OK" }]
        )
        .alertDialogCard(
            isPresented: $showsReminders,
            title: "Turn on reminders?",
            message: "Get a nudge the evening before each day of the trip.",
            systemImage: "bell.badge.fill",
            buttons: [
                AlertDialogCardButton("Not Now", role: .cancel) { choice = "Reminders stay off" },
                AlertDialogCardButton("Turn On") { choice = "Reminders turned on" },
            ]
        )
        .alertDialogCard(
            isPresented: $showsDelete,
            title: "Delete this trip?",
            message: "Its 12 photos and 3 notes will be removed from this iPhone. This can't be undone.",
            systemImage: "trash.fill",
            dismissesOnBackdropTap: false,
            buttons: [
                AlertDialogCardButton("Cancel", role: .cancel) { choice = "Kept the trip" },
                AlertDialogCardButton("Delete", role: .destructive) { choice = "Trip deleted" },
            ]
        )
        .tint(.indigo)
    }

    private var cover: some View {
        LinearGradient(colors: [.teal, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
            .frame(height: 150)
            .overlay {
                Image(systemName: "mountain.2.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .clipShape(.rect(cornerRadius: 22, style: .continuous))
            .accessibilityHidden(true)
    }

    private func row(
        _ title: LocalizedStringResource,
        systemImage: String,
        isDestructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .frame(width: iconWidth)
                    .foregroundStyle(isDestructive ? AnyShapeStyle(.red) : AnyShapeStyle(.tint))
                Text(title)
                    .foregroundStyle(isDestructive ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    AlertDialogCardDemo()
}
