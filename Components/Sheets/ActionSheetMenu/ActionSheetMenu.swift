// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// An action of the sheet that ``actionSheetMenu(isPresented:title:message:actions:)`` shows.
struct ActionSheetMenuAction {
    /// The text of the row.
    let title: LocalizedStringResource
    /// A second, smaller line under the title, or `nil` for none.
    var subtitle: LocalizedStringResource?
    /// The name of the SF Symbol at the leading edge of the row.
    let systemImage: String
    /// `.destructive` to draw the row in red, or `nil`.
    var role: ButtonRole?
    /// Whether the row is dimmed and ignores taps.
    var isDisabled: Bool
    /// Runs when the row is chosen, once the sheet has started to close.
    var action: () -> Void

    /// Creates an action for an action sheet menu.
    ///
    /// - Parameters:
    ///   - title: The text of the row.
    ///   - subtitle: A second, smaller line under the title, or `nil` for none.
    ///   - systemImage: The name of the SF Symbol at the leading edge of the row.
    ///   - role: `.destructive` to draw the row in red, or `nil`.
    ///   - isDisabled: Whether the row is dimmed and ignores taps.
    ///   - action: Runs when the row is chosen, once the sheet has started to close.
    init(
        _ title: LocalizedStringResource,
        subtitle: LocalizedStringResource? = nil,
        systemImage: String,
        role: ButtonRole? = nil,
        isDisabled: Bool = false,
        action: @escaping () -> Void = {}
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.role = role
        self.isDisabled = isDisabled
        self.action = action
    }
}

nonisolated enum ActionSheetMenuLogic {
    /// Whether a drag that ended `translation` points down, moving at `velocity` points per
    /// second, closes the sheet: a long drag does, and so does a quick flick down, but never
    /// a drag that ends above where it started or flicks back up.
    static func shouldDismiss(translation: CGFloat, velocity: CGFloat, distance: CGFloat = 120, speed: CGFloat = 900) -> Bool {
        guard translation > 0, velocity > -speed else { return false }
        return translation >= distance || velocity >= speed
    }

    /// How far the sheet moves for a drag of `translation` points: down with the finger, and
    /// up with a resistance that never takes it past `limit` points.
    static func offset(for translation: CGFloat, limit: CGFloat = 40) -> CGFloat {
        guard translation < 0, limit > 0 else { return max(translation, 0) }
        return -limit * -translation / (limit - translation)
    }
}

extension View {
    /// Presents a sheet of actions from the bottom of the screen, with a Cancel button under them.
    ///
    /// Apply it to the root of the screen, so the dimmed backdrop covers all of it. The sheet
    /// slides up, follows a drag down and closes when it goes far or fast enough, and resists a
    /// drag up. A tap on the backdrop, the Cancel button and the escape gesture of VoiceOver
    /// close it without running any action. With Reduce Motion on, it fades in and out instead
    /// of sliding. VoiceOver stays inside the sheet while it shows. When the actions are taller
    /// than the screen, as with accessibility text sizes, they scroll, Cancel stays in view, and
    /// the drag starts from Cancel only, so it does not take the scrolling.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the sheet shows. Choosing an action, Cancel, the backdrop, the
    ///     drag and the escape gesture set it back to `false`.
    ///   - title: A short headline above the actions, where VoiceOver lands, or `nil` for none.
    ///   - message: A line under the title, or `nil` for none.
    ///   - actions: The rows of the sheet, in order. Choosing one closes the sheet, then runs it.
    func actionSheetMenu(
        isPresented: Binding<Bool>,
        title: LocalizedStringResource? = nil,
        message: LocalizedStringResource? = nil,
        actions: [ActionSheetMenuAction]
    ) -> some View {
        modifier(ActionSheetMenuModifier(isPresented: isPresented, title: title, message: message, actions: actions))
    }
}

private struct ActionSheetMenuModifier: ViewModifier {
    @Binding var isPresented: Bool
    let title: LocalizedStringResource?
    let message: LocalizedStringResource?
    let actions: [ActionSheetMenuAction]

    @State private var dragOffset: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(isPresented)
            .overlay {
                ZStack(alignment: .bottom) {
                    if isPresented {
                        Color.black.opacity(0.4 * max(0.3, 1 - dragOffset / 500))
                            .ignoresSafeArea()
                            .onTapGesture(perform: close)
                            .accessibilityHidden(true)
                            .transition(.opacity)

                        ActionSheetMenuPanel(title: title, message: message, actions: actions, drag: drag, choose: choose, cancel: close)
                            .offset(y: dragOffset)
                            .padding(.top, 24)
                            .zIndex(1)
                            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(animation, value: isPresented)
            }
            .onChange(of: isPresented) { _, isShowing in
                if isShowing { dragOffset = 0 }
            }
    }

    private var animation: Animation {
        if reduceMotion { return .easeInOut(duration: 0.2) }
        return isPresented ? .spring(duration: 0.4, bounce: 0.15) : .smooth(duration: 0.3)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                dragOffset = ActionSheetMenuLogic.offset(for: value.translation.height)
            }
            .onEnded { value in
                if ActionSheetMenuLogic.shouldDismiss(translation: value.translation.height, velocity: value.velocity.height) {
                    close()
                } else {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.25)) {
                        dragOffset = 0
                    }
                }
            }
    }

    private func choose(_ action: ActionSheetMenuAction) {
        guard isPresented, !action.isDisabled else { return }
        isPresented = false
        action.action()
    }

    private func close() {
        guard isPresented else { return }
        isPresented = false
    }
}

