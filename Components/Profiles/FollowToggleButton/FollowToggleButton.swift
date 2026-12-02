// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A follow button that shows a spinner while the change is saved, then settles as Following.
///
/// A tap on Follow runs ``action`` with `true` and shows a spinner until it returns; the button
/// then morphs into a quieter, narrower Following with a checkmark. A tap on Following asks to
/// unfollow first, then runs ``action`` with `false`. When ``action`` throws, the button goes
/// back to the state it had and shakes. Taps while a change is running are ignored. VoiceOver
/// reads the state and announces the result. With Reduce Motion, the states crossfade, without
/// the morph or the shake.
///
/// The ``FollowToggleButtonVariant/badge`` variant is a small round plus to place on an avatar,
/// with `overlay(alignment: .bottomTrailing)`. Once followed it turns into a checkmark and
/// shrinks away; it shows again when ``isFollowing`` turns `false`.
struct FollowToggleButton: View {
    /// Whether the account is followed. The button sets it when ``action`` succeeds.
    @Binding var isFollowing: Bool
    /// The name of the account, shown in the unfollow confirmation and in what VoiceOver
    /// announces after a change.
    let name: String
    /// A capsule with a title, or a small round badge for an avatar.
    var variant: FollowToggleButtonVariant = .capsule
    /// The title of the button while the account is not followed.
    var followTitle: LocalizedStringResource = "Follow"
    /// The title of the button while the account is followed.
    var followingTitle: LocalizedStringResource = "Following"
    /// The fill of the Follow state and of the badge. The title takes white or black from it.
    var tint: Color = .blue
    /// Saves the change: receives `true` to follow and `false` to unfollow. Throw to keep the
    /// previous state.
    let action: (Bool) async throws -> Void

    @State private var isLoading = false
    @State private var failures = 0
    @State private var showsCheck = false
    @State private var isConfirming = false
    @ScaledMetric(relativeTo: .subheadline) private var height = 34.0
    @ScaledMetric(relativeTo: .caption) private var badgeDiameter = 24.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let maxBadgeDiameter = 34.0

    private var phase: FollowToggleButtonPhase {
        FollowToggleButtonPhase(isFollowing: isFollowing, isLoading: isLoading)
    }

    private var isHidden: Bool {
        variant == .badge && phase == .following && !showsCheck
    }

