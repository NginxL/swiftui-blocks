// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// The presence a ``PresenceStatusAvatar`` shows in its dot.
///
/// Each status has its own shape as well as its own color, so they read apart without color.
nonisolated enum PresenceStatusAvatarStatus: String, CaseIterable, Identifiable, Sendable {
    /// A green dot that pulses slowly.
    case online
    /// A yellow crescent.
    case away
    /// A red dot crossed by a bar.
    case busy
    /// A hollow grey ring.
    case offline

    var id: Self { self }

    /// The name of the status, which VoiceOver reads after the name of the person.
    var title: LocalizedStringResource {
        switch self {
        case .online: "Online"
        case .away: "Away"
        case .busy: "Busy"
        case .offline: "Offline"
        }
    }

    /// The color of the dot.
    var color: Color {
        switch self {
        case .online: .green
        case .away: .yellow
        case .busy: .red
        case .offline: .gray
        }
    }

    /// Whether the dot pulses, which it never does with Reduce Motion.
    var pulses: Bool { self == .online }
}

/// The outline a ``PresenceStatusAvatar`` is clipped to.
nonisolated enum PresenceStatusAvatarShape: Sendable {
    /// A circle.
    case circle
    /// A square with continuous rounded corners.
    case roundedSquare
}

nonisolated enum PresenceStatusAvatarLogic {
    static let dotScale: CGFloat = 0.28
    static let ringScale: CGFloat = 0.2
    static let cornerScale: CGFloat = 0.22

    static func dotDiameter(size: CGFloat) -> CGFloat {
        max(size, 0) * dotScale
    }

    static func ringWidth(size: CGFloat) -> CGFloat {
        dotDiameter(size: size) * ringScale
    }

    static func cornerRadius(size: CGFloat, shape: PresenceStatusAvatarShape) -> CGFloat {
        switch shape {
        case .circle: max(size, 0) / 2
        case .roundedSquare: max(size, 0) * cornerScale
        }
    }

    static func dotCenter(size: CGFloat, shape: PresenceStatusAvatarShape) -> CGPoint {
        let side = max(size, 0)
        let corner = cornerRadius(size: side, shape: shape)
        let onOutline = side - corner * (1 - 0.5.squareRoot())
        let inside = side - dotDiameter(size: side) / 2
        let position = min(onOutline, inside)
        return CGPoint(x: position, y: position)
    }
}

/// An avatar with a dot at its bottom trailing corner that shows whether the person is online,
/// away, busy or offline.
///
/// The dot is cut out of the avatar with a transparent ring, so whatever lies behind shows
/// around it on any background. Its size follows ``size``, and it keeps to the corner of a
/// circle or of a rounded square. It follows the trailing edge, so right-to-left puts it at the
/// bottom left. Online
/// pulses slowly, except with Reduce Motion, where a change of status fades instead of popping.
/// VoiceOver reads ``name`` followed by the status.
struct PresenceStatusAvatar<Content: View>: View {
    /// The name of the person, which VoiceOver reads before the status.
    let name: String
    /// The presence the dot shows.
    var status: PresenceStatusAvatarStatus
    /// The width and height of the avatar, in points. The dot and its ring scale with it.
    var size: CGFloat = 56
    /// The outline the avatar is clipped to.
    var shape: PresenceStatusAvatarShape = .circle
    /// What the avatar shows, such as a photo or initials, filled to ``size`` and clipped to
    /// ``shape``.
    @ViewBuilder var content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let side = max(size, 0)
        let dot = PresenceStatusAvatarLogic.dotDiameter(size: side)
        let hole = dot + PresenceStatusAvatarLogic.ringWidth(size: side) * 2
        let center = PresenceStatusAvatarLogic.dotCenter(size: side, shape: shape)

        content()
            .frame(width: side, height: side)
            .clipShape(PresenceStatusAvatarOutline(shape: shape))
            .mask {
                Rectangle()
                    .overlay(alignment: .topLeading) {
                        Circle()
                            .frame(width: hole, height: hole)
                            .offset(x: center.x - hole / 2, y: center.y - hole / 2)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
            }
            .overlay(alignment: .topLeading) {
                indicator
                    .frame(width: dot, height: dot)
                    .offset(x: center.x - dot / 2, y: center.y - dot / 2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityValue(Text(status.title))
    }

    private var indicator: some View {
        ZStack {
            if status.pulses && !reduceMotion {
                PresenceStatusAvatarHalo(color: status.color)
            }

            PresenceStatusAvatarDot(status: status)
                .fill(status.color)
                .id(status)
                .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.25) : .spring(duration: 0.35, bounce: 0.4), value: status)
    }
}

private struct PresenceStatusAvatarHalo: View {
    let color: Color