private struct ActionSheetMenuPanel<Drag: Gesture>: View {
    let title: LocalizedStringResource?
    let message: LocalizedStringResource?
    let actions: [ActionSheetMenuAction]
    let drag: Drag
    let choose: (ActionSheetMenuAction) -> Void
    let cancel: () -> Void

    private enum Focus: Hashable {
        case header, row(Int)
    }

    private let cornerRadius: CGFloat = 24
    private let rowHeight: CGFloat = 52
    @ScaledMetric(relativeTo: .body) private var iconWidth = 26.0
    @ScaledMetric(relativeTo: .body) private var maximumWidth = 440.0
    @AccessibilityFocusState private var focus: Focus?

    var body: some View {
        VStack(spacing: 8) {
            ViewThatFits(in: .vertical) {
                card
                    .fixedSize(horizontal: false, vertical: true)
                    .highPriorityGesture(drag)
                // A drag on the list would take its scrolling, so only Cancel follows it here.
                ScrollView { card }
                    .scrollBounceBehavior(.basedOnSize)
            }
            .background(.regularMaterial)
            .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))

            Button(action: cancel) {
                Text("Cancel")
                    .font(.body.weight(.semibold))
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: rowHeight)
                    .contentShape(.rect)
            }
            .buttonStyle(ActionSheetMenuRowStyle())
            .background(.regularMaterial)
            .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
            .highPriorityGesture(drag)
        }
        .frame(maxWidth: maximumWidth)
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
        .shadow(color: .black.opacity(0.15), radius: 20, y: 6)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, cancel)
        .onAppear { focus = hasHeader ? .header : .row(0) }
    }

    private var hasHeader: Bool {
        title != nil || message != nil
    }

    private var card: some View {
        VStack(spacing: 0) {
            if hasHeader {
                VStack(spacing: 4) {
                    if let title {
                        Text(title)
                            .font(.footnote.weight(.semibold))
                    }
                    if let message {
                        Text(message)
                            .font(.footnote)
                    }
                }
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focus, equals: .header)

                Divider()
            }

            ForEach(actions.indices, id: \.self) { index in
                if index > 0 {
                    Divider().padding(.leading, iconWidth + 32)
                }
                row(actions[index])
                    .accessibilityFocused($focus, equals: .row(index))
            }
        }
    }

    private func row(_ action: ActionSheetMenuAction) -> some View {
        Button(role: action.role) {
            choose(action)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: action.systemImage)
                    .font(.body.weight(.medium))
                    .frame(width: iconWidth)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(action.title)
                        .font(.body)
                    if let subtitle = action.subtitle {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .frame(minHeight: rowHeight)
            .contentShape(.rect)
        }
        .buttonStyle(ActionSheetMenuRowStyle())
        .foregroundStyle(action.role == .destructive ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
        .disabled(action.isDisabled)
    }
}

private struct ActionSheetMenuRowStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(isEnabled ? 1 : 0.4)
            .background(configuration.isPressed ? Color.primary.opacity(0.1) : .clear)
    }
}

// MARK: - Demo

struct ActionSheetMenuDemo: View {
    @State private var isPresented = false
    @State private var choice: LocalizedStringResource = "Nothing chosen yet"

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.background.secondary)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    photo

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
        .actionSheetMenu(
            isPresented: $isPresented,
            title: "Lakeside Morning",
            message: "Taken on the north shore · 4.2 MB",
            actions: [
                ActionSheetMenuAction("Share", subtitle: "Send a copy to someone", systemImage: "square.and.arrow.up") {
                    choice = "Shared the photo"
                },
                ActionSheetMenuAction("Duplicate", systemImage: "plus.square.on.square") {
                    choice = "Made a copy of the photo"
                },
                ActionSheetMenuAction("Move", subtitle: "No other albums yet", systemImage: "folder", isDisabled: true),
                ActionSheetMenuAction("Delete", systemImage: "trash", role: .destructive) {
                    choice = "Deleted the photo"
                },
            ]
        )
    }

    private var photo: some View {
        LinearGradient(colors: [.orange, .pink, .indigo], startPoint: .top, endPoint: .bottom)
            .overlay(alignment: .top) {
                Circle()
                    .fill(.yellow.opacity(0.85))
                    .frame(width: 70)
                    .blur(radius: 2)
                    .padding(.top, 70)
            }
            .overlay(alignment: .bottom) {
                Image(systemName: "mountain.2.fill")
                    .font(.system(size: 190))
                    .foregroundStyle(.black.opacity(0.35))
                    .offset(y: 50)
            }
            .frame(height: 380)
            .accessibilityHidden(true)
            .overlay(alignment: .bottom) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lakeside Morning")
                            .font(.headline)
                        Text("North shore")
                            .font(.subheadline)
                            .opacity(0.85)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        isPresented = true
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.body.weight(.bold))
                            .frame(width: 44, height: 44)
                            .background(.ultraThinMaterial, in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("More")
                }
                .foregroundStyle(.white)
                .padding(16)
                .background(LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .top, endPoint: .bottom))
            }
            .clipShape(.rect(cornerRadius: 26, style: .continuous))
            .shadow(color: .black.opacity(0.15), radius: 16, y: 8)
    }
}

#Preview {
    ActionSheetMenuDemo()
}