    var body: some View {
        let animation: Animation = reduceMotion ? .easeInOut(duration: 0.25) : .snappy

        ZStack {
            if !isHidden {
                button
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.01).combined(with: .opacity))
            }
        }
        .animation(animation, value: phase)
        .animation(animation, value: showsCheck)
        .confirmationDialog(Text("Unfollow \(name)?"), isPresented: $isConfirming, titleVisibility: .visible) {
            Button("Unfollow", role: .destructive, action: start)
        }
    }

    private var button: some View {
        let shakes = !reduceMotion

        return Button(action: tap) {
            switch variant {
            case .capsule:
                capsule
            case .badge:
                badge
            }
        }
        .buttonStyle(.plain)
        .keyframeAnimator(initialValue: 0.0, trigger: failures) { content, offset in
            content.offset(x: shakes ? offset : 0)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-8, duration: 0.06)
                CubicKeyframe(7, duration: 0.08)
                CubicKeyframe(-4, duration: 0.08)
                CubicKeyframe(2, duration: 0.07)
                CubicKeyframe(0, duration: 0.06)
            }
        }
        .accessibilityLabel(Text(phase.showsFollowing ? followingTitle : followTitle))
        .accessibilityValue(isLoading ? Text("Saving") : Text(verbatim: ""))
    }

    @ViewBuilder
    private var capsule: some View {
        let following = phase.showsFollowing

        if reduceMotion {
            ZStack {
                capsuleLook(following: following)
                    .id(following)
                    .transition(.opacity)
            }
        } else {
            capsuleLook(following: following)
        }
    }

    private func capsuleLook(following: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: following ? "checkmark" : "plus")
                .imageScale(.small)
                .accessibilityHidden(true)
            Text(following ? followingTitle : followTitle)
        }
        .fixedSize()
        .font(following ? .footnote.weight(.semibold) : .subheadline.bold())
        .foregroundStyle(following ? AnyShapeStyle(.primary) : AnyShapeStyle(FollowToggleButtonContrastingForeground(background: tint)))
        .padding(.horizontal, following ? 12 : 22)
        .frame(minHeight: height)
        .opacity(isLoading ? 0 : 1)
        .overlay {
            if isLoading {
                ProgressView()
                    .controlSize(.small)
                    .tint(following ? AnyShapeStyle(.primary) : AnyShapeStyle(FollowToggleButtonContrastingForeground(background: tint)))
            }
        }
        .background {
            ZStack {
                Capsule().fill(.fill.secondary)
                Capsule().fill(tint).opacity(following ? 0 : 1)
            }
        }
        .padding(.vertical, 5)
        .contentShape(.rect)
        .padding(.vertical, -5)
    }

    private var badge: some View {
        let diameter = min(badgeDiameter, maxBadgeDiameter)

        return ZStack {
            Circle()
                .fill(showsCheck ? Color.green : tint)
                .overlay {
                    Circle().strokeBorder(.background, lineWidth: diameter / 12)
                }

            if isLoading {
                ProgressView()
                    .controlSize(.mini)
                    .tint(FollowToggleButtonContrastingForeground(background: tint))
            } else {
                Image(systemName: showsCheck ? "checkmark" : "plus")
                    .font(.system(size: diameter * 0.5, weight: .bold))
                    .foregroundStyle(FollowToggleButtonContrastingForeground(background: showsCheck ? .green : tint))
                    .contentTransition(.symbolEffect(.replace))
            }
        }
        .frame(width: diameter, height: diameter)
        .padding(10)
        .contentShape(.circle)
        .padding(-10)
    }

    private func tap() {
        guard phase.acceptsTap(on: variant) else { return }
        if phase.asksToConfirm {
            isConfirming = true
        } else {
            start()
        }
    }

    private func start() {
        guard let loading = phase.afterTap else { return }
        let wasFollowing = loading.showsFollowing
        isLoading = true
        Task {
            let succeeded: Bool
            do {
                try await action(!wasFollowing)
                succeeded = true
            } catch {
                succeeded = false
            }
            isLoading = false
            if let value = loading.isFollowing(afterSucceeded: succeeded) {
                isFollowing = value
            }
            if succeeded {
                announce(wasFollowing ? "You unfollowed \(name)" : "You follow \(name)")
                await flashCheck(after: wasFollowing)
            } else {
                failures += 1
                announce(wasFollowing ? "Could not unfollow \(name). Try again." : "Could not follow \(name). Try again.")
            }
        }
    }

    private func flashCheck(after wasFollowing: Bool) async {
        guard variant == .badge, !wasFollowing else { return }
        showsCheck = true
        try? await Task.sleep(for: .seconds(0.8))
        showsCheck = false
    }

    private func announce(_ message: LocalizedStringResource) {
        AccessibilityNotification.Announcement(String(localized: message)).post()
    }
}

/// How a ``FollowToggleButton`` looks.
nonisolated enum FollowToggleButtonVariant: Hashable {
    /// A capsule with a title: Follow, filled with the tint, or Following, quieter and narrower.
    case capsule
    /// A small round plus to place on an avatar, which hides once the account is followed.
    case badge
}

