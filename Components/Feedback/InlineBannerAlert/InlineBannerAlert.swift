// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// The kind of news an ``InlineBannerAlert`` brings, which picks its symbol and its colors.
nonisolated enum InlineBannerAlertTone: String, CaseIterable, Sendable {
    case info, success, warning, error

    /// The name VoiceOver reads before the title.
    var title: LocalizedStringResource {
        switch self {
        case .info: "Info"
        case .success: "Success"
        case .warning: "Warning"
        case .error: "Error"
        }
    }

    /// The SF Symbol at the leading edge of the banner.
    var systemImage: String {
        switch self {
        case .info: "info.circle.fill"
        case .success: "checkmark.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .error: "xmark.octagon.fill"
        }
    }

    /// The color of the symbol, the background tint and the border. Text never takes it.
    var color: Color {
        switch self {
        case .info: .blue
        case .success: .green
        case .warning: .orange
        case .error: .red
        }
    }
}

nonisolated enum InlineBannerAlertLogic {
    /// How long a banner waits before it dismisses itself: `nil` to stay, doubled while VoiceOver is on.
    static func dismissDelay(_ duration: Duration?, voiceOverEnabled: Bool) -> Duration? {
        guard let duration, duration > .zero else { return nil }
        return voiceOverEnabled ? duration * 2 : duration
    }
}

/// A banner that sits in the layout, above the content it is about, and pushes that content down.
///
/// The tone picks the symbol, a light tint and a border, while the text stays in the primary and
/// secondary styles so it reads in light and dark mode. Closing it, or letting `dismissAfter` run
/// out, collapses its height and fades it, and the views below move up. With Reduce Motion on it
/// only fades, then leaves its place at once.
///
/// VoiceOver reads the symbol, the title and the message as one element that starts with the name
/// of the tone, and keeps the action and the close button as their own buttons.
///
/// Show it again by setting `isPresented` to `true` inside `withAnimation`: the content makes room
/// for it first, then it fades in, so the content never slides over it.
struct InlineBannerAlert: View {
    /// The kind of news, which picks the symbol and the colors.
    let tone: InlineBannerAlertTone
    /// The first line, in semibold.
    let title: LocalizedStringResource
    /// The text under the title, in the secondary style. `nil` leaves only the title.
    var message: LocalizedStringResource?
    /// Whether the banner is in the layout. The banner sets it to `false` when it is closed or times out.
    @Binding var isPresented: Bool
    /// Whether the banner has a close button at its trailing edge.
    var showsCloseButton = true
    /// How long the banner stays before it dismisses itself, or `nil` to stay until it is closed.
    /// Doubled while VoiceOver is on.
    var dismissAfter: Duration?
    /// Whether tapping the action also dismisses the banner, as a Retry that fixes the problem would.
    var dismissesOnAction = false
    /// The label of the button under the message. The button shows only with an `action`.
    var actionTitle: LocalizedStringResource?
    /// Runs when the action button is tapped. The banner stays unless `dismissesOnAction` is `true`.
    var action: (() -> Void)?

    @State private var isFading = false
    @ScaledMetric(relativeTo: .body) private var symbolWidth = 24
    @ScaledMetric(relativeTo: .footnote) private var closeSize = 18
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    private let spacing: CGFloat = 12

    var body: some View {
        if isPresented {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: spacing) {
                    HStack(alignment: .firstTextBaseline, spacing: spacing) {
                        Image(systemName: tone.systemImage)
                            .font(.body)
                            .foregroundStyle(tone.color)
                            .frame(width: symbolWidth)
                            .accessibilityLabel(Text(tone.title))

                        VStack(alignment: .leading, spacing: 3) {
                            Text(title)
                                .font(.subheadline.weight(.semibold))

                            if let message {
                                Text(message)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityElement(children: .combine)

                    if showsCloseButton {
                        Button(action: dismiss) {
                            Image(systemName: "xmark")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: closeSize, height: closeSize)
                                .padding(13)
                                .contentShape(.rect)
                                .padding(-13)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Close"))
                    }
                }

                if let actionTitle, let action {
                    Button {
                        action()
                        if dismissesOnAction { dismiss() }
                    } label: {
                        Text(actionTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, spacing)
                            .padding(.vertical, 6)
                            .background(tone.color.opacity(0.2), in: .capsule)
                            .padding(7)
                            .contentShape(.rect)
                            .padding(-7)
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, symbolWidth + spacing)
                }
            }
            .padding(14)
            .background(tone.color.opacity(0.12), in: .rect(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(tone.color.opacity(0.45), lineWidth: 1)
            }
            .opacity(isFading ? 0 : 1)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .opacity.animation(.easeOut(duration: 0.25).delay(0.2)),
                removal: AnyTransition(InlineBannerAlertCollapseTransition())
            ))
            .task { await dismissWhenTimeRunsOut() }
        }
    }

