// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

extension View {
    /// Floats a pill at the bottom of the view that morphs into a panel when tapped, and back.
    ///
    /// The pill and the panel are one surface: tapped, it grows with a spring into a rounded
    /// panel, its size, corner radius and content changing together. Calling the action the
    /// panel receives shrinks it back into the pill, which shows a checkmark and `confirmation`
    /// for a moment. A tap outside the panel, or a tap or a pull down on its handle, closes it
    /// without confirming. Drags on the panel's content stay with that content, so a field, a
    /// list or a slider inside it scrolls and slides as usual. The keyboard pushes the panel up.
    ///
    /// With VoiceOver the pill is a button, the focus moves into the panel when it opens and the
    /// escape gesture closes it. With Reduce Motion the two sizes crossfade instead of morphing.
    ///
    /// - Parameters:
    ///   - confirmation: The text the pill shows next to a checkmark after sending, and that
    ///     VoiceOver announces.
    ///   - label: The content of the collapsed pill, usually a symbol and a short label.
    ///   - panel: The content of the open panel. It receives the action that sends: call it
    ///     once what the person wrote is handled, and the panel collapses with the checkmark.
    func morphingDockPanel<PillLabel: View, Panel: View>(
        confirmation: LocalizedStringResource = "Sent",
        @ViewBuilder label: () -> PillLabel,
        @ViewBuilder panel: @escaping (_ send: @escaping () -> Void) -> Panel
    ) -> some View {
        modifier(MorphingDockPanel(confirmation: confirmation, label: label(), panel: panel))
    }
}

/// The pill that `morphingDockPanel(confirmation:label:panel:)` floats over a view, and the
/// panel it morphs into.
private struct MorphingDockPanel<PillLabel: View, Panel: View>: ViewModifier {
    let confirmation: LocalizedStringResource
    let label: PillLabel
    let panel: (@escaping () -> Void) -> Panel

    @State private var phase = MorphingDockPanelPhase.collapsed
    @State private var drag: CGFloat = 0
    @AccessibilityFocusState private var isHandleFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let panelRadius: CGFloat = 30
    private let pillRadius: CGFloat = 100
    private let inset: CGFloat = 20

    private var animation: Animation {
        reduceMotion ? .easeInOut(duration: 0.25) : .spring(duration: 0.5, bounce: 0.25)
    }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                ZStack(alignment: .bottom) {
                    if phase.isExpanded {
                        Color.black.opacity(0.2)
                            .ignoresSafeArea()
                            .contentShape(.rect)
                            .onTapGesture { handle(.dismiss) }
                            .accessibilityHidden(true)
                            .transition(.opacity)
                    }

                    surface
                        .id(reduceMotion ? phase : .collapsed)
                        .transition(.opacity)
                        .offset(y: MorphingDockPanelLogic.offset(for: drag))
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                }
            }
            .sensoryFeedback(.success, trigger: phase) { _, new in new == .confirming }
            .task(id: phase) {
                switch phase {
                case .collapsed:
                    break
                case .expanded:
                    try? await Task.sleep(for: .seconds(0.4))
                    isHandleFocused = !Task.isCancelled
                case .confirming:
                    AccessibilityNotification.Announcement(String(localized: confirmation)).post()
                    try? await Task.sleep(for: .seconds(1.4))
                    guard !Task.isCancelled else { return }
                    handle(.confirmationEnded)
                }
            }
    }

    private var surface: some View {
        let shape = RoundedRectangle(cornerRadius: phase.isExpanded ? panelRadius : pillRadius, style: .continuous)

        return ZStack {
            if phase.isExpanded {
                expanded
                    .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .bottom)))
            } else {
                pill
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .background(.regularMaterial, in: shape)
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(.primary.opacity(0.08))
        }
        .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
    }

    private var pill: some View {
        Button {
            handle(.open)
        } label: {
            ZStack {
                if phase == .confirming {
                    Label {
                        Text(confirmation)
                    } icon: {
                        Image(systemName: "checkmark")
                            .foregroundStyle(.green)
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.6)))
                } else {
                    label
                        .transition(.opacity.combined(with: .scale(scale: 0.6)))
                }
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, inset)
            .padding(.vertical, 14)
            .frame(minHeight: 44)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Opens the panel"))
    }

    private var expanded: some View {
        VStack(spacing: 4) {
            Button {
                handle(.dismiss)
            } label: {
                Capsule()
                    .fill(.secondary)
                    .frame(width: 36, height: 5)
                    .padding(.horizontal, 14)
                    .padding(.vertical, inset)
                    .contentShape(.rect)
                    .padding(.vertical, -10)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Close"))
            .accessibilityFocused($isHandleFocused)
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
            .highPriorityGesture(
                DragGesture(minimumDistance: 12, coordinateSpace: .global)
                    .onChanged { drag = $0.translation.height }
                    .onEnded { value in
                        if MorphingDockPanelLogic.dismisses(translation: value.translation.height, predictedTranslation: value.predictedEndTranslation.height) {
                            handle(.dismiss)
                        } else {
                            withAnimation(animation) { drag = 0 }
                        }
                    }
            )

            panel { handle(.send) }
                .padding([.horizontal, .bottom], inset)
        }
        .frame(maxWidth: 520)
        .contentShape(.rect)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { handle(.dismiss) }
    }

    private func handle(_ event: MorphingDockPanelEvent) {
        withAnimation(animation) {
            phase = phase.after(event)
            drag = 0
        }
    }
}