    var body: some View {
        Circle()
            .fill(color)
            .keyframeAnimator(initialValue: 0.0, repeating: true) { content, progress in
                content
                    .scaleEffect(1 + progress)
                    .opacity(0.45 * (1 - progress))
            } keyframes: { _ in
                CubicKeyframe(1, duration: 1.6)
                LinearKeyframe(1, duration: 0.8)
            }
    }
}

private nonisolated struct PresenceStatusAvatarOutline: Shape {
    var shape: PresenceStatusAvatarShape

    func path(in rect: CGRect) -> Path {
        switch shape {
        case .circle:
            Path(ellipseIn: rect)
        case .roundedSquare:
            Path(
                roundedRect: rect,
                cornerRadius: PresenceStatusAvatarLogic.cornerRadius(size: rect.width, shape: shape),
                style: .continuous
            )
        }
    }
}

private nonisolated struct PresenceStatusAvatarDot: Shape {
    var status: PresenceStatusAvatarStatus

    func path(in rect: CGRect) -> Path {
        let disc = Path(ellipseIn: rect)
        let side = rect.width

        switch status {
        case .online:
            return disc
        case .away:
            let bite = CGRect(x: rect.minX - side * 0.12, y: rect.minY - side * 0.12, width: side * 0.72, height: side * 0.72)
            return disc.subtracting(Path(ellipseIn: bite))
        case .busy:
            let bar = CGRect(x: rect.midX - side * 0.3, y: rect.midY - side * 0.1, width: side * 0.6, height: side * 0.2)
            return disc.subtracting(Path(roundedRect: bar, cornerRadius: side * 0.1))
        case .offline:
            return disc.subtracting(Path(ellipseIn: rect.insetBy(dx: side * 0.22, dy: side * 0.22)))
        }
    }
}

// MARK: - Demo

struct PresenceStatusAvatarDemo: View {
    private struct Contact: Identifiable {
        let id: String
        let status: PresenceStatusAvatarStatus
        var shape: PresenceStatusAvatarShape = .circle
        var symbol: String?
        let colors: [Color]

        var initials: String {
            String(id.split(separator: " ").compactMap(\.first).prefix(2))
        }
    }

    private let contacts = [
        Contact(id: "Ana Torres", status: .online, colors: [.pink, .orange]),
        Contact(id: "Design Team", status: .busy, shape: .roundedSquare, symbol: "paintpalette.fill", colors: [.purple, .indigo]),
        Contact(id: "Ben Okafor", status: .away, colors: [.teal, .blue]),
        Contact(id: "Chloe Park", status: .busy, colors: [.orange, .red]),
        Contact(id: "Launch Crew", status: .online, shape: .roundedSquare, symbol: "paperplane.fill", colors: [.mint, .teal]),
        Contact(id: "Diego Ruiz", status: .offline, colors: [.indigo, .cyan]),
    ]

    private let me = Contact(id: "Sam Carter", status: .online, colors: [.blue, .purple])

    @State private var status = PresenceStatusAvatarStatus.online
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @ScaledMetric(relativeTo: .body) private var rowSize: CGFloat = 44

    var body: some View {
        List {
            Section {
                header
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }

            Section("Team") {
                ForEach(contacts) { contact in
                    HStack(spacing: 14) {
                        PresenceStatusAvatar(name: contact.id, status: contact.status, size: rowSize, shape: contact.shape) {
                            face(of: contact, size: rowSize)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(contact.id)
                                .font(.body.weight(.semibold))
                            Text(contact.status.title)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(contact.id)
                    .accessibilityValue(Text(contact.status.title))
                }
            }
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                let all = PresenceStatusAvatarStatus.allCases
                status = all[((all.firstIndex(of: status) ?? 0) + 1) % all.count]
            }
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            PresenceStatusAvatar(name: me.id, status: status, size: 112) {
                face(of: me, size: 112)
            }

            VStack(spacing: 2) {
                Text(me.id)
                    .font(.title2.bold())
                Text(status.title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .contentTransition(.opacity)
                    .animation(.default, value: status)
            }

            Menu {
                Picker("Status", selection: pickedStatus) {
                    ForEach(PresenceStatusAvatarStatus.allCases) { option in
                        Label {
                            Text(option.title)
                        } icon: {
                            Image(systemName: symbol(for: option))
                        }
                        .tag(option)
                    }
                }
            } label: {
                Label("Set Status", systemImage: "chevron.up.chevron.down")
            }
            .buttonStyle(.bordered)
        }
        .multilineTextAlignment(.center)
    }

    private var pickedStatus: Binding<PresenceStatusAvatarStatus> {
        Binding {
            status
        } set: { newValue in
            isAutoPlaying = false
            status = newValue
        }
    }

    private func face(of contact: Contact, size: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: contact.colors, startPoint: .topLeading, endPoint: .bottomTrailing)

            Group {
                if let symbol = contact.symbol {
                    Image(systemName: symbol)
                } else {
                    Text(contact.initials)
                }
            }
            .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
        }
    }

    private func symbol(for status: PresenceStatusAvatarStatus) -> String {
        switch status {
        case .online: "circle.fill"
        case .away: "moon.fill"
        case .busy: "minus.circle.fill"
        case .offline: "circle"
        }
    }
}

/// Only for this demo: it sees every touch begin and lets it through to what was touched.
private struct DemoTouchObserver: UIGestureRecognizerRepresentable {
    let onTouch: () -> Void

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let recognizer = Recognizer()
        recognizer.onTouch = onTouch
        return recognizer
    }

    final class Recognizer: UIGestureRecognizer {
        var onTouch: () -> Void = {}

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            super.touchesBegan(touches, with: event)
            onTouch()
            state = .failed
        }
    }
}

#Preview {
    PresenceStatusAvatarDemo()
}