    private func dismissWhenTimeRunsOut() async {
        guard let delay = InlineBannerAlertLogic.dismissDelay(dismissAfter, voiceOverEnabled: voiceOverEnabled) else { return }
        try? await Task.sleep(for: delay)
        guard !Task.isCancelled else { return }
        dismiss()
    }

    private func dismiss() {
        guard isPresented, !isFading else { return }
        guard reduceMotion else {
            withAnimation(.snappy(duration: 0.35)) { isPresented = false }
            return
        }
        withAnimation(.easeOut(duration: 0.25)) {
            isFading = true
        } completion: {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                isPresented = false
                isFading = false
            }
        }
    }
}

private struct InlineBannerAlertCollapseTransition: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .clipShape(InlineBannerAlertCollapseShape(visibleFraction: phase.isIdentity ? 1 : 0))
            .opacity(phase.isIdentity ? 1 : 0)
    }
}

nonisolated private struct InlineBannerAlertCollapseShape: Shape {
    var visibleFraction: Double

    var animatableData: Double {
        get { visibleFraction }
        set { visibleFraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * visibleFraction))
    }
}

// MARK: - Demo

struct InlineBannerAlertDemo: View {
    @State private var showsInfo = true
    @State private var showsSuccess = true
    @State private var showsWarning = true
    @State private var showsError = true
    @State private var hasFreedSpace = false
    @State private var hasSynced = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var showsEveryBanner: Bool {
        showsInfo && showsSuccess && showsWarning && showsError
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    InlineBannerAlert(
                        tone: .info,
                        title: "Passkeys are here",
                        message: "Sign in with Face ID instead of a password.",
                        isPresented: $showsInfo
                    )

                    InlineBannerAlert(
                        tone: .success,
                        title: "Profile photo updated",
                        isPresented: $showsSuccess,
                        dismissAfter: .seconds(6)
                    )

                    InlineBannerAlert(
                        tone: .warning,
                        title: "Storage almost full",
                        message: "Old backups take up most of your space.",
                        isPresented: $showsWarning,
                        dismissesOnAction: true,
                        actionTitle: "Free Up Space"
                    ) {
                        hasFreedSpace = true
                    }

                    InlineBannerAlert(
                        tone: .error,
                        title: "Sync failed",
                        message: "Check your connection and try again.",
                        isPresented: $showsError,
                        dismissesOnAction: true,
                        actionTitle: "Retry"
                    ) {
                        hasSynced = true
                    }

                    settings
                        .padding(.top, 8)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Account")
            .toolbar {
                Button("Show Alerts", systemImage: "arrow.counterclockwise") {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.35)) {
                        showsInfo = true
                        showsSuccess = true
                        showsWarning = true
                        showsError = true
                    }
                    hasFreedSpace = false
                    hasSynced = false
                }
                .disabled(showsEveryBanner)
            }
        }
    }

    private var settings: some View {
        VStack(spacing: 20) {
            InlineBannerAlertDemoSection(title: "Profile") {
                LabeledContent("Name", value: "Sam Rivera")
                Divider()
                LabeledContent("Email", value: "sam@example.com")
            }

            InlineBannerAlertDemoSection(title: "Storage") {
                LabeledContent("Used") {
                    Text(hasFreedSpace ? "6.1 of 10 GB" : "9.4 of 10 GB")
                }
                ProgressView(value: hasFreedSpace ? 0.61 : 0.94)
                    .tint(hasFreedSpace ? .blue : .orange)
            }

            InlineBannerAlertDemoSection(title: "Sync") {
                LabeledContent("Last synced") {
                    Text(hasSynced ? "Just now" : "2 days ago")
                }
                Divider()
                LabeledContent("Devices", value: "3")
            }
        }
    }
}

private struct InlineBannerAlertDemoSection<Content: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.leading, 16)

            VStack(spacing: 12) {
                content
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 14))
        }
    }
}

#Preview {
    InlineBannerAlertDemo()
}