/// Where the pill of `morphingDockPanel(confirmation:label:panel:)` stands.
nonisolated enum MorphingDockPanelPhase: Hashable {
    /// A pill that shows its label.
    case collapsed
    /// A panel that shows its content.
    case expanded
    /// A pill that shows a checkmark for a moment, after sending.
    case confirming

    /// Whether the panel is open.
    var isExpanded: Bool {
        self == .expanded
    }

    /// The phase after an event. Only an open panel sends or closes, and a checkmark that ends
    /// late leaves a panel opened again during it open.
    func after(_ event: MorphingDockPanelEvent) -> Self {
        switch (self, event) {
        case (.collapsed, .open), (.confirming, .open):
            .expanded
        case (.expanded, .send):
            .confirming
        case (.expanded, .dismiss), (.confirming, .confirmationEnded):
            .collapsed
        default:
            self
        }
    }
}

/// What can happen to the pill of `morphingDockPanel(confirmation:label:panel:)`.
nonisolated enum MorphingDockPanelEvent: Sendable {
    /// The pill was tapped.
    case open
    /// The panel's content sent what the person wrote.
    case send
    /// A tap outside, the handle, a pull down on it or the escape gesture closed the panel.
    case dismiss
    /// The checkmark has been shown long enough.
    case confirmationEnded
}

/// The rules of `morphingDockPanel(confirmation:label:panel:)` that do not need a view.
nonisolated enum MorphingDockPanelLogic {
    /// Whether a pull down on the panel's handle closes it: a pull past `threshold` points, or a flick
    /// that would carry it three times as far.
    static func dismisses(translation: CGFloat, predictedTranslation: CGFloat, threshold: CGFloat = 80) -> Bool {
        translation > threshold || predictedTranslation > threshold * 3
    }

    /// How far the panel moves for a vertical drag: all of the way down, and a sixth of the
    /// way up, so it resists being pulled the wrong way.
    static func offset(for translation: CGFloat) -> CGFloat {
        translation > 0 ? translation : translation / 6
    }
}

// MARK: - Demo

struct MorphingDockPanelDemo: View {
    private enum Rating {
        case helpful, notForMe
    }

    @State private var message = ""
    @State private var rating: Rating?
    @FocusState private var isFieldFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var canSend: Bool {
        !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || rating != nil
    }

    var body: some View {
        ScrollView {
            article
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 96)
        }
        .background(Color(.systemBackground))
        .morphingDockPanel {
            Label("Feedback", systemImage: "bubble.left.and.text.bubble.right.fill")
        } panel: { send in
            VStack(alignment: .leading, spacing: 14) {
                Text("How was this story?")
                    .font(.headline)

                ratings

                TextField(text: $message, prompt: Text("Tell us more"), axis: .vertical) {
                    Text("Feedback")
                }
                .lineLimit(3, reservesSpace: true)
                .focused($isFieldFocused)
                .padding(12)
                .background(.fill.tertiary, in: .rect(cornerRadius: 14))

                Button {
                    send()
                    message = ""
                    rating = nil
                } label: {
                    Text("Send")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!canSend)
            }
            .onAppear { isFieldFocused = true }
        }
    }

    private var ratings: some View {
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))

        return layout {
            ratingButton("Helpful", systemImage: "hand.thumbsup", value: .helpful)
            ratingButton("Not for me", systemImage: "hand.thumbsdown", value: .notForMe)
        }
    }

    private func ratingButton(_ title: LocalizedStringResource, systemImage: String, value: Rating) -> some View {
        let isSelected = rating == value

        return Button {
            rating = isSelected ? nil : value
        } label: {
            Label {
                Text(title)
            } icon: {
                Image(systemName: isSelected ? "\(systemImage).fill" : systemImage)
            }
            .font(.subheadline.weight(.medium))
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(isSelected ? AnyShapeStyle(.tint.opacity(0.18)) : AnyShapeStyle(.fill.quaternary), in: .capsule)
            .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var article: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Field Notes · 6 min read")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)

            Text("The Quiet Hours Before the Tide")
                .font(.largeTitle.bold())

            LinearGradient(colors: [.teal, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
                .frame(height: 190)
                .overlay {
                    Image(systemName: "water.waves")
                        .font(.system(size: 64, weight: .light))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .clipShape(.rect(cornerRadius: 22))
                .accessibilityHidden(true)

            Text("Long before the first boats leave, the harbor belongs to the birds. They work the shallows in small groups, following the water as it pulls back and leaves the flats shining.")

            Text("Walk the sea wall at that hour and the town sounds different. A shutter rolls up somewhere, a kettle starts, and the bells on the moorings keep a slow, uneven time.")

            Text("By the time the tide turns, the light has changed too, and the morning that felt like it would last forever is simply the morning.")
        }
        .foregroundStyle(.primary)
    }
}

#Preview {
    MorphingDockPanelDemo()
}