/// Where a ``FollowToggleButton`` stands, and where a tap or a finished request takes it.
nonisolated enum FollowToggleButtonPhase: Equatable {
    /// The account is not followed.
    case notFollowing
    /// The account is followed.
    case following
    /// A change is being saved, from the state it had before.
    case loading(wasFollowing: Bool)

    /// The phase of a button, from its binding and whether a change is running.
    init(isFollowing: Bool, isLoading: Bool) {
        if isLoading {
            self = .loading(wasFollowing: isFollowing)
        } else {
            self = isFollowing ? .following : .notFollowing
        }
    }

    /// Whether the button looks followed: a load keeps the look of the state before it.
    var showsFollowing: Bool {
        switch self {
        case .notFollowing: false
        case .following: true
        case .loading(let wasFollowing): wasFollowing
        }
    }

    /// Whether a tap asks before it runs, which only unfollowing does.
    var asksToConfirm: Bool {
        self == .following
    }

    /// The load a tap starts, or `nil` while another one runs.
    var afterTap: Self? {
        switch self {
        case .notFollowing: .loading(wasFollowing: false)
        case .following: .loading(wasFollowing: true)
        case .loading: nil
        }
    }

    /// The value a finished load writes to the binding: the other state when it succeeded, and
    /// `nil` when it failed, which leaves the binding as it is, even if another button sharing it
    /// changed it meanwhile.
    func isFollowing(afterSucceeded succeeded: Bool) -> Bool? {
        guard succeeded, case .loading(let wasFollowing) = self else { return nil }
        return !wasFollowing
    }

    /// Whether a tap on `variant` does anything: the badge has no unfollow, also while it still
    /// shows its checkmark.
    func acceptsTap(on variant: FollowToggleButtonVariant) -> Bool {
        !(variant == .badge && self == .following)
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct FollowToggleButtonContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct FollowToggleButtonDemo: View {
    private struct Account: Identifiable {
        let id: String
        let detail: String
        let color: Color
    }

    private enum DemoError: Error {
        case offline
    }

    private let accounts = [
        Account(id: "Maya Lindqvist", detail: "Illustrator · 12k", color: .orange),
        Account(id: "Theo Brandt", detail: "Followed by Ana", color: .teal),
        Account(id: "Priya Raman", detail: "Runner · new here", color: .purple),
        Account(id: "Jonas Weller", detail: "Gardener · 4k", color: .green),
    ]

    @State private var followed: Set<String> = []
    @State private var followsHost = false
    @State private var failsNextRequest = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    avatar("Lena Okafor", color: .pink, size: 88)
                        .overlay(alignment: .bottomTrailing) {
                            FollowToggleButton(isFollowing: $followsHost, name: "Lena Okafor", variant: .badge, tint: .pink) { _ in
                                try await save()
                            }
                        }

                    Text(verbatim: "Lena Okafor")
                        .font(.title3.bold())

                    Text("Live now · 2.4k watching")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    FollowToggleButton(isFollowing: $followsHost, name: "Lena Okafor", tint: .pink) { _ in
                        try await save()
                    }
                    .padding(.top, 4)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .listRowBackground(Color.clear)
            }

            Section("Suggested for you") {
                ForEach(accounts) { account in
                    row(account)
                }
            }

            Section {
                Toggle(isOn: $failsNextRequest) {
                    Text("Fail the next request")
                }
            } footer: {
                Text("Turn it on to see a request fail and the button shake.")
            }
        }
        .backgroundStyle(Color(.systemGroupedBackground))
    }

    private func row(_ account: Account) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 12))

        return layout {
            avatar(account.id, color: account.color, size: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: account.id)
                    .font(.subheadline.weight(.semibold))
                Text(verbatim: account.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            }

            Spacer(minLength: 8)

            FollowToggleButton(isFollowing: following(account.id), name: account.id) { _ in
                try await save()
            }
        }
    }

    private func avatar(_ name: String, color: Color, size: CGFloat) -> some View {
        let initials = name.split(separator: " ").compactMap(\.first).map(String.init).joined()

        return Text(verbatim: initials)
            .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: .circle)
            .accessibilityHidden(true)
    }

    private func following(_ id: String) -> Binding<Bool> {
        Binding {
            followed.contains(id)
        } set: { isOn in
            if isOn {
                followed.insert(id)
            } else {
                followed.remove(id)
            }
        }
    }

    private func save() async throws {
        try await Task.sleep(for: .seconds(0.8))
        if failsNextRequest {
            failsNextRequest = false
            throw DemoError.offline
        }
    }
}

#Preview {
    FollowToggleButtonDemo()
}
